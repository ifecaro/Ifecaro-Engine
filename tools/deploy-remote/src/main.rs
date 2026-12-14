use std::env;
use std::io::Write;
use std::path::Path;
use std::process::{Command, Stdio};

// Keep the standalone binary self-contained. Both launchers stream the same
// transaction to one SSH session, including the lock and post-deploy checks.
const DEPLOY_SCRIPT: &str = include_str!("../../../scripts/deploy-vps.sh");
const FRONTEND_SCRIPT: &str = include_str!("../../../scripts/configure-frontend.sh");

fn main() -> Result<(), String> {
    let (target, mode) = parse_args(env::args().skip(1))?;
    load_env_file(&target);

    let host = required_deploy_ssh_target(&target)?;
    let command = remote_command(target, mode)?;
    let mut ssh = Command::new("ssh");
    ssh.args([
        "-T",
        "-o",
        "StrictHostKeyChecking=yes",
        "-o",
        "BatchMode=yes",
        "-o",
        "PasswordAuthentication=no",
        "-o",
        "PubkeyAuthentication=yes",
        "-o",
        "ConnectTimeout=30",
    ]);
    if let Some(known_hosts) = configured("SSH_KNOWN_HOSTS_FILE") {
        ssh.arg("-o")
            .arg(format!("UserKnownHostsFile={known_hosts}"));
    }
    if let Some(key) = resolve_ssh_key_file(target)? {
        ssh.arg("-i").arg(key).args(["-o", "IdentitiesOnly=yes"]);
    }
    let mut child = ssh
        .args(["--", &host, &command])
        .stdin(Stdio::piped())
        .spawn()
        .map_err(|e| format!("Failed to start SSH: {e}"))?;
    let sent = child
        .stdin
        .take()
        .unwrap()
        .write_all(DEPLOY_SCRIPT.as_bytes());
    let status = child
        .wait()
        .map_err(|e| format!("Failed to wait for SSH: {e}"))?;
    if !status.success() {
        return Err(format!("Remote deployment failed ({status})"));
    }
    sent.map_err(|e| format!("Could not send deployment script: {e}"))
}

fn parse_args(
    mut args: impl Iterator<Item = String>,
) -> Result<(DeployTarget, &'static str), String> {
    let usage = "Usage: deploy-remote <staging|production> [--frontend-only]";
    let target = match args
        .next()
        .unwrap_or_default()
        .trim()
        .to_ascii_lowercase()
        .as_str()
    {
        "staging" => DeployTarget::Staging,
        "production" => DeployTarget::Production,
        _ => return Err(usage.into()),
    };
    let mode = match args.next().as_deref() {
        None => "stack",
        Some("--frontend-only") if args.next().is_none() => "frontend-only",
        _ => return Err(usage.into()),
    };
    Ok((target, mode))
}

fn configured(key: &str) -> Option<String> {
    env::var(key)
        .ok()
        .map(|s| s.trim().to_owned())
        .filter(|s| !s.is_empty())
}

fn resolve_ssh_key_file(target: DeployTarget) -> Result<Option<String>, String> {
    let key_var = match target {
        DeployTarget::Staging => "STAGING_SSH_KEY_FILE",
        DeployTarget::Production => "PRODUCTION_SSH_KEY_FILE",
    };
    if let Some(file) = configured(key_var).or_else(|| configured("SSH_KEY_FILE")) {
        return Ok(Some(file));
    }
    let path = configured("SSH_KEY_PATH");
    let name = configured("SSH_KEY_NAME");
    if path.is_none() && name.is_none() {
        // Allow OpenSSH to use the selected profile or agent.
        return Ok(None);
    }
    let dir = path
        .or_else(|| configured("HOME").map(|home| format!("{home}/.ssh")))
        .ok_or("Set SSH_KEY_PATH when HOME is unset")?;
    Ok(Some(format!(
        "{dir}/{}",
        name.as_deref().unwrap_or("id_rsa")
    )))
}

fn remote_command(target: DeployTarget, mode: &str) -> Result<String, String> {
    let environment = target.deploy_environment();
    let deploy_path = required_deploy_env(&target, "DEPLOY_PATH")?;
    let sha = required_expected_git_sha()?;
    if sha.len() != 40
        || !sha
            .bytes()
            .all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase())
    {
        return Err("Expected a full lowercase Git SHA".into());
    }

    let url = match target {
        DeployTarget::Staging => {
            configured("STAGING_PUBLIC_URL").unwrap_or_else(|| "https://ifecaro.com/staging".into())
        }
        DeployTarget::Production => {
            configured("PRODUCTION_PUBLIC_URL").unwrap_or_else(|| "https://ifecaro.com".into())
        }
    };
    let args = [
        environment.clone(),
        deploy_path,
        resolve_deploy_compose_file(&environment),
        resolve_frontend_image(&environment),
        sha,
        url.trim_end_matches('/').to_owned(),
        FRONTEND_SCRIPT.to_owned(),
        mode.to_owned(),
        resolve_compose_project_name(&target.container_suffix()),
    ];
    let mut command = format!(
        "GHCR_TAG={} ",
        shell_escape(&resolve_base_ghcr_tag(resolve_app_version()))
    );
    if configured("NGINX_CONF_PATH").is_some() {
        command.push_str(&format!(
            "NGINX_CONF_PATH={} ",
            shell_escape(&resolve_nginx_conf_path(&environment))
        ));
    }
    command.push_str("bash -s --");
    for arg in args {
        command.push(' ');
        command.push_str(&shell_escape(&arg));
    }
    Ok(command)
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum DeployTarget {
    Staging,
    Production,
}

impl DeployTarget {
    fn deploy_environment(self) -> String {
        match self {
            DeployTarget::Staging => "staging".to_string(),
            DeployTarget::Production => "production".to_string(),
        }
    }

    fn container_suffix(self) -> String {
        match self {
            DeployTarget::Staging => "-staging".to_string(),
            DeployTarget::Production => String::new(),
        }
    }

    fn default_env_file(self) -> &'static str {
        match self {
            DeployTarget::Staging => ".env.staging",
            DeployTarget::Production => ".env.production",
        }
    }
}

fn required_env(name: &str) -> Result<String, String> {
    configured(name).ok_or_else(|| format!("❌ Missing {} environment variable", name))
}

fn required_deploy_env(deploy_target: &DeployTarget, base_name: &str) -> Result<String, String> {
    if *deploy_target == DeployTarget::Staging {
        let staging_name = format!("STAGING_{}", base_name);
        return required_env(&staging_name);
    }

    required_env(base_name)
}

fn required_deploy_ssh_target(deploy_target: &DeployTarget) -> Result<String, String> {
    let profile_name = match deploy_target {
        DeployTarget::Staging => "STAGING_SSH_PROFILE",
        DeployTarget::Production => "SSH_PROFILE",
    };

    if let Ok(profile) = env::var(profile_name) {
        let trimmed = profile.trim();
        if !trimmed.is_empty() {
            return Ok(trimmed.to_string());
        }
    }

    let user = required_deploy_env(deploy_target, "DEPLOY_USER")?;
    let host = required_deploy_env(deploy_target, "DEPLOY_HOST")?;

    Ok(format!("{}@{}", user, host))
}

fn required_expected_git_sha() -> Result<String, String> {
    if let Ok(value) = env::var("DEPLOY_EXPECTED_GIT_SHA") {
        let trimmed = value.trim();
        if !trimmed.is_empty() {
            return Ok(trimmed.to_string());
        }
    }

    if let Ok(value) = env::var("GITHUB_SHA") {
        let trimmed = value.trim();
        if !trimmed.is_empty() {
            return Ok(trimmed.to_string());
        }
    }

    Err(
        "❌ Missing DEPLOY_EXPECTED_GIT_SHA (or GITHUB_SHA) for deployed version verification"
            .to_string(),
    )
}

fn resolve_base_ghcr_tag(cargo_version: &str) -> String {
    if let Ok(existing_tag) = env::var("GHCR_TAG") {
        return existing_tag;
    }

    if let Ok(format) = env::var("GHCR_TAG_FORMAT") {
        if format.contains("{version}") {
            return format.replace("{version}", cargo_version);
        }
        return format + cargo_version;
    }

    cargo_version.to_string()
}

fn resolve_deploy_compose_file(deploy_environment: &str) -> String {
    if deploy_environment == "staging" {
        if let Some(file) = configured("STAGING_DEPLOY_COMPOSE_FILE") {
            return file;
        }
    }
    if let Ok(value) = env::var("DEPLOY_COMPOSE_FILE") {
        let trimmed = value.trim();
        if !trimmed.is_empty() {
            return trimmed.to_string();
        }
    }

    if deploy_environment == "production" {
        "docker-compose.production.yml".to_string()
    } else {
        "docker-compose.staging.yml".to_string()
    }
}

fn resolve_frontend_image(deploy_environment: &str) -> String {
    if let Ok(frontend_image) = env::var("FRONTEND_IMAGE") {
        if !frontend_image.trim().is_empty() {
            return frontend_image;
        }
    }

    let default_tag = if deploy_environment == "production" {
        "latest"
    } else {
        "latest-staging"
    };

    format!("ghcr.io/ifecaro/ifecaro-engine:{}", default_tag)
}

fn resolve_nginx_conf_path(deploy_environment: &str) -> String {
    if let Ok(nginx_conf_path) = env::var("NGINX_CONF_PATH") {
        let trimmed = nginx_conf_path.trim();
        if !trimmed.is_empty() {
            if deploy_environment == "staging" && !trimmed.ends_with(".conf") {
                return format!("{}/default.conf", trimmed.trim_end_matches('/'));
            }
            return trimmed.to_string();
        }
    }

    if deploy_environment == "production" {
        "./nginx/conf.d".to_string()
    } else {
        "./nginx/conf.d/staging/default.conf".to_string()
    }
}

fn resolve_compose_project_name(container_suffix: &str) -> String {
    if let Ok(compose_project_name) = env::var("DEPLOY_COMPOSE_PROJECT_NAME") {
        if !compose_project_name.trim().is_empty() {
            return compose_project_name;
        }
    }

    if container_suffix.is_empty() {
        "ifecaro-production".to_string()
    } else {
        format!("ifecaro{}", container_suffix)
    }
}

fn resolve_app_version() -> &'static str {
    option_env!("IFECARO_APP_VERSION").unwrap_or(env!("CARGO_PKG_VERSION"))
}

fn shell_escape(value: &str) -> String {
    let escaped = value.replace('\'', "'\"'\"'");
    format!("'{}'", escaped)
}

fn load_env_file(deploy_target: &DeployTarget) {
    let env_file = env::var("DEPLOY_ENV_FILE")
        .ok()
        .map(|value| value.trim().to_string())
        .filter(|value| !value.is_empty())
        .unwrap_or_else(|| deploy_target.default_env_file().to_string());
    let path = Path::new(&env_file);
    if !path.exists() {
        eprintln!(
            "⚠️  Env file {} not found, continuing with current process environment only",
            env_file
        );
        return;
    }

    let Ok(content) = std::fs::read_to_string(path) else {
        return;
    };

    for raw_line in content.lines() {
        let line = raw_line.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }

        let Some((key, value)) = line.split_once('=') else {
            continue;
        };

        let key = key.trim();
        if key.is_empty() || env::var_os(key).is_some() {
            continue;
        }

        let parsed = parse_env_value(value.trim());
        // SAFETY: This binary is single-threaded when loading env file and does not
        // concurrently access environment variables from other threads.
        unsafe { env::set_var(key, parsed) };
    }
}

fn parse_env_value(raw: &str) -> String {
    let value = raw.trim();
    if value.len() >= 2
        && ((value.starts_with('"') && value.ends_with('"'))
            || (value.starts_with('\'') && value.ends_with('\'')))
    {
        return value[1..value.len() - 1].to_string();
    }
    value.to_string()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::env;
    use std::sync::{Mutex, MutexGuard};

    static ENV_MUTEX: Mutex<()> = Mutex::new(());

    fn env_guard() -> MutexGuard<'static, ()> {
        ENV_MUTEX.lock().unwrap_or_else(|err| err.into_inner())
    }

    #[test]
    fn deploy_target_argument_parsing() {
        assert_eq!(DeployTarget::Staging.deploy_environment(), "staging");
        assert_eq!(DeployTarget::Production.deploy_environment(), "production");
        assert_eq!(DeployTarget::Staging.container_suffix(), "-staging");
        assert_eq!(DeployTarget::Production.container_suffix(), "");
    }

    #[test]
    fn explicit_frontend_only_flag() {
        for (args, mode) in [
            (vec!["staging"], "stack"),
            (vec!["production", "--frontend-only"], "frontend-only"),
        ] {
            assert_eq!(
                parse_args(args.into_iter().map(String::from)).unwrap().1,
                mode
            );
        }
        assert!(parse_args(["staging", "extra"].into_iter().map(String::from)).is_err());
    }

    #[test]
    fn frontend_image_defaults_follow_ci() {
        let _guard = env_guard();
        env::remove_var("FRONTEND_IMAGE");
        assert_eq!(
            resolve_frontend_image("staging"),
            "ghcr.io/ifecaro/ifecaro-engine:latest-staging"
        );
        assert_eq!(
            resolve_frontend_image("production"),
            "ghcr.io/ifecaro/ifecaro-engine:latest"
        );
    }

    #[test]
    fn ssh_profile_identity_is_used_unless_explicitly_configured() {
        let _guard = env_guard();
        for key in [
            "SSH_KEY_FILE",
            "STAGING_SSH_KEY_FILE",
            "SSH_KEY_NAME",
            "SSH_KEY_PATH",
        ] {
            env::remove_var(key);
        }
        assert_eq!(resolve_ssh_key_file(DeployTarget::Staging).unwrap(), None);
        env::set_var("STAGING_SSH_KEY_FILE", "/explicit/file");
        assert_eq!(
            resolve_ssh_key_file(DeployTarget::Staging)
                .unwrap()
                .as_deref(),
            Some("/explicit/file")
        );
        env::remove_var("STAGING_SSH_KEY_FILE");
    }

    #[test]
    fn resolve_nginx_conf_path_defaults_by_environment() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("NGINX_CONF_PATH");
        }

        assert_eq!(
            resolve_nginx_conf_path("staging"),
            "./nginx/conf.d/staging/default.conf".to_string()
        );
        assert_eq!(
            resolve_nginx_conf_path("production"),
            "./nginx/conf.d".to_string()
        );
    }

    #[test]
    fn resolve_nginx_conf_path_normalizes_staging_directory_override() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::set_var("NGINX_CONF_PATH", "./nginx/conf.d/staging/");
        }

        assert_eq!(
            resolve_nginx_conf_path("staging"),
            "./nginx/conf.d/staging/default.conf".to_string()
        );

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("NGINX_CONF_PATH");
        }
    }

    #[test]
    fn compose_project_name_defaults_to_staging_project() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe { env::remove_var("DEPLOY_COMPOSE_PROJECT_NAME") };

        assert_eq!(
            resolve_compose_project_name("-staging"),
            "ifecaro-staging".to_string()
        );
    }

    #[test]
    fn compose_project_name_defaults_to_production_project() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe { env::remove_var("DEPLOY_COMPOSE_PROJECT_NAME") };

        assert_eq!(
            resolve_compose_project_name(""),
            "ifecaro-production".to_string()
        );
    }

    #[test]
    fn compose_project_name_supports_override() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe { env::set_var("DEPLOY_COMPOSE_PROJECT_NAME", "custom-ifecaro") };

        assert_eq!(
            resolve_compose_project_name("-staging"),
            "custom-ifecaro".to_string()
        );

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe { env::remove_var("DEPLOY_COMPOSE_PROJECT_NAME") };
    }

    #[test]
    fn deployment_parameters_are_quoted_for_the_remote_shell() {
        let _guard = env_guard();
        env::set_var("STAGING_DEPLOY_PATH", "/test path/reader's copy");
        env::set_var("DEPLOY_EXPECTED_GIT_SHA", "a".repeat(40));
        env::set_var("STAGING_DEPLOY_COMPOSE_FILE", "site config.yml");
        let cmd = remote_command(DeployTarget::Staging, "stack").unwrap();
        assert!(cmd.contains(&format!(
            "bash -s -- 'staging' {} 'site config.yml'",
            shell_escape("/test path/reader's copy")
        )));
        assert!(cmd.contains(&shell_escape(FRONTEND_SCRIPT)));
        env::set_var("DEPLOY_EXPECTED_GIT_SHA", "short");
        assert!(remote_command(DeployTarget::Staging, "stack").is_err());
        env::remove_var("STAGING_DEPLOY_PATH");
        env::remove_var("STAGING_DEPLOY_COMPOSE_FILE");
        env::remove_var("DEPLOY_EXPECTED_GIT_SHA");
    }

    #[test]
    fn resolve_deploy_compose_file_defaults_by_environment() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("DEPLOY_COMPOSE_FILE");
        }

        assert_eq!(
            resolve_deploy_compose_file("production"),
            "docker-compose.production.yml"
        );
        assert_eq!(
            resolve_deploy_compose_file("staging"),
            "docker-compose.staging.yml"
        );
    }

    #[test]
    fn required_deploy_env_prefers_staging_specific_variables() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::set_var("STAGING_DEPLOY_USER", "staging-user");
            env::set_var("DEPLOY_USER", "prod-user");
        }

        assert_eq!(
            required_deploy_env(&DeployTarget::Staging, "DEPLOY_USER").unwrap(),
            "staging-user"
        );

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("STAGING_DEPLOY_USER");
            env::remove_var("DEPLOY_USER");
        }
    }

    #[test]
    fn required_deploy_env_rejects_base_variable_for_staging() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("STAGING_DEPLOY_HOST");
            env::set_var("DEPLOY_HOST", "prod-host");
        }

        let err = required_deploy_env(&DeployTarget::Staging, "DEPLOY_HOST")
            .expect_err("staging deploy must not fall back to DEPLOY_HOST");

        assert_eq!(err, "❌ Missing STAGING_DEPLOY_HOST environment variable");

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("DEPLOY_HOST");
        }
    }

    #[test]
    fn required_deploy_ssh_target_uses_staging_profile_without_user_or_host() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::set_var("STAGING_SSH_PROFILE", "ifecaro-staging");
            env::remove_var("STAGING_DEPLOY_USER");
            env::remove_var("STAGING_DEPLOY_HOST");
            env::set_var("DEPLOY_USER", "prod-user");
            env::set_var("DEPLOY_HOST", "prod-host");
        }

        assert_eq!(
            required_deploy_ssh_target(&DeployTarget::Staging).unwrap(),
            "ifecaro-staging"
        );

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("STAGING_SSH_PROFILE");
            env::remove_var("DEPLOY_USER");
            env::remove_var("DEPLOY_HOST");
        }
    }

    #[test]
    fn required_deploy_ssh_target_builds_staging_user_host_target() {
        let _env_guard = env_guard();

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("STAGING_SSH_PROFILE");
            env::set_var("STAGING_DEPLOY_USER", "staging-user");
            env::set_var("STAGING_DEPLOY_HOST", "staging-host");
        }

        assert_eq!(
            required_deploy_ssh_target(&DeployTarget::Staging).unwrap(),
            "staging-user@staging-host"
        );

        // SAFETY: process environment mutations in this module are serialized by ENV_MUTEX.
        unsafe {
            env::remove_var("STAGING_DEPLOY_USER");
            env::remove_var("STAGING_DEPLOY_HOST");
        }
    }
}

// use serde::Deserialize;

#[allow(dead_code)]
pub struct Language<'a> {
    pub name: &'a str,
    pub code: &'a str,
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn deployment_base_path(window: &web_sys::Window) -> Option<String> {
    window
        .document()?
        .query_selector("meta[name=ifecaro-base-path]")
        .ok()??
        .get_attribute("content")
        .filter(|path| path.is_empty() || (path.starts_with('/') && !path.starts_with("//")))
}

#[cfg(target_arch = "wasm32")]
fn deployed_api_url() -> Option<&'static str> {
    static URL: std::sync::OnceLock<Option<String>> = std::sync::OnceLock::new();
    URL.get_or_init(|| {
        let window = web_sys::window()?;
        let path = deployment_base_path(&window)?;
        let origin = window.location().origin().ok()?;
        Some(format!("{origin}{}/db/api", path.trim_end_matches('/')))
    })
    .as_deref()
}

pub fn base_api_url() -> &'static str {
    #[cfg(target_arch = "wasm32")]
    if let Some(url) = deployed_api_url() {
        return url;
    }

    let explicit_base = option_env!("VITE_BASE_API_URL").filter(|value| !value.trim().is_empty());

    let staging_api_url = configured_staging_api_url();
    let production_api_url = configured_production_api_url();

    let app_env = app_env_label();

    #[cfg(target_arch = "wasm32")]
    {
        if let Some(window) = web_sys::window() {
            let location = window.location();
            let is_local_hostname = location
                .hostname()
                .ok()
                .is_some_and(|hostname| hostname == "localhost" || hostname == "127.0.0.1");
            let is_staging_path = location
                .pathname()
                .ok()
                .is_some_and(|path| path == "/staging" || path.starts_with("/staging/"));

            return resolve_base_api_url(
                explicit_base,
                staging_api_url,
                production_api_url,
                app_env,
                is_local_hostname,
                is_staging_path,
            );
        }
    }

    resolve_base_api_url(
        explicit_base,
        staging_api_url,
        production_api_url,
        app_env,
        false,
        false,
    )
}

fn configured_staging_api_url() -> &'static str {
    option_env!("VITE_STAGING_API_URL")
        .or(option_env!("STAGING_API_URL"))
        .filter(|value| !value.trim().is_empty())
        .unwrap_or("https://ifecaro.com/staging/db/api")
}

fn configured_production_api_url() -> &'static str {
    option_env!("VITE_PRODUCTION_API_URL")
        .or(option_env!("PRODUCTION_API_URL"))
        .filter(|value| !value.trim().is_empty())
        .unwrap_or("https://ifecaro.com/db/api")
}

fn resolve_base_api_url(
    explicit_base: Option<&'static str>,
    staging_api_url: &'static str,
    production_api_url: &'static str,
    app_env: &'static str,
    is_local_hostname: bool,
    is_staging_path: bool,
) -> &'static str {
    if is_staging_path {
        return match explicit_base {
            Some(base) if base != production_api_url => base,
            _ => staging_api_url,
        };
    }

    if let Some(base) = explicit_base {
        return base;
    }

    if is_local_hostname {
        return staging_api_url;
    }

    match app_env {
        "production" => production_api_url,
        _ => staging_api_url,
    }
}

#[cfg(target_arch = "wasm32")]
fn debugmode_enabled_from_url() -> bool {
    use web_sys::window;

    let Some(win) = window() else { return false };
    let raw = win.location().search().unwrap_or_default();

    raw.trim_start_matches('?').split('&').any(|pair| {
        let mut iter = pair.split('=');
        iter.next() == Some("debugmode") && iter.next() == Some("true")
    })
}

#[cfg(not(target_arch = "wasm32"))]
fn debugmode_enabled_from_url() -> bool {
    false
}

pub fn should_show_story_debug_info() -> bool {
    if cfg!(debug_assertions) {
        return true;
    }

    matches!(app_env_label(), "staging" | "production") && debugmode_enabled_from_url()
}

pub fn should_show_version_label() -> bool {
    if app_env_label() == "development" {
        return false;
    }

    matches!(app_env_label(), "staging" | "production") && debugmode_enabled_from_url()
}

pub fn app_version_label() -> &'static str {
    option_env!("GHCR_TAG")
        .or(option_env!("IFECARO_APP_VERSION"))
        .unwrap_or(env!("CARGO_PKG_VERSION"))
}
pub fn app_env_label() -> &'static str {
    option_env!("VITE_APP_ENV")
        .or(option_env!("IFECARO_APP_ENV"))
        .unwrap_or("development")
}

pub static PARAGRAPHS: &str = "/collections/paragraphs/records";
pub static CHAPTERS: &str = "/collections/chapters/records";
#[allow(dead_code)]
pub static ACTIONS: &str = "/collections/actions/records";
#[allow(dead_code)]
pub static CHARACTERS: &str = "/collections/characters/records";
#[allow(dead_code)]
pub static ATTRIBUTES: &str = "/collections/attributes/records";
#[allow(dead_code)]
pub static RELATIONSHIPS: &str = "/collections/relationships/records";
#[allow(dead_code)]
pub static PUBLIC_COLLECTIONS: &str = "/collections/public";
#[allow(dead_code)]
pub static AUTH_TOKEN: &str = ""; // No auth token needed, as collections should be accessible to any user
pub static LANGUAGES: [Language; 7] = [
    Language {
        name: "English (US)",
        code: "en-US",
    },
    Language {
        name: "English (UK)",
        code: "en-GB",
    },
    Language {
        name: "Español (España)",
        code: "es-ES",
    },
    Language {
        name: "Español (Chile)",
        code: "es-CL",
    },
    Language {
        name: "Français (France)",
        code: "fr-FR",
    },
    Language {
        name: "中文（台灣）",
        code: "zh-TW",
    },
    Language {
        name: "中文（中国）",
        code: "zh-CN",
    },
];

#[cfg(test)]
mod tests {
    use super::resolve_base_api_url;

    #[test]
    fn defaults_to_staging_in_development() {
        let actual = resolve_base_api_url(
            None,
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "development",
            false,
            false,
        );

        assert_eq!(actual, "https://ifecaro.com/staging/db/api");
    }

    #[test]
    fn local_hostname_uses_staging_api() {
        let actual = resolve_base_api_url(
            None,
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "development",
            true,
            false,
        );

        assert_eq!(actual, "https://ifecaro.com/staging/db/api");
    }

    #[test]
    fn explicit_base_url_overrides_local_hostname() {
        let actual = resolve_base_api_url(
            Some("https://example.com/custom/api"),
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "production",
            true,
            false,
        );

        assert_eq!(actual, "https://example.com/custom/api");
    }

    #[test]
    fn empty_explicit_base_url_matches_unset_behavior() {
        let explicit_base = Some("").filter(|value| !value.trim().is_empty());
        let expected = resolve_base_api_url(
            None,
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "production",
            false,
            false,
        );
        let actual = resolve_base_api_url(
            explicit_base,
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "production",
            false,
            false,
        );

        assert_eq!(actual, expected);
    }

    #[test]
    fn staging_path_uses_staging_api_even_in_production_build() {
        let actual = resolve_base_api_url(
            Some("https://ifecaro.com/db/api"),
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "production",
            false,
            true,
        );

        assert_eq!(actual, "https://ifecaro.com/staging/db/api");
    }

    #[test]
    fn staging_path_uses_configured_staging_api_when_production_base_is_compiled() {
        let actual = resolve_base_api_url(
            Some("https://api.example.com/production"),
            "https://api.example.com/staging",
            "https://api.example.com/production",
            "production",
            false,
            true,
        );

        assert_eq!(actual, "https://api.example.com/staging");
    }

    #[test]
    fn staging_path_preserves_non_production_explicit_base_url() {
        let actual = resolve_base_api_url(
            Some("https://api.example.com/staging"),
            "https://api.example.com/staging",
            "https://api.example.com/production",
            "production",
            false,
            true,
        );

        assert_eq!(actual, "https://api.example.com/staging");
    }

    #[test]
    fn production_without_explicit_base_url_uses_production_default() {
        let actual = resolve_base_api_url(
            None,
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "production",
            false,
            false,
        );
        let expected = "https://ifecaro.com/db/api";

        assert_eq!(actual, expected);
        assert!(!actual.is_empty());
    }

    #[test]
    fn non_production_without_explicit_base_url_uses_staging_default() {
        let actual = resolve_base_api_url(
            None,
            "https://ifecaro.com/staging/db/api",
            "https://ifecaro.com/db/api",
            "staging",
            false,
            false,
        );

        assert_eq!(actual, "https://ifecaro.com/staging/db/api");
        assert!(!actual.is_empty());
    }
}

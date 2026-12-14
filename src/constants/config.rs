// use serde::Deserialize;

#[allow(dead_code)]
pub struct Language<'a> {
    pub name: &'a str,
    pub code: &'a str,
}

// A deployment declares its public mount, never a backend host. The browser
// path is authoritative even when an upstream proxy strips the prefix.
#[cfg(any(test, target_arch = "wasm32"))]
fn deployment_mount<'a>(
    env: &str,
    host: &str,
    path: &str,
    meta: Option<&'a str>,
) -> Result<Option<&'a str>, &'static str> {
    let staging = path == "/staging" || path.starts_with("/staging/");
    let mount = match meta {
        Some(value) => value.strip_suffix('/').unwrap_or(value),
        None if staging => "/staging",
        None if env == "staging" => return Err("Missing staging mount"),
        None if env == "production" => "",
        None => return Ok(None), // Local development may use a separate API.
    };
    if !mount.is_empty()
        && (!mount.starts_with('/')
            || mount[1..].split('/').any(|s| matches!(s, "" | "." | ".."))
            || mount.contains(['?', '#', '\\'])
            || mount.chars().any(char::is_whitespace)
            || !path
                .strip_prefix(mount)
                .is_some_and(|rest| rest.is_empty() || rest.starts_with('/')))
    {
        return Err("Invalid deployment mount");
    }
    if staging && (mount != "/staging" || env == "production")
        || env == "staging" && mount.is_empty() && host.trim_end_matches('.') == "ifecaro.com"
    {
        return Err("Deployment environment does not match this URL");
    }
    Ok(Some(mount))
}

#[cfg(target_arch = "wasm32")]
struct Deployment {
    mount: String,
    api: String,
}

#[cfg(target_arch = "wasm32")]
fn deployment() -> Result<Option<&'static Deployment>, &'static str> {
    static CONFIG: std::sync::OnceLock<Result<Option<Deployment>, &'static str>> =
        std::sync::OnceLock::new();
    CONFIG
        .get_or_init(|| {
            let window = web_sys::window().ok_or("Missing window")?;
            let location = window.location();
            let document = window.document().ok_or("Missing document")?;
            let tags = document
                .query_selector_all("meta[name=ifecaro-base-path]")
                .map_err(|_| "Cannot read deployment mount")?;
            let meta = match tags.length() {
                0 => None,
                1 => Some(
                    tags.item(0)
                        .and_then(|node| {
                            wasm_bindgen::JsCast::dyn_into::<web_sys::Element>(node).ok()
                        })
                        .and_then(|tag| tag.get_attribute("content"))
                        .ok_or("Missing mount content")?,
                ),
                _ => return Err("Duplicate deployment mounts"),
            };
            let origin = location.origin().map_err(|_| "Missing origin")?;
            let host = location.hostname().map_err(|_| "Missing host")?;
            let path = location.pathname().map_err(|_| "Missing pathname")?;
            let Some(mount) = deployment_mount(app_env_label(), &host, &path, meta.as_deref())?
            else {
                return Ok(None);
            };
            Ok(Some(Deployment {
                mount: mount.to_owned(),
                api: format!("{origin}{mount}/db/api"),
            }))
        })
        .as_ref()
        .map(Option::as_ref)
        .map_err(|error| *error)
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn deployment_base_path() -> Result<Option<String>, &'static str> {
    deployment().map(|config| config.map(|d| d.mount.clone()))
}

pub fn base_api_url() -> &'static str {
    #[cfg(target_arch = "wasm32")]
    if let Some(config) = deployment().expect("deployment validated before launch") {
        return &config.api;
    }

    // Native clients and unmounted development builds keep the configured API.
    option_env!("VITE_BASE_API_URL")
        .filter(|value| !value.trim().is_empty())
        .unwrap_or_else(|| match app_env_label() {
            "production" => configured_production_api_url(),
            _ => configured_staging_api_url(),
        })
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

// Only the production build can open the legacy database. Use the build
// environment even for staging on a dedicated host or a custom mount.
#[cfg(any(test, target_arch = "wasm32"))]
pub(crate) fn player_storage_name(env: &str) -> &'static str {
    match env {
        "production" => "ifecaro",
        "staging" => "ifecaro-staging",
        _ => "ifecaro-development",
    }
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn session_key(key: &str) -> String {
    format!("{}_{key}", player_storage_name(app_env_label()))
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
    use super::{deployment_mount, player_storage_name};

    #[test]
    fn only_production_reuses_legacy_player_data() {
        assert_eq!(player_storage_name("production"), "ifecaro");
        for env in ["staging", "development", ""] {
            assert_ne!(player_storage_name(env), "ifecaro");
        }
        assert_ne!(
            player_storage_name("staging"),
            player_storage_name("development")
        );
    }

    #[test]
    fn staging_paths_use_the_public_mount_even_without_metadata() {
        for path in ["/staging", "/staging/", "/staging/zh-TW/dashboard"] {
            for meta in [None, Some("/staging"), Some("/staging/")] {
                assert_eq!(
                    deployment_mount("staging", "ifecaro.com", path, meta),
                    Ok(Some("/staging"))
                );
            }
        }
    }

    #[test]
    fn reject_conflicting_mounts_and_stripped_prefixes() {
        for meta in [Some(""), Some("/"), Some("/preview"), Some("//staging")] {
            assert!(deployment_mount("staging", "ifecaro.com", "/staging/en-US", meta).is_err());
        }
        for meta in [None, Some(""), Some("/staging")] {
            assert!(deployment_mount("staging", "ifecaro.com", "/zh-TW", meta).is_err());
            assert!(deployment_mount("production", "ifecaro.com", "/staging/", meta).is_err());
        }
    }

    #[test]
    fn custom_mounts_require_whole_path_segments() {
        let resolve =
            |path| deployment_mount("staging", "preview.example", path, Some("/team/test"));
        assert_eq!(resolve("/team/test/en-US"), Ok(Some("/team/test")));
        assert!(resolve("/team/testing/en-US").is_err());
        assert_eq!(
            deployment_mount("staging", "preview.example", "/", Some("")),
            Ok(Some(""))
        );
        assert!(deployment_mount("staging", "preview.example", "/", None).is_err());
    }

    #[test]
    fn production_and_development_roots_are_distinct() {
        assert_eq!(
            deployment_mount("production", "ifecaro.com", "/staging-other", None),
            Ok(Some(""))
        );
        assert_eq!(
            deployment_mount("development", "localhost", "/", None),
            Ok(None)
        );
        assert_eq!(
            deployment_mount("development", "localhost", "/staging/", None),
            Ok(Some("/staging"))
        );
    }
}

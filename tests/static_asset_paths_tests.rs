use std::fs;
use std::path::Path;

fn read_repo_file(relative_path: &str) -> String {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(relative_path);
    fs::read_to_string(&path).unwrap_or_else(|err| {
        panic!("failed to read {}: {err}", path.display());
    })
}

#[test]
fn head_leaves_hashed_preloads_to_dioxus() {
    for source in ["Dioxus.toml", "index.html"] {
        let head = read_repo_file(source);
        assert!(head.contains("href=\"/manifest.json\""));
        assert!(!head.contains("NotoSansTC-Regular.woff2"));
        assert!(!head.contains("/assets/dioxus/Ifecaro-Engine"));
    }
}

#[test]
fn manifest_stays_under_its_deployment_mount() {
    let manifest: serde_json::Value =
        serde_json::from_str(&read_repo_file("public/manifest.json")).unwrap();
    assert_eq!(manifest["start_url"], "./");
    assert_eq!(manifest["scope"], "./");
    for icon in manifest["icons"].as_array().unwrap() {
        let path = icon["src"]
            .as_str()
            .unwrap()
            .strip_prefix("./img/icons/")
            .unwrap();
        assert!(Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("public/img/icons")
            .join(path)
            .is_file());
    }
}

#[test]
fn checked_in_index_uses_root_relative_shell_assets() {
    let index = read_repo_file("index.html");

    assert!(
        index.contains("href=\"/manifest.json\""),
        "index.html should load the web manifest from the site root"
    );
    assert!(
        index.contains("href=\"/tailwind.css\""),
        "index.html should load the copied Tailwind stylesheet from the site root"
    );
    assert!(
        !index.contains("href=\"/assets/tailwind.css\""),
        "Dioxus copies public/tailwind.css to /tailwind.css, not /assets/tailwind.css"
    );
    assert!(
        !index.contains("href=\"manifest.json\""),
        "relative manifest links break on direct nested-route refreshes"
    );
    assert!(
        !index.contains("href=\"tailwind.css\""),
        "relative stylesheet links break on direct nested-route refreshes"
    );
}

#[test]
fn service_worker_precaches_copied_root_assets() {
    let service_worker = read_repo_file("public/sw.js");

    for required_path in ["'/tailwind.css'", "'/manifest.json'"] {
        assert!(
            service_worker.contains(required_path),
            "service worker should pre-cache {required_path} from the path emitted by Dioxus public asset copying"
        );
    }

    for broken_path in ["'/assets/tailwind.css'", "'/assets/manifest.json'"] {
        assert!(
            !service_worker.contains(broken_path),
            "service worker should not pre-cache missing root public files under /assets"
        );
    }
}

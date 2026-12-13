use dioxus::prelude::*;
use std::collections::HashMap;

#[derive(Clone, Debug, Default, PartialEq)]
pub struct SettingsContext {
    pub settings: HashMap<String, String>,
    pub loaded: bool,
    pub settings_done: Signal<bool>,
}

impl SettingsContext {
    /// Keep the menu selection, gestures and reading guide on the same mode.
    pub fn page_turn_mode(&self) -> &str {
        let paper = self
            .settings
            .get("theme_mode")
            .is_some_and(|v| v == "paper");
        self.settings
            .get("page_turn_mode")
            .map(String::as_str)
            .unwrap_or(if paper { "horizontal" } else { "scroll" })
    }
}

pub fn use_settings_context() -> Signal<SettingsContext> {
    use_context::<Signal<SettingsContext>>()
}

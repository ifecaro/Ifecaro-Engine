use crate::contexts::settings_context::{use_settings_context, SettingsContext};
use dioxus::prelude::*;
use dioxus_i18n::{prelude::i18n, t};
#[cfg(target_arch = "wasm32")]
use wasm_bindgen::prelude::wasm_bindgen;

#[cfg(target_arch = "wasm32")]
#[wasm_bindgen(module = "/src/components/reader_tour.js")]
extern "C" {
    #[wasm_bindgen(js_name = mountReaderTour)]
    fn mount_reader_tour() -> js_sys::Function;
}

const SEEN_KEY: &str = "paper_mode_tutorial_seen";

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum TourStep {
    Settings,
    Reader,
    Theme,
    PageTurn,
    Reading,
}

use TourStep::*;
const STEPS: [TourStep; 5] = [Settings, Reader, Theme, PageTurn, Reading];

impl TourStep {
    pub fn opens_settings(self) -> bool {
        matches!(self, Reader | Theme | PageTurn)
    }

    fn content(self, mode: &str) -> (&'static str, String, String) {
        match self {
            Settings => (
                "settings",
                t!("reader_tour_title"),
                t!("reader_tour_settings"),
            ),
            Reader => ("reader", t!("reader_mode"), t!("reader_tour_reader")),
            Theme => ("theme", t!("theme_mode"), t!("reader_tour_theme")),
            PageTurn => (
                "page-turn",
                t!("page_turn_mode"),
                t!("reader_tour_page_turn"),
            ),
            Reading => {
                let (title, body) = match mode {
                    "horizontal" => (t!("page_turn_left_right"), t!("reader_tour_horizontal")),
                    "vertical" => (t!("page_turn_up_down"), t!("reader_tour_vertical")),
                    _ => (t!("page_turn_scroll"), t!("reader_tour_scroll")),
                };
                ("reading", title, body)
            }
        }
    }
}

fn should_start(settings: &SettingsContext) -> bool {
    settings.loaded && !settings.settings.get(SEEN_KEY).is_some_and(|v| v == "true")
}

/// Wait for IndexedDB before deciding whether to show the guide automatically.
/// A replay is requested explicitly by the navbar, independent of the seen flag.
pub(crate) fn use_story_tour() -> Signal<Option<TourStep>> {
    let settings = use_settings_context();
    let mut tour = use_context::<Signal<Option<TourStep>>>();
    use_effect(move || {
        if should_start(&settings.read()) && tour.peek().is_none() {
            tour.set(Some(STEPS[0]));
        }
    });
    use_drop(move || {
        if let Ok(mut step) = tour.try_write() {
            *step = None;
        }
    });
    tour
}

#[component]
pub(crate) fn ReaderTour(step: TourStep, mode: String, on_read: EventHandler<()>) -> Element {
    let mut tour = use_context::<Signal<Option<TourStep>>>();
    let mut settings = use_settings_context();
    let language = i18n().language();
    // Match the scripts used in our translations. Malay uses Latin here,
    // even though "ms" can also be written in right-to-left Jawi.
    let rtl = matches!(language.language.as_str(), "ar" | "fa" | "he");
    let index = STEPS.iter().position(|&s| s == step).unwrap();
    let (target, title, description) = step.content(&mode);
    let next_label = if step == Reading {
        t!("reader_tour_start")
    } else {
        t!("reader_tour_next")
    };

    #[cfg(target_arch = "wasm32")]
    {
        let mut cleanup = use_signal(|| None);
        use_effect(move || cleanup.set(Some(mount_reader_tour())));
        use_drop(move || {
            if let Some(dispose) = cleanup.take() {
                let _ = dispose.call0(&wasm_bindgen::JsValue::NULL);
            }
        });
    }

    let mut exit = move |start_reading: bool| {
        if should_start(&settings.peek()) {
            settings
                .write()
                .settings
                .insert(SEEN_KEY.into(), "true".into());
            #[cfg(target_arch = "wasm32")]
            crate::services::indexeddb::set_setting_to_indexeddb(SEEN_KEY, "true");
        }
        tour.set(None);
        if start_reading {
            on_read.call(());
        }
    };
    let mut previous = move || {
        if index > 0 {
            tour.set(Some(STEPS[index - 1]));
        }
    };
    let mut next = move || {
        if let Some(step) = STEPS.get(index + 1) {
            tour.set(Some(*step));
        } else {
            exit(true);
        }
    };

    rsx! {
        style { {include_str!("reader_tour.css")} }
        dialog {
            id: "reader-tour",
            lang: "{language}",
            dir: if rtl { "rtl" } else { "ltr" },
            "data-target": target,
            aria_labelledby: "tour-title",
            aria_describedby: "tour-description",
            oncancel: move |event| {
                event.prevent_default();
                exit(false);
            },
            onkeydown: move |event| {
                // Keep story keyboard shortcuts (including Enter and numbers) inert.
                event.stop_propagation();
                match event.key() {
                    Key::ArrowLeft if rtl => next(),
                    Key::ArrowRight if rtl => previous(),
                    Key::ArrowLeft => previous(),
                    Key::ArrowRight => next(),
                    Key::Escape => exit(false),
                    _ => return,
                }
                event.prevent_default();
            },
            div { class: "tour-spotlight", aria_hidden: "true" }
            div { class: "tour-card rounded-md shadow-lg bg-white dark:bg-gray-800 paper:bg-[#fef8e7] paper-surface",
                div { class: "tour-body text-sm text-gray-700 dark:text-gray-300 paper:text-[#374151]",
                    div { aria_live: "polite", aria_atomic: "true",
                        div { class: "flex items-center justify-between gap-2",
                            h2 { id: "tour-title", class: "font-medium text-gray-800 dark:text-gray-100 paper:text-[#1f2937]",
                                "{title}"
                            }
                            span { class: "tour-count text-xs text-gray-500 dark:text-gray-400", dir: "ltr",
                                "{index + 1} / {STEPS.len()}"
                            }
                        }
                        p { id: "tour-description", class: "mt-2 leading-relaxed", "{description}" }
                    }
                    div { class: "tour-actions flex items-center",
                        button { class: "tour-skip", onclick: move |_| exit(false), {t!("reader_tour_skip")} }
                        if index > 0 {
                            button { class: "tour-back", onclick: move |_| previous(), {t!("reader_tour_back")} }
                        }
                        button {
                            class: "tour-next rounded-md border border-gray-300 dark:border-gray-600 paper:border-[#e4d5b2] text-gray-900 dark:text-white paper:text-[#1f2937] hover:bg-gray-100 dark:hover:bg-gray-700 paper:hover:bg-[#f0e6cf]",
                            onclick: move |_| next(),
                            "{next_label}"
                        }
                    }
                }
            }
        }
    }
}

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    use super::*;
    use dioxus_i18n::prelude::use_init_i18n;

    #[test]
    fn waits_for_settings_and_respects_the_original_seen_flag() {
        let mut dom = VirtualDom::new(|| {
            let mut ctx = SettingsContext::default();
            assert!(!should_start(&ctx));
            ctx.loaded = true;
            assert!(should_start(&ctx));
            ctx.settings
                .insert("paper_mode_tutorial_seen".into(), "true".into());
            assert!(!should_start(&ctx));
            rsx! {}
        });
        dom.rebuild_in_place();
    }

    #[test]
    fn paper_defaults_to_swiping_but_honors_an_explicit_mode() {
        let mut dom = VirtualDom::new(|| {
            let mut ctx = SettingsContext::default();
            assert_eq!(ctx.page_turn_mode(), "scroll");
            ctx.settings.insert("theme_mode".into(), "paper".into());
            assert_eq!(ctx.page_turn_mode(), "horizontal");
            ctx.settings
                .insert("page_turn_mode".into(), "vertical".into());
            assert_eq!(ctx.page_turn_mode(), "vertical");
            rsx! {}
        });
        dom.rebuild_in_place();
    }

    fn render_step(step: TourStep, mode: &'static str, lang: &'static str) -> String {
        let mut dom = VirtualDom::new_with_props(
            |(step, mode, lang): (TourStep, &str, &str)| {
                let mut i18n = use_init_i18n(crate::i18n::create_i18n_store);
                i18n.set_language(lang.parse().unwrap());
                use_context_provider(|| Signal::new(SettingsContext::default()));
                use_context_provider(|| Signal::new(Some(step)));
                rsx! { ReaderTour { step, mode: mode.to_owned(), on_read: |_| {} } }
            },
            (step, mode, lang),
        );
        dom.rebuild_in_place();
        dioxus_ssr::render(&dom)
    }

    #[test]
    fn tour_tracks_the_live_controls_and_limits_back_navigation() {
        for (index, step) in STEPS.iter().copied().enumerate() {
            let html = render_step(step, "scroll", "zh-TW");
            let target = ["settings", "reader", "theme", "page-turn", "reading"][index];
            assert!(html.contains(&format!("data-target=\"{target}\"")));
            assert!(html.contains(&format!("{} / 5", index + 1)));
            assert_eq!(html.contains("上一步"), index > 0);
            assert_eq!(html.contains("開始閱讀"), index == 4);
            assert_eq!(step.opens_settings(), (1..=3).contains(&index));
        }
    }

    #[test]
    fn last_step_explains_the_selected_gesture_in_the_readers_language() {
        for (mode, lang, instruction) in [
            ("horizontal", "zh-TW", "點畫面右半部"),
            ("vertical", "zh-CN", "向上滑动"),
            ("scroll", "en-US", "Scroll down"),
            ("scroll", "fr-FR", "Faites défiler"),
            ("horizontal", "ja-JP", "左にスワイプ"),
        ] {
            assert!(render_step(Reading, mode, lang).contains(instruction));
        }
    }

    #[test]
    fn all_locales_provide_the_guide_without_an_english_fallback() {
        let mut dom = VirtualDom::new(|| {
            let mut messages = use_init_i18n(crate::i18n::create_i18n_store);
            let english = messages.translate("reader_tour_settings");
            for locale in crate::i18n::get_available_languages() {
                let id = locale.parse::<unic_langid::LanguageIdentifier>().unwrap();
                // Use only this locale and its own parent language.
                messages.set_fallback_language(id.clone());
                messages.set_language(id.clone());
                for step in STEPS {
                    let (_, title, description) = step.content("scroll");
                    assert!(
                        !title.is_empty() && !description.is_empty(),
                        "{locale} {step:?}"
                    );
                }
                for mode in ["horizontal", "vertical"] {
                    let (_, title, description) = Reading.content(mode);
                    assert!(
                        !title.is_empty() && !description.is_empty(),
                        "{locale} {mode}"
                    );
                }
                for key in [
                    "reader_tour_replay",
                    "reader_tour_skip",
                    "reader_tour_next",
                    "reader_tour_back",
                    "reader_tour_start",
                ] {
                    assert!(!messages.translate(key).is_empty(), "{locale} {key}");
                }
                if id.language.as_str() != "en" {
                    assert_ne!(
                        messages.translate("reader_tour_settings"),
                        english,
                        "{locale}"
                    );
                }
            }
            rsx! {}
        });
        dom.rebuild_in_place();
    }

    #[test]
    fn guide_follows_the_locale_direction() {
        for (lang, direction) in [
            ("ar-SA", "rtl"),
            ("fa-IR", "rtl"),
            ("he-IL", "rtl"),
            ("ms", "ltr"),
            ("ms-MY", "ltr"),
            ("ms-SG", "ltr"),
        ] {
            let html = render_step(Settings, "scroll", lang);
            let (_, dialog) = html.split_once("<dialog ").unwrap();
            let (attributes, _) = dialog.split_once('>').unwrap();
            assert!(attributes.contains(&format!("lang=\"{lang}\"")));
            assert!(
                attributes.contains(&format!("dir=\"{direction}\"")),
                "{lang}"
            );
        }
    }
}

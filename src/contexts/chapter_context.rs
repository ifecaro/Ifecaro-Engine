use crate::constants::config::{base_api_url, CHAPTERS};
use dioxus::prelude::*;
use serde::{Deserialize, Serialize};
use wasm_bindgen_futures::spawn_local;

#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct Chapter {
    pub id: String,
    #[serde(default)]
    pub titles: Vec<ChapterTitle>,
    #[serde(default)]
    pub order: i32,
}

#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct ChapterTitle {
    pub lang: String,
    pub title: String,
}

#[derive(Clone)]
pub struct ChapterState {
    pub chapters: Vec<Chapter>,
    pub loaded: bool,
}

impl ChapterState {
    pub fn new() -> Self {
        Self {
            chapters: Vec::new(),
            loaded: false,
        }
    }

    pub fn set_chapters(&mut self, chapters: Vec<Chapter>) {
        self.chapters = chapters;
        self.loaded = true;
    }
}

#[derive(Props, Clone, PartialEq)]
pub struct ChapterProviderProps {
    children: Element,
}

#[component]
pub fn ChapterProvider(props: ChapterProviderProps) -> Element {
    let state = use_context_provider(|| Signal::new(ChapterState::new()));

    // Load chapter list
    use_effect(move || {
        let mut state = state.clone();
        spawn_local(async move {
            if !state.read().loaded {
                let chapters_url = format!("{}{}", base_api_url(), CHAPTERS);
                let client = reqwest::Client::new();

                match crate::services::api::get_all_records::<Chapter>(&client, &chapters_url).await
                {
                    Ok(mut chapters) => {
                        chapters.sort_by_key(|chapter| chapter.order);
                        state.write().set_chapters(chapters);
                    }
                    Err(error) => {
                        tracing::error!(url = %chapters_url, %error, "Could not load chapters")
                    }
                }
            }
        });

        (move || {})()
    });

    rsx! {
        {props.children}
    }
}

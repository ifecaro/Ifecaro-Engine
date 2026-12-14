use wasm_bindgen::prelude::*;

#[wasm_bindgen(module = "/src/services/indexeddb_js.js")]
extern "C" {
    #[wasm_bindgen(js_name = configurePlayerStorage)]
    pub fn configure_player_storage(name: &str);

    #[wasm_bindgen(js_name = clearStoryChoices, catch)]
    pub async fn clear_story_choices() -> Result<(), JsValue>;

    #[wasm_bindgen(js_name = setSettingToIndexedDB)]
    pub fn set_setting_to_indexeddb(key: &str, value: &str);

    #[wasm_bindgen(js_name = getSettingsFromIndexedDB)]
    pub fn get_settings_from_indexeddb(callback: &js_sys::Function);

    #[wasm_bindgen(js_name = setChoiceToIndexedDB, catch)]
    pub async fn set_choice_to_indexeddb(
        chapter_id: &str,
        paragraph_id: &str,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = getChoiceFromIndexedDB, catch)]
    pub async fn get_choice_from_indexeddb(chapter_id: &str) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = setDisabledChoiceToIndexedDB, catch)]
    pub async fn set_disabled_choice_to_indexeddb(
        paragraph_id: &str,
        choice_index: u32,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = getDisabledChoicesFromIndexedDB, catch)]
    pub async fn get_disabled_choices_from_indexeddb(
        paragraph_id: &str,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = clearDisabledChoicesForParagraph, catch)]
    pub async fn clear_disabled_choices_for_paragraph(
        paragraph_id: &str,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = setRandomChoiceToIndexedDB)]
    pub fn set_random_choice_to_indexeddb(
        paragraph_id: &str,
        choice_index: u32,
        original_choices: &js_sys::Array,
        selected_choice: &str,
    );

    #[wasm_bindgen(js_name = getRandomChoiceFromIndexedDB)]
    pub fn get_random_choice_from_indexeddb(
        paragraph_id: &str,
        choice_index: u32,
        callback: &js_sys::Function,
    );

    #[wasm_bindgen(js_name = setChoicesToIndexedDB, catch)]
    pub async fn set_choices_to_indexeddb(
        chapter_id: &str,
        ids_array: &js_sys::Array,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = clearChoicesAndRandomChoices, catch)]
    pub async fn clear_choices_and_random_choices() -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = clearAllDisabledChoices, catch)]
    async fn clear_all_disabled_choices() -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = setChoiceImpactsToIndexedDB, catch)]
    pub async fn set_choice_impacts_to_indexeddb(
        paragraph_id: &str,
        choice_index: u32,
        impacts_json: &str,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = getChoiceImpactsFromIndexedDB, catch)]
    pub async fn get_choice_impacts_from_indexeddb(
        paragraph_id: &str,
        choice_index: u32,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = updateLatestCharacterState, catch)]
    pub async fn update_latest_character_state(update: &js_sys::Function) -> Result<(), JsValue>;

    #[wasm_bindgen(js_name = setLatestCharacterStateToIndexedDB, catch)]
    pub async fn set_latest_character_state_to_indexeddb(
        state_json: &str,
    ) -> Result<JsValue, JsValue>;

    #[wasm_bindgen(js_name = getLatestCharacterStateFromIndexedDB, catch)]
    pub async fn get_latest_character_state_from_indexeddb() -> Result<JsValue, JsValue>;
}

#[allow(dead_code)]
pub async fn clear_all_disabled_choices_from_indexeddb() -> Result<(), JsValue> {
    clear_all_disabled_choices().await?;
    Ok(())
}

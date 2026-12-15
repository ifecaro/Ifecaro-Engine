use ifecaro::models::impacts::{CharacterStateSnapshot, Impact};
use ifecaro::models::multi_attr_check::{
    resolve_multi_attr_check, ActorAttrs, AttrInfluence, EventCheckConfig, InfluenceKind,
};
use serde_json::json;

#[test]
fn flag_only_updates_survive_both_documented_path_forms() {
    let impacts: Vec<Impact> = serde_json::from_value(json!([
        {"type":"flag", "character_id":"reader", "path":["traits_flags", "route", "north"], "value":true},
        {"type":"flag", "character_id":"reader", "path":["route", "step"], "value":2}
    ])).unwrap();
    let original = CharacterStateSnapshot::default();
    let updated = original.apply_impacts(&impacts);
    let saved = serde_json::to_string(&updated).unwrap();
    let restored: CharacterStateSnapshot = serde_json::from_str(&saved).unwrap();
    assert!(original.characters.is_empty());
    assert_eq!(
        restored.characters["reader"].traits_flags,
        json!({"route":{"north":true, "step":2}})
    );
}

#[test]
fn restored_routes_keep_separate_attributes_and_checks() {
    // All rolls succeed at threshold one. Only the chosen route changes
    // whether the actor has enough dice, so this test needs no random seed.
    let check = EventCheckConfig {
        actor_id: "reader".to_owned(),
        influences: vec![AttrInfluence {
            key: "courage".to_owned(),
            kind: InfluenceKind::Support,
            die_sides: 6,
            count_factor: 1.0,
            weight: None,
        }],
        base_required: 2,
        resist_to_extra_required: 0.0,
        success_threshold: 1,
    };
    let initial = CharacterStateSnapshot::default();
    for (value, expected) in [(1, false), (2, true)] {
        let effects: Vec<Impact> = serde_json::from_value(json!([
            {"type":"character_attribute","character_id":"reader","field":"courage","op":"add","value":value}
        ])).unwrap();
        let raw = serde_json::to_string(&initial.apply_impacts(&effects)).unwrap();
        let restored: CharacterStateSnapshot = serde_json::from_str(&raw).unwrap();
        let attributes =
            ActorAttrs::from([("courage".to_owned(), restored.characters["reader"].courage)]);
        assert_eq!(
            resolve_multi_attr_check(&check, &attributes).success,
            expected
        );
    }
}

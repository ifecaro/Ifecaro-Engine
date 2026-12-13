use ifecaro::components::story_content::should_show_choices_on_overlay_hide;

#[test]
fn overlay_hide_logic_respects_non_scrollable_tolerance() {
    // Desktop Chromium can report extra space even for a short passage.
    for (gap, expected) in [(0, true), (150, true), (400, true), (401, false)] {
        assert_eq!(
            should_show_choices_on_overlay_hide(false, false, true, 500 + gap, 500),
            expected,
            "scroll height exceeds the viewport by {gap}px"
        );
    }
}

#[test]
fn overlay_takes_precedence_and_revealed_choices_stay_visible_after_dismissal() {
    assert!(!should_show_choices_on_overlay_hide(
        true, true, true, 500, 500
    ));
    assert!(should_show_choices_on_overlay_hide(
        false, true, false, 1500, 500
    ));
    assert!(!should_show_choices_on_overlay_hide(
        false, false, false, 500, 500
    ));
}

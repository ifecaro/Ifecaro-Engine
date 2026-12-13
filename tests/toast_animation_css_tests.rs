use dioxus::document::{Document, Eval, NoOpDocument, StyleProps};
use dioxus::prelude::*;
use dioxus_toastr::{use_toast, ToastProvider};
use std::{cell::RefCell, rc::Rc};

// ToastProvider injects its stylesheet into the document head at mount time.
#[derive(Default)]
struct ToastDocument {
    css: RefCell<String>,
}

impl Document for ToastDocument {
    fn eval(&self, js: String) -> Eval {
        NoOpDocument.eval(js)
    }

    fn create_style(&self, props: StyleProps) {
        let Ok(css) = props.style_contents() else {
            panic!("Expected inline toast styles");
        };
        self.css.borrow_mut().push_str(&css);
    }
}

#[component]
fn NotifyOnce() -> Element {
    let toast = use_toast();
    use_hook(move || toast.info("Test notification"));
    rsx! {}
}

#[test]
fn timed_toast_uses_the_providers_entry_and_exit_animations() {
    let document = Rc::new(ToastDocument::default());
    let mut dom = VirtualDom::new(|| rsx! { ToastProvider { NotifyOnce {} } });
    dom.provide_root_context(document.clone() as Rc<dyn Document>);
    dom.rebuild_in_place();
    dom.render_immediate(&mut dioxus_core::NoOpMutations);

    let html = dioxus_ssr::render(&dom);
    assert!(html.contains("Test notification"));
    let (_, style) = html
        .split_once("animation:")
        .expect("Missing toast animation");
    let animations = style.split(';').next().unwrap();
    let css = document.css.borrow();
    for name in ["toast-in", "toast-out"] {
        assert!(
            animations
                .split(',')
                .any(|animation| animation.split_whitespace().any(|token| token == name)),
            "Toast must use {name}"
        );
        assert!(
            css.split("@keyframes").skip(1).any(|rule| {
                rule.split_once('{')
                    .is_some_and(|(key, _)| key.trim() == name)
            }),
            "Missing keyframes for {name}"
        );
    }
}

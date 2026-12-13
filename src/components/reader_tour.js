// The modal keeps the highlighted controls visible but inert, even above the
// fixed navbar. Dioxus owns steps and content; this module handles geometry.
export function mountReaderTour() {
    const dialog = document.getElementById("reader-tour");
    const card = dialog.querySelector(".tour-card");
    const body = card.querySelector(".tour-body");
    const spotlight = dialog.querySelector(".tour-spotlight");
    const panel = document.getElementById("reader-settings");
    const navbar = document.getElementById("app-navbar");
    const margin = 12;
    const gap = 14;
    const pad = 4;
    const clamp = (value, min, max) => Math.max(min, Math.min(value, max));

    function position() {
        const width = dialog.clientWidth;
        const height = dialog.clientHeight;
        const target = dialog.dataset.target;
        const cardWidth = card.offsetWidth;
        const nav = navbar?.getBoundingClientRect();
        // Keep the story at the reader's current position. Only scroll inside
        // the settings menu, which can be taller than a phone's viewport.
        const top = target === "reading" && nav?.top === 0 ? nav.bottom : 0;
        const bottom = target === "reading" && nav?.top > 0 ? nav.top : height;
        const anchors = document.querySelectorAll(`[data-tour="${target}"]`);
        card.style.removeProperty("--space");
        let box;
        for (const anchor of anchors) {
            if (panel?.contains(anchor)) {
                const bounds = panel.getBoundingClientRect();
                const rect = anchor.getBoundingClientRect();
                if (rect.top < bounds.top || rect.bottom > bounds.bottom) {
                    panel.scrollTop += rect.top - bounds.top - pad;
                }
            }
            const rect = anchor.getBoundingClientRect();
            if (rect.width && rect.height && rect.bottom > top && rect.top < bottom) {
                box = rect;
                // Follow the menu's existing layout, even on a short screen.
                if ((target === "theme" || target === "page-turn") &&
                    rect.left < cardWidth + gap + margin + pad &&
                    Math.max(rect.top, height - rect.bottom) < card.offsetHeight + gap + margin + pad) {
                    box = anchor.firstElementChild.getBoundingClientRect();
                }
                // The chapter heading spans the whole page. Measure only its
                // text, without introducing a wrapper into the story layout.
                if (target === "reading" && !anchor.firstElementChild) {
                    const range = document.createRange();
                    range.selectNodeContents(anchor);
                    const text = range.getBoundingClientRect();
                    if (text.width && text.height) box = text;
                }
                break;
            }
        }

        // If a target is missing (e.g. the chapter is still loading), the
        // instructions and all navigation remain available.
        spotlight.hidden = !box;
        if (!box) {
            card.dataset.side = "center";
            card.style.left = `${(width - cardWidth) / 2}px`;
            card.style.top = `${(height - card.offsetHeight) / 2}px`;
            return;
        }

        const padX = target === "reading" || target === "settings" ? 10 : pad;
        const left = Math.max(3, box.left - padX);
        const right = Math.min(width - 3, box.right + padX);
        const y = Math.max(top + 3, box.top - pad);
        let end = Math.min(bottom - 3, box.bottom + pad);
        // Long passages can fill the whole viewport. Light up a few lines.
        if (target === "reading") {
            end = Math.min(end, y + height / 3);
        }
        Object.assign(spotlight.style, {
            left: `${left}px`, top: `${y}px`, width: `${right - left}px`, height: `${end - y}px`,
        });

        const centerX = (left + right) / 2;
        const centerY = (y + end) / 2;
        let x = clamp(centerX - cardWidth / 2, margin, width - cardWidth - margin);
        let cardY;
        let side;
        if (target !== "settings" && target !== "reading" && left >= cardWidth + gap + margin) {
            side = "left";
            x = left - cardWidth - gap;
            cardY = clamp(centerY - card.offsetHeight / 2, margin, height - card.offsetHeight - margin);
        } else {
            const below = height - end >= y;
            side = below ? "below" : "above";
            const space = (below ? height - end : y) - gap - margin;
            card.style.setProperty("--space", `${Math.max(120, space)}px`);
            cardY = below ? end + gap : y - gap - card.offsetHeight;
            cardY = clamp(cardY, margin, height - card.offsetHeight - margin);
        }
        const offset = side === "left" ? centerY - cardY : centerX - x;
        const limit = side === "left" ? card.offsetHeight : cardWidth;
        card.style.setProperty("--arrow", `${clamp(offset, 24, limit - 24)}px`);
        card.dataset.side = side;
        card.style.left = `${x}px`;
        card.style.top = `${cardY}px`;
    }

    function showStep() {
        position();
        body.scrollTop = 0;
        card.querySelector(".tour-next").focus({ preventScroll: true });
    }

    dialog.showModal();
    const changes = new MutationObserver(showStep);
    changes.observe(dialog, { attributes: true, attributeFilter: ["data-target"] });
    const resize = new ResizeObserver(position);
    panel?.addEventListener("transitionend", position);
    resize.observe(dialog);
    resize.observe(card);
    for (const element of document.querySelectorAll("#app-navbar, #reader-settings, [data-tour], .story-content-container")) {
        resize.observe(element);
    }
    showStep();

    return () => {
        resize.disconnect();
        changes.disconnect();
        panel?.removeEventListener("transitionend", position);
        dialog.close();
        if (panel) panel.scrollTop = 0;
        const focus = dialog.dataset.target === "reading" ? ".story-content-container" : '[data-tour="settings"]';
        document.querySelector(focus)?.focus({ preventScroll: true });
    };
}

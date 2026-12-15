"""Exercise synthetic branches in a disposable browser with no external requests."""
import json
import shutil
import sys
from contextlib import contextmanager
from pathlib import Path
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright

from phase2_reader import CHAPTER, ORIGIN, START, paragraph


def scene(key, *options):
    node = paragraph(key, "Scene " + key)
    for caption, target, attrs in options:
        node["texts"][0]["choices"].append(caption)
        node["choices"].append(dict(type="goto", to=target, **attrs))
    return node


@contextmanager
def reader(browser, dist, env, nodes):
    mount = "/staging" if env == "staging" else ""
    database = "ifecaro-staging" if mount else "ifecaro"
    records = {"chapters": [{"id": CHAPTER, "order": 1, "titles": []}], "paragraphs": nodes}
    errors = []

    def serve(route):
        req = route.request
        path = urlsplit(req.url).path.removeprefix(mount + "/")
        if req.method == "GET" and req.url.startswith(ORIGIN + mount + "/"):
            for name, items in records.items():
                if path == f"db/api/collections/{name}/records":
                    return route.fulfill(json=dict(page=1, perPage=30, totalItems=len(items),
                                                   totalPages=1, items=items))
            if req.resource_type == "document":
                return route.fulfill(path=dist / "index.html")
            file = (dist / path).resolve()
            if file.is_relative_to(dist) and file.is_file():
                return route.fulfill(path=file)
        errors.append(req.url)
        return route.abort()

    page = browser.new_page(service_workers="block", locale="en-US")
    page.route("**/*", serve)
    page.route_web_socket("**/*", lambda ws: None)
    page.on("pageerror", lambda err: errors.append(str(err)))
    page.set_default_timeout(12000)
    page.add_init_script(f"window.dbName = {json.dumps(database)}; window.startId = {json.dumps(START)};" + """
        window.saved = async (store, key) => {
            const db = await new Promise((resolve, reject) => {
                const open = indexedDB.open(window.dbName);
                open.onsuccess = () => resolve(open.result);
                open.onerror = () => reject(open.error);
            });
            const get = db.transaction(store).objectStore(store).get(key);
            db.close();
            return new Promise((resolve, reject) => {
                get.onsuccess = () => resolve(get.result);
                get.onerror = () => reject(get.error);
            });
        };
    """)
    try:
        page.goto(ORIGIN + mount + "/en-US")
        page.locator(".tour-skip").click()
        page.locator(".story-content-container div.fixed.page-turn-block").click()
        page.get_by_text("Scene " + START, exact=True).wait_for()
        yield page
        assert not errors, errors
    finally:
        page.close()


def branches(browser, dist, env):
    options = []
    for label, delta in [("north", 7), ("south", -3)]:
        impacts = [
            dict(type="flag", character_id="tester", path=["route", label], value=True),
            dict(type="character_attribute", character_id="tester", field="stress", op="add", value=8),
            dict(type="relationship", from_id="tester", to_id="other", field="trust", op="add", value=delta),
        ]
        options.append((label, label, dict(impacts=impacts)))
    for label, trust in [("north", 7), ("south", -3)]:
        with reader(browser, dist, env, [scene(START, *options), scene("north"), scene("south")]) as page:
            page.get_by_text(label, exact=True).click()
            page.get_by_text("Scene " + label, exact=True).wait_for()
            page.wait_for_function("async () => !!(await saved('character_states', 'latest'))")
            page.wait_for_function("async () => (await saved('choices', 'chapter1'))?.length === 2")
            page.reload()
            page.get_by_text("Scene " + label, exact=True).wait_for()
            assert page.evaluate("saved('choices', 'chapter1')") == [START, label]
            snapshot = json.loads(page.evaluate("saved('character_states', 'latest')"))
            character = snapshot["characters"]["tester"]
            assert character["stress"] == 8
            assert snapshot["relationships"][0]["metrics"]["trust"] == trust
            assert character["traits_flags"] == {"route": {label: True}}, character["traits_flags"]


def blank_first_translation():
    node = paragraph("duplicate", " ")
    node["texts"].append(dict(node["texts"][0], paragraphs="A"))
    return node


def translations(browser, dist, env):
    nodes = [scene(START, ("", "ok", {}), ("Blank", "blank", {}),
                   ("Duplicate", "duplicate", {}), ("Valid", "ok", {})),
             scene("ok"), paragraph("blank", "  "), blank_first_translation()]
    with reader(browser, dist, env, nodes) as page:
        rows = page.locator("article ol li")
        rows.nth(3).wait_for()
        for index in [0, 1, 2]:
            assert "cursor-not-allowed" in rows.nth(index).get_attribute("class"), index
            rows.nth(index).click()
            page.locator(".story-content-container").press(str(index + 1))
        page.locator(".story-content-container").press("4")
        page.get_by_text("Scene ok", exact=True).wait_for()
        page.wait_for_function("async () => (await saved('choices', 'chapter1'))?.includes('ok')")


def multiple_targets(browser, dist, env):
    # A hidden target and a blank translation must never win the draw.
    nodes = [scene(START, ("Draw", ["missing", "blank", "ok"], {})),
             paragraph("blank", " "), scene("ok")]
    with reader(browser, dist, env, nodes) as page:
        assert not page.evaluate("saved('random_choices', window.startId + ':0')")
        page.get_by_text("Draw", exact=True).click()
        page.get_by_text("Scene ok", exact=True).wait_for()
        page.wait_for_function("""async () =>
            (await saved('random_choices', window.startId + ':0'))?.selectedChoice === 'ok'""")
        assert not page.evaluate("saved('choices', 'chapter1')")


def auto_read(browser, dist, env):
    nodes = [scene(START, ("Draw", ["north", "south"], {})),
             scene("north"), scene("south")]
    with reader(browser, dist, env, nodes) as page:
        # Reader mode should respect the saved draw, including after a reload.
        page.evaluate("""async () => {
            const db = await new Promise(resolve => {
                const req = indexedDB.open(window.dbName);
                req.onsuccess = () => resolve(req.result);
            });
            const tx = db.transaction(['settings', 'random_choices'], 'readwrite');
            tx.objectStore('settings').put('true', 'reader_mode');
            tx.objectStore('settings').put('true', 'settings_done');
            tx.objectStore('random_choices').put({
                originalChoices: ['north', 'south'], selectedChoice: 'south'
            }, window.startId + ':0');
            db.close();
            await new Promise(resolve => { tx.oncomplete = () => resolve(); });
        }""")
        page.reload()
        page.get_by_text("Scene south", exact=True).wait_for()
        page.wait_for_function("async () => (await saved('choices', 'chapter1'))?.includes('south')")
        assert not page.get_by_text("Scene north", exact=True).count()
        assert not page.locator("article ol li").count()


def timeouts(browser, dist, env):
    nodes = [
        scene(START, ("Early", "manual", dict(time_limit=1, timeout_to="absent, blank, duplicate, middle"))),
        scene("middle", ("Second", "manual", dict(time_limit=30, timeout_to="late"))),
        scene("manual"), scene("late"), paragraph("blank", " "), blank_first_translation(),
    ]
    with reader(browser, dist, env, nodes) as page:
        # The first timer must not expire the second choice at the same index.
        page.wait_for_function("async () => (await saved('disabled_choices', window.startId))?.includes(0)")
        page.get_by_text("Second", exact=True).wait_for()
        page.wait_for_function("async () => (await saved('choices', 'chapter1'))?.includes('middle')")
        assert not page.get_by_text("Scene late", exact=True).count()
        page.reload()
        page.get_by_text("Second", exact=True).wait_for()
        page.locator(".story-content-container div.fixed.page-turn-block").click()
        page.get_by_text("Second", exact=True).click()
        page.get_by_text("Scene manual", exact=True).wait_for()
        page.wait_for_function("async () => (await saved('choices', 'chapter1'))?.includes('manual')")
        assert page.evaluate("saved('choices', 'chapter1')") == [START, "middle", "manual"]


if __name__ == "__main__":
    source, env = sys.argv[1:]
    assert env in ("staging", "production")
    with sync_playwright() as pw:
        browser = pw.chromium.launch(
            executable_path=shutil.which("google-chrome") or shutil.which("chromium")
        )
        for check in [branches, translations, multiple_targets, auto_read, timeouts]:
            check(browser, Path(source).resolve(), env)
            print(check.__name__, "passed", flush=True)
        browser.close()

"""Run with Python Playwright and a built web/public directory. No network passthrough."""
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/configure-frontend.sh"
COLLECTIONS = {"chapters", "paragraphs", "characters", "relationships"}
CHAPTER = {"id": "chapter1", "order": 1, "titles": [{"lang": "en-US", "title": "Test chapter"}]}
PARAGRAPH = {"id": "paragraph1", "chapter_id": "chapter1", "choices": [],
             "texts": [{"lang": "en-US", "paragraphs": "Original text", "choices": []}]}


def check_release_loader():
    """Rebase a release image twice, as in the Docker and Termux steps."""
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "assets").mkdir()
        (root / "assets/ifecaro-abc.js").write_text('init({module_or_path: "/./staging/./assets/app.wasm"})')
        index = root / "index.html"
        index.write_text('<head><link href="./manifest.json"><link href=tailwind.css>'
                         '<script src="/assets/ifecaro-abc.js"></script></head>')
        for mount in ["/staging", "/team/test"]:
            tag = f'<meta name="ifecaro-base-path" content="{mount}">'
            subprocess.run(["sh", SCRIPT, mount, tag], cwd=root, check=True)
            html = index.read_text()
            assert html.count("ifecaro-base-path") == 1 and tag in html
            assert f'href="{mount}/manifest.json"' in html
            assert f"href={mount}/tailwind.css" in html
            loader = re.search(r'<script src="([^"]+)"', html)[1]
            assert loader.startswith(mount + "/assets/")
            assert f'"{mount}/assets/app.wasm"' in (root / loader.removeprefix(mount + "/")).read_text()


def exercise(browser, dist, env, mount, host="ifecaro.com", mode="normal"):
    print(env, host, mount, mode, flush=True)
    origin = "https://" + host
    tag = f'<meta name="ifecaro-base-path" content="{mount}">'
    subprocess.run(["sh", SCRIPT, mount, tag], cwd=dist, check=True)
    html = (dist / "index.html").read_text()
    assert html.count(tag) == 1
    if mode == "missing":
        html = html.replace(tag, "")
    if mode == "duplicate":
        html = html.replace(tag, tag + tag)
    if mode == "conflict":
        html = html.replace(tag, '<meta name="ifecaro-base-path" content="">')
    page = browser.new_page(service_workers="block", locale="en-US")
    page.set_default_timeout(30000)
    calls, invalid, assets = [], [], set()
    characters = []

    def intercept(route):
        req = route.request
        url = urlsplit(req.url)
        if "/db/api/" in url.path:
            prefix = origin + mount + "/db/api/collections/"
            if not req.url.startswith(prefix):
                invalid.append(req.url)
                return route.abort()
            collection = url.path.split("/collections/")[1].split("/")[0]
            calls.append((req.method, collection))
            if req.method != "GET":
                return route.fulfill(json=PARAGRAPH)
            items = {"chapters": [CHAPTER], "paragraphs": [PARAGRAPH],
                     "characters": characters}.get(collection, [])
            return route.fulfill(json=dict(items=items, page=1, totalPages=1,
                                           totalItems=len(items), perPage=30))
        if req.resource_type == "document":
            return route.fulfill(content_type="text/html", body=html)
        file = dist / url.path.removeprefix(mount + "/")
        if req.url.startswith(origin + mount + "/") and file.is_relative_to(dist) and file.is_file():
            assets.add(file.suffix)
            return route.fulfill(path=file)
        if url.path.endswith((".js", ".wasm", ".css", "manifest.json")):
            invalid.append(req.url)
        return route.abort()

    page.route("**/*", intercept)
    page.route_web_socket("**/*", lambda socket: None)
    page.on("console", lambda msg: print(msg.text[:400], flush=True) if "panicked at" in msg.text else None)
    page.on("pageerror", lambda error: invalid.append(str(error)))
    base = origin + mount
    if mode in ("conflict", "duplicate", "stripped"):
        page.goto(origin + "/en-US" if mode == "stripped" else base + "/en-US")
        page.get_by_text("已停止連線", exact=False).wait_for()
        assert not calls and not invalid, (calls, invalid)
        assert not page.evaluate("() => indexedDB.databases()")
        page.close()
        return

    def check(dashboard):
        page.locator("#app-navbar").wait_for(state="attached")
        expected = COLLECTIONS if dashboard else {"chapters", "paragraphs"}
        for _ in range(100):
            if expected <= {name for method, name in calls if method == "GET"}:
                break
            page.wait_for_timeout(50)
        assert expected <= {name for method, name in calls if method == "GET"}, calls
        assert not invalid, invalid
        assert page.url.startswith(base + "/"), page.url
        assert {".js", ".wasm", ".css"} <= assets, assets

    def check_impact_editor():
        page.get_by_text("Select Chapter", exact=True).last.click()
        page.get_by_text("Test chapter", exact=True).last.click()
        page.get_by_text("Add Option", exact=True).first.click()
        add = page.get_by_text("Add impact", exact=True).first
        add.wait_for()
        if not characters:
            assert add.is_disabled(), "The editor must not invent a default character"
            return
        add.click()
        options = page.locator('select:has(option[value="actor_a"]) option')
        options.first.wait_for(state="attached")
        assert options.evaluate_all("rows => rows.map(o => o.value)") == ["actor_a"]

    # A previous staging visit in this tab must not change production history.
    page.add_init_script("sessionStorage.setItem('ifecaro_staging_prefix', 'true')")
    page.goto(base + "/")
    check(False)
    databases = page.evaluate("() => indexedDB.databases()")
    expected = "ifecaro-staging" if env == "staging" else "ifecaro"
    assert [db["name"] for db in databases] == [expected], databases
    assert "ENV=" not in page.locator("body").inner_text()
    for path in ("/en-US", "/en-US/dashboard"):
        calls.clear()
        page.goto(base + path + "?debugmode=true")
        check(path.endswith("dashboard"))
        assert urlsplit(page.url).path == mount + path, page.url
        page.get_by_text(f"ENV={env}", exact=False).first.wait_for(state="attached")
        if path.endswith("dashboard"):
            check_impact_editor()
            characters.append({"id": "actor_a", "char_id": "A", "role": None})
        calls.clear()
        page.reload()
        check(path.endswith("dashboard"))
        assert urlsplit(page.url).path == mount + path, page.url
        if path.endswith("dashboard"):
            check_impact_editor()
    # Hold a write transaction while the story enqueues a disabled-choice read.
    # Release it only after the router has unmounted the reader.
    page.evaluate("""async name => {
        const db = await new Promise(resolve => {
            const req = indexedDB.open(name);
            req.onsuccess = () => resolve(req.result);
        });
        const get = IDBObjectStore.prototype.get;
        IDBObjectStore.prototype.get = function(key) {
            if (this.name === 'disabled_choices' && this.transaction.mode === 'readonly')
                window.readerQueued = true;
            return get.call(this, key);
        };
        window.releaseReader = () => { window.done = true; IDBObjectStore.prototype.get = get; };
        const tx = db.transaction('disabled_choices', 'readwrite');
        const store = tx.objectStore('disabled_choices');
        const keepAlive = () => {
            if (!window.done) store.count().onsuccess = keepAlive;
        };
        keepAlive();
        tx.oncomplete = () => db.close();
    }""", expected)
    page.locator("#app-navbar a").first.evaluate("a => a.click()")
    page.wait_for_url(re.compile(re.escape(base) + r"/en-US(\?|$)"))
    page.wait_for_function("() => window.readerQueued")
    calls.clear()
    page.locator("#app-navbar a").nth(1).evaluate("a => a.click()")
    page.wait_for_url(re.compile(re.escape(base) + r"/en-US/dashboard"))
    page.evaluate("window.releaseReader()")
    if not {"characters", "relationships"} <= {name for _, name in calls}:
        page.wait_for_timeout(500)
    assert {"characters", "relationships"} <= {name for _, name in calls}, calls
    for method in ("POST", "PATCH"):
        page.get_by_text("Select Chapter", exact=True).last.click()
        page.get_by_text("Test chapter", exact=True).last.click()
        if method == "PATCH":
            page.get_by_text("Edit Mode", exact=True).click()
            page.get_by_text("Select Paragraph", exact=True).last.evaluate("el=>el.click()")
            page.get_by_text("Original text", exact=False).last.evaluate("el=>el.click()")
        page.get_by_placeholder("Paragraph Content").fill("Local test " + method)
        with page.expect_request(lambda req: req.method == method) as submitted:
            page.get_by_text("Submit", exact=True).click()
        suffix = "/paragraph1" if method == "PATCH" else ""
        assert submitted.value.url == base + "/db/api/collections/paragraphs/records" + suffix
        if method == "POST":
            page.get_by_placeholder("Paragraph Content").wait_for(state="detached")
        else:
            page.get_by_text("Submitted successfully!", exact=True).last.wait_for(state="attached")
    assert not invalid, invalid
    page.close()


if __name__ == "__main__":
    check_release_loader()
    source, env = sys.argv[1:]
    assert env in ("staging", "production")
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(
            executable_path=shutil.which("google-chrome") or shutil.which("chromium")
        )
        cases = [("", "ifecaro.com", "normal")] if env == "production" else [
            ("/staging", "ifecaro.com", mode)
            for mode in ("normal", "missing", "duplicate", "conflict", "stripped")
        ] + [("", "preview.example", "normal"), ("/team/test", "preview.example", "normal")]
        for mount, host, mode in cases:
            with tempfile.TemporaryDirectory() as tmp:
                dist = Path(tmp) / "dist"
                shutil.copytree(source, dist)
                exercise(browser, dist, env, mount, host, mode)
        browser.close()

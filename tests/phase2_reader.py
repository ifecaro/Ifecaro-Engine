"""Run isolated IndexedDB tests, optionally followed by two built frontend variants."""
import json
import re
import shutil
import sys
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]


def check_storage(browser):
    def intercept(route):
        path = urlsplit(route.request.url).path
        if path == "/":
            return route.fulfill(content_type="text/html", body="<!doctype html>")
        if path == "/player.js":
            return route.fulfill(path=ROOT / "src/services/indexeddb_js.js")
        if path == "/test.js":
            return route.fulfill(path=ROOT / "tests/player_storage.js")
        return route.abort()

    for case in ["testStorage(0, false)", "testStorage(5, false)", "testStorage(6, false)",
                 "testStorage(6, true)", "testUpgradeFailure()"]:
        page = browser.new_page(service_workers="block")
        page.route("**/*", intercept)
        page.goto("https://storage.example/")
        page.evaluate(f"async () => (await import('/test.js')).{case}")
        page.close()
        print(case, "passed", flush=True)


ORIGIN = "https://ifecaro.com"
START = "storystartpoint"
END = "destination"
CHAPTER = "chapter1"


def paragraph(node, text, target=None):
    return {
        "id": node, "chapter_id": CHAPTER,
        "choices": [{"to": target, "type": "goto"}] if target else [],
        "texts": [{"lang": "en-US", "paragraphs": text, "choices": ["Continue"] if target else []}],
    }


def check_builds(browser, production, staging):
    context = browser.new_context(service_workers="block", locale="en-US")
    errors, calls = [], set()
    fault = None
    data = {
        "chapters": [
            {"id": "settingschapter", "order": 0, "titles": []},
            {"id": CHAPTER, "order": 1, "titles": [{"lang": "en-US", "title": "Second chapter"}]},
        ],
        "paragraphs": [paragraph(START, "Opening scene", END), paragraph(END, "Saved scene")],
    }

    def intercept(route):
        req = route.request
        url = urlsplit(req.url)
        if url.netloc != "ifecaro.com" or req.method != "GET":
            errors.append(req.url)
            return route.abort()
        mount = "/staging" if url.path.startswith("/staging/") else ""
        path = url.path.removeprefix(mount + "/")
        if path.startswith("db/api/collections/"):
            collection = path.split("/")[3]
            number = int(parse_qs(url.query).get("page", ["1"])[0])
            calls.add((mount, collection, number))
            records = data[collection]
            if fault and collection == fault[0] and number == 2:
                if fault[1] == "invalid":
                    return route.fulfill(content_type="application/json", body='{"items":[')
                return route.fulfill(status=503)
            page = dict(items=records[number-1:number], perPage=1, totalItems=len(records),
                        page=number, totalPages=len(records))
            return route.fulfill(content_type="application/json", body="\ufeff" + json.dumps(page))
        dist = staging if mount else production
        if req.resource_type == "document":
            return route.fulfill(path=dist / "index.html")
        file = (dist / path).resolve()
        if file.is_relative_to(dist) and file.is_file():
            return route.fulfill(path=file)
        errors.append(req.url)
        return route.abort()

    context.route("**/*", intercept)
    context.route_web_socket("**/*", lambda ws: None)
    context.set_default_timeout(30000)
    context.on("weberror", lambda exc: errors.append(str(exc.error)))
    prod = context.new_page()
    prod.goto(ORIGIN + "/en-US?debugmode=true")
    prod.locator(".tour-skip").click()
    prod.locator(".story-content-container div.fixed.page-turn-block").click()
    prod.get_by_text("Continue", exact=True).last.click()
    prod.get_by_text("Saved scene", exact=False).first.wait_for()
    prod.wait_for_function("""async () => {
        const db = await new Promise(resolve => {
            const req = indexedDB.open('ifecaro');
            req.onsuccess = () => resolve(req.result);
        });
        const req = db.transaction('choices').objectStore('choices').get('chapter1');
        db.close();
        return new Promise(resolve => { req.onsuccess = () => resolve(req.result?.includes('destination')); });
    }""")
    prod.reload()
    prod.get_by_text("Saved scene", exact=False).first.wait_for()
    assert not prod.locator("#reader-tour").count()
    print("Cross-page choice and production reload passed", flush=True)

    test = context.new_page()
    test.goto(ORIGIN + "/staging/en-US?debugmode=true")
    test.locator(".tour-skip").click()
    test.get_by_text("Opening scene", exact=False).first.wait_for()
    assert not test.get_by_text("Saved scene", exact=False).count()
    test.locator(".story-content-container div.fixed.page-turn-block").click()
    test.get_by_text("Continue", exact=True).last.click()
    test.get_by_text("Saved scene", exact=False).first.wait_for()
    test.reload()
    test.get_by_text("Saved scene", exact=False).first.wait_for()
    test.locator('[data-tour="settings"]:visible').first.click()
    test.get_by_text("Clear all story choices", exact=True).last.click()
    test.get_by_text("Choices cleared successfully.", exact=True).first.wait_for()
    test.reload()
    test.get_by_text("Opening scene", exact=False).first.wait_for()
    assert not test.locator("#reader-tour").count()
    prod.reload()
    prod.get_by_text("Saved scene", exact=False).first.wait_for()
    for mount in ["", "/staging"]:
        for collection in data:
            assert (mount, collection, 2) in calls, calls
    assert {db["name"] for db in prod.evaluate("() => indexedDB.databases()")} == {
        "ifecaro", "ifecaro-staging"}
    print("Same-origin tours and staging clear passed", flush=True)

    # Reuse a single tab to exercise sessionStorage as well as IndexedDB.
    prod.evaluate("() => sessionStorage.setItem('ifecaro_language', 'zh-TW')")
    prod.goto(ORIGIN + "/staging/")
    prod.wait_for_url(ORIGIN + "/staging/en-US")
    assert prod.evaluate("sessionStorage.getItem('ifecaro_language')") == "zh-TW"
    assert prod.evaluate("sessionStorage.getItem('ifecaro-staging_language')") == "en-US"
    for collection in data:
        for error in ["invalid", "503"]:
            fault = (collection, error)
            test.reload()
            test.locator(".story-load-error").wait_for()
            # A complete paragraph list alone still exposes playable choices
            # when the second page of the chapter list fails.
            assert not test.locator(".story-content-container").count(), fault
            assert not test.locator("article ol li").count(), fault
        print(collection, "page two JSON and HTTP failures passed", flush=True)
    fault = None
    for page, mount, width in [(prod, "", 1280), (test, "/staging", 390)]:
        page.set_viewport_size({"width": width, "height": 844})
        page.goto(ORIGIN + mount + "/en-US/login?node_runtime_demo=1&debugmode=true")
        button = page.get_by_role("button", name="下一步（runCurrentNode）")
        button.click()
        page.get_by_text(re.compile("Node: camp_(success|failure)")).wait_for()
        assert page.locator('link[rel="preload"][as="font"]').count() == 0
        manifest_url = page.locator('link[rel="manifest"]').evaluate("link => link.href")
        assert manifest_url == ORIGIN + mount + "/manifest.json", manifest_url
        resources = page.evaluate("""async url => {
            const manifest = await (await fetch(url)).json();
            const resolve = path => new URL(path, url).href;
            const icons = await Promise.all(manifest.icons.map(async icon => {
                const response = await fetch(resolve(icon.src));
                return [response.url, response.status, response.headers.get('Content-Type')];
            }));
            return {start: resolve(manifest.start_url), scope: resolve(manifest.scope), icons};
        }""", manifest_url)
        assert resources["start"] == resources["scope"] == ORIGIN + mount + "/"
        assert resources["icons"]
        for url, status, mime in resources["icons"]:
            assert url.startswith(ORIGIN + mount + "/img/icons/") and status == 200 and mime == "image/png"
    print("Manifest scope, icons and desktop/mobile demo clicks passed", flush=True)
    assert not errors, errors
    context.close()


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = pw.chromium.launch(
            executable_path=shutil.which("google-chrome") or shutil.which("chromium")
        )
        check_storage(browser)
        if len(sys.argv) > 1:
            prod, stage = (Path(arg).resolve() for arg in sys.argv[1:])
            check_builds(browser, prod, stage)
        browser.close()

"""Run isolated IndexedDB tests, optionally followed by two built frontend variants."""
import shutil
import sys
from pathlib import Path
from urllib.parse import urlsplit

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


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium") or shutil.which("google-chrome"))
        check_storage(browser)
        browser.close()

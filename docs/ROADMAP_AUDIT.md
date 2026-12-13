# IFC-000　Ifecaro 現況與驗收報告

2026-12-13 UTC · [main @ acfa6768689fa3b943706556fa813bf8514fd521](https://github.com/ifecaro/Ifecaro-Engine/tree/acfa6768689fa3b943706556fa813bf8514fd521) · [Roadmap](../ROADMAP.md)

> **Staging 的讀取請求指向正式站 API。** 在 `/staging/zh-TW` 與 Dashboard 直接開啟及重整均可重現。[瀏覽器對照實驗](#staging)顯示，僅在測試回應補上部署路徑，故事請求就從 0/4 變成 4/4 走 Staging。建議在驗證隔離前暫停從 Staging 編輯或發布。這次擷取請求目的地並攔截回應，沒有測試線上寫入，也無證據顯示正式資料曾被改動。

[PR 摘要](#summary) · [基準與測試](#scope) · [路由](#staging) · [建置與發佈](#delivery) · [安全](#security) · [VPS 查核](#vps) · [版本](#version) · [載入](#loader) · [狀態](#state) · [Web](#web) · [節點圖](#graph) · [分支](#branches) · [工具](#tools) · [閱讀](#reader)

<a id="summary"></a>

## PR 摘要

**建議標題**　`docs(IFC-000): 盤點 main、驗證兩站產物與第一章分支`

本次僅新增 `ROADMAP.md` 和 `docs/ROADMAP_AUDIT.md`。將附件的歷史假設與目前可驗證行為分開。未修改產品、工作流程、部署設定、VPS、資料庫或劇情。未推送、開 PR 或發布。

| 目前結論 | IFC ID | 判定與限制 |
|---|---|---|
| 已驗收 · 3 | [IFC-000](#scope)、[IFC-105](#version)、[IFC-301](#graph) | 盤點完成、條件式版本標籤符合現行設計、已建立公開第一章索引。索引驗收只涵蓋匿名可讀內容。 |
| 待實作 · 3 | [IFC-101](#staging)、[IFC-201](#loader)、[IFC-202](#state) | 跨環境請求、IndexedDB 升級依賴首次呼叫順序、同源共用存檔均已重現。 |
| 待驗收 · 3 | [IFC-102](#delivery)、[IFC-203](#web)、[IFC-306](#validation) | 缺整套部署與回復演練。前端仍有資源及操作問題。分支與多語驗證未通過。 |
| 受阻 · 3 | [IFC-103](#security)、[IFC-104](#php)、[IFC-305](#branches) | 缺 VPS 配置與版本、Contabo 通知原文和作者端發布資料。 |
| 待決策 · 6 | [IFC-302](#branches)、[IFC-303](#branches)、[IFC-304](#branches)、[IFC-401](#tools)、[IFC-402](#tools)、[IFC-403](#reader) | 先由作者核定分支開放及狀態，再決定 AI 工作流程與 Journal 的需求。 |
| 已取代／不適用 · 整項 0 | IFC-102、IFC-201、IFC-203 的部分前提 | GitHub 預發行已移除，現用 GHCR。CI 入口為 `dx`。現行 Loader 取用 JSON，二進位檔與錯誤 Key 測例不適用。未找到曾上線的二進位格式或其遷移證據。 |

**測試摘要**　原生 Rust 測試 366 次、兩個部署工具套件 20 次、Chrome WASM 案例 15 次均通過。另以 Chromium 檢查 4 種本機建置，16 個桌面案例通過。公開 API 路徑、同源進度、IndexedDB 升級順序、模擬分頁與行動版示範操作仍有缺口。

### 建議先做三件事

1. **IFC-101**　修復實際瀏覽器的 API 目的地。健康檢查、環境標籤和版本一致仍可能連錯環境。
2. **IFC-103**　同步比對兩站的資料掛載、PocketBase 權限、主機可達性及備份。依實機結果收斂對外連接埠，避免破壞 Staging 代理。
3. **IFC-202**　隔離同源儲存，保留既有正式進度。僅此風險從 P1 提高到 P0。與 IFC-201 共用升級測試，獨立處理 schema 修復。尚無足夠證據要求新增帳號存檔服務。

### 下一個獨立 PR　IFC-101

**範圍**　統一 `src/constants/config.rs`、入口 HTML 和部署工具交付的站台路徑。查明實際採用的部署入口及環境變數來源。讓瀏覽器在設定缺失或互相衝突時阻止跨環境請求並提示錯誤。維持獨立網域和自訂掛載能力。加入針對最終發佈頁面的測試。資料遷移、主機改動、內容編輯和實際部署另案處理。

**驗收條件**

- 分別測試正式根路徑、`/staging/`、語系深層頁面和 Dashboard 的直接開啟、重新整理與站內導覽。四個集合的請求都要符合該環境。Staging 到正式 API 的請求數為零。
- 覆蓋缺少 meta、錯誤編譯值、代理移除前綴、相對資源與不一致配置。以隔離的假後端攔截讀取和模擬新增、修改，確認錯誤時不送往正式站。
- 對照 `version.json`、兩站健康檢查、實際 JS／WASM／CSS、條件式標籤與瀏覽器 Network。保留目前通過的重整及版本行為。正式開放前另由維運人員確認兩個後端的資料隔離。

<a id="scope"></a>

## IFC-000　已驗收 · 基準與重現環境

### 取證範圍

- 透過 GitHub 與 `git ls-remote origin refs/heads/main` 交叉核對上述 SHA。#241 於 2026-12-13 20:51:10 UTC 合併。工作目錄原為 `work@58954ba`（#240），最初的遠端追蹤參照也落後。以 `git fetch --no-tags --no-write-fetch-head origin refs/heads/main` 取得物件，`git worktree add --detach <隔離目錄> acfa6768689fa3b943706556fa813bf8514fd521` 查核。檔案行號均指該 SHA，避免混用舊相依版本。
- `git ls-files` 計 265 個檔案、7 份 Markdown。未有同用途清單。沿用根目錄及 `docs/`。`README.md:63–124,319–367,609–634,889–945` 涵蓋開發、Termux、部署及測試。`nginx/vps/README.md`、`pocketbase/README.md` 為操作參考。`docs/Test-Documentation.md:5`、`tests/README.md:3`、`tests/README_dashboard_tests.md` 的測試數為歷史記錄。`docs/choice_impacts_design.md:42–46,161–171` 為設計文件。
- **證據分層**　原始碼證明設計。Actions、GHCR 證明特定產物。公開 HTTPS 與瀏覽器證明該時點對外行為。隔離重播可驗證用戶端狀態與錯誤處理。上述證據均無法識別 VPS 實際容器、管理權限或是否共用資料卷。
- Linux x86_64、Debian 13。使用與 PR 及前端 CI 相同的 Rust `1.95.0`、Cargo `1.95.0`、`wasm32-unknown-unknown`、Dioxus CLI `0.7.10`、wasm-bindgen `0.2.130`。Node `24.22.3`、npm `11.19.1`、Tailwind `4.3.5`、Docker `29.9.2`、Compose `2.40.3`、Chromium `156.0.8078.79`、Playwright Python `1.62.0`。測試時指定工具版本，未改 repo 鎖檔。
- `Cargo.toml:1–4,24–25,47,96–116`、`Cargo.lock` 和 `.github/workflows/pr-build.yml:26–49` 為基準。`.cargo/config.toml:1–2` 抑制警告，綠燈不代表無警告。先前工具鏈及下載器與 CI 有差異，改用相符版本及本機快取。沒有修改程式來規避測試。

### 執行記錄

在隔離 checkout 內設定 `RUSTUP_TOOLCHAIN=1.95.0`、`SKIP_TAILWIND=1`、`CARGO_BUILD_JOBS=4`，加入本機工具至 PATH。下表編號供後文引用。

| 編號 | 命令或操作 | 結果 |
|---|---|---|
| T1 | `npm ci --no-audit --no-fund`，另跑 `node_modules/.bin/tailwindcss -m -i ./src/input.css -o ../audit.css` | 安裝 31 個套件，壓縮成功。CSS 僅輸出到隔離目錄。 |
| T2 | `cargo check --locked --all-targets` | 通過。 |
| T3 | `cargo test --locked --no-fail-fast -- --test-threads=1` | 366 次通過，失敗及忽略各 0，包括 2 次文件測試。lib 與 main 各跑 112 次，其中有重複模組，參見 `src/lib.rs:1–11`、`src/main.rs:9–19`。原生測試數不包含瀏覽器專屬案例。 |
| T4 | 在隔離副本對 `tools/deploy-remote/Cargo.toml` 和 `tools/tag-production/Cargo.toml` 各跑 `cargo test --manifest-path <檔案> -- --test-threads=1`。對 `scripts/*.sh` 逐檔跑 `bash -n` | 18 + 2 次通過，5 個腳本語法通過。沒有執行部署或重新標記映像的主程式。 |
| T5 | `dx build --locked --platform web --bin ifecaro`，再以 `dx build --locked --release --platform web --bin ifecaro` 驗 PR 模式 | 兩者成功。開發建置第一次自動下載 esbuild 遇到憑證錯誤，改用本機 esbuild 0.27.3、Binaryen 129 和 `NO_DOWNLOADS=1` 重試。 |
| T6 | [環境建置與 WASM 測例](#web) | 獨立記錄瀏覽器套件結果和本機建置限制。 |
| T7 | [Compose 與 Nginx](#security)、[映像比對及靜態回復](#delivery) | 語法與靜態回復通過。未啟動兩站服務或真實後端。 |
| T8 | [公開 GET 及瀏覽器攔截](#staging)、[版本](#version) | 重現跨環境目的地。GET 版本與健康回應通過。 |
| T9 | [JSON 與 IndexedDB](#loader)、[分支與進度](#state)、[閱讀導覽](#reader) | 隔離回放發現升級順序及同源存檔問題。 |
| T10 | [公開節點分析](#graph)、[作者比對](#branches)、[程式碼檢索](#tools) | 索引完成，發布完整性仍未通過。 |

沒有 VPS、Contabo 原通知、後台 schema／rules、授權測試帳號、私人底稿、真實裝置及可還原的測試備份。未執行 SSH、遠端部署、實際寫入、權限變更、資料遷移、實機回滾、快取清除或外部連接埠探測。其餘限制隨各項列出。

<a id="staging"></a>

## IFC-101　待實作 · Staging 頁面可開，API 目的地錯誤

### 公開站台與瀏覽器（T8）

2026-12-13 22:01:00–14 UTC 從 `https://ifecaro.com` 讀取公開端點，22:09–10 以 Chromium 重查。匿名、無既有 Cookie、不跟隨非預期重新導向。可用下列唯讀指令重查，`curl` 使用 GET，僅顯示必要欄位。

```bash
site=https://ifecaro.com
for base in '' /staging; do
  curl -fsS -H 'Cache-Control: no-cache' "$site$base/version.json" |
    jq '{app_version,git_sha,build_time,runtime_deployment_config}'
  curl -fsS "$site$base/db/api/health" | jq '{code}'
  for path in /zh-TW /zh-TW/dashboard /tailwind.css; do
    curl -sS -o /dev/null -w '%{http_code} %{content_type}\n' "$site$base$path"
  done
  curl -fsS "$site$base/zh-TW" | grep -Eo '<(meta|script|link)[^>]*(ifecaro-base-path|assets/|tailwind.css|manifest.json)[^>]*>' || true
done
for path in /staging /zh-TW/staging /staging/db; do
  curl -sS -o /dev/null -w '%{http_code} %{redirect_url}\n' "$site$path"
done
```

| 觀測 | Production | Staging |
|---|---|---|
| `version.json` | 200，0.15.1，acfa676，21:03:50Z | 200，0.15.1，acfa676，21:03:35Z |
| `db/api/health` | HTTP 200，JSON code 200 | HTTP 200，JSON code 200 |
| 語系首頁、Dashboard | 200 HTML，頁面初始化 | 200 HTML，直接進入與重整成功 |
| HTML SHA-256 前 12 碼 | `1121a3a5e3c4`，與產物相同 | `24a5a01674ce`，產物為 `c573295ac5d3` |
| 初次進入故事的 API 目的地 | `/db/api/`，符合預期 | **`/db/api/`，預期 `/staging/db/api/`** |

- `/staging`、`/zh-TW/staging`、`/staging/db` 依序 302 至 `/staging/`、`/staging/zh-TW`、`/staging/db/`。這次沒有重現 502。兩站版本回應皆有 `Cache-Control: no-store`、`CF-Cache-Status: DYNAMIC`。JS、CSS 取樣為 MISS、`max-age=14400`，與發佈檔相符，沒有需要清除全部快取的證據。
- 兩站 `runtime_deployment_config=true`。比對 Staging 的 `/dist/index.html` 與對外 HTML，差異僅見 manifest 與 Tailwind 前綴調整，兩者都沒有 `meta[name=ifecaro-base-path]`。版本欄位只顯示支援能力。
- 清空測試環境、停用 service worker。以瀏覽器直接取公開文件及靜態檔，攔截全部 API，僅對 chapters、paragraphs 回放匿名快照，其他集合回空清單，阻擋非 GET。`/staging/zh-TW?debugmode=true` 顯示 `v0.15.1 · ENV=staging`。兩組章節和段落讀取都指向 `/db/api/collections/{chapters,paragraphs}/records`。`/staging/zh-TW/dashboard` 另見 `characters` 和 `relationships` 也走正式路徑。重整後同樣指向正式路徑。
- 在隔離環境重播同一份 HTML、JS 和 WASM。僅於記憶體的 `<head>` 加上 `<meta name="ifecaro-base-path" content="/staging">`，章節與段落的四次請求全部改走 `/staging/db/api/`，兩組均顯示兩個初始選項。另用本機預設 API 值的 Staging 建置、相同網址和攔截器回放，請求正確走測試前綴。此結果提供最小修正方向。未取得站台變數、入口代理或部署紀錄，尚不能斷定哪一步造成設定缺失。

**可重現的目的地檢查**　在已安裝 Playwright 和 Chromium 的隔離目錄執行 `python -` 並輸入下列內容。這是精簡的路由檢查，使用空集合即可觀察發出的 URL。重演完整導覽則以 [T10](#graph) 的本機快照替換對應回應。

```python
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright
import re

def intercept(route):
    req = route.request
    u = urlsplit(req.url)
    if req.method != "GET" or u.netloc != "ifecaro.com" or u.scheme != "https":
        return route.abort()
    if "/db/api/" in u.path:
        print(u.path)
        return route.fulfill(json=dict(items=[], page=1, perPage=30,
                                       totalItems=0, totalPages=0))
    if re.fullmatch(r"(/staging)?/(zh-TW(/dashboard)?|assets/[\w.-]+|tailwind.css|manifest.json|public/fonts/[\w.-]+)", u.path):
        return route.continue_()
    return route.abort()

with sync_playwright() as w:
    browser = w.chromium.launch(executable_path="/usr/bin/chromium", headless=True)
    for path in ("/staging/zh-TW?debugmode=true", "/staging/zh-TW/dashboard", "/zh-TW?debugmode=true"):
        ctx = browser.new_context(service_workers="block", locale="zh-TW")
        ctx.route("**/*", intercept)
        page = ctx.new_page()
        print(path)
        page.goto("https://ifecaro.com" + path, wait_until="domcontentloaded")
        for attempt in range(2):
            if attempt:
                page.reload(wait_until="domcontentloaded")
            page.wait_for_function("document.querySelector('#app-root')?.innerText.length > 8")
            page.wait_for_timeout(600)
            print("meta", page.locator("meta[name=ifecaro-base-path]").count())
        ctx.close()
    browser.close()
```

### 追查範圍與影響

`src/constants/config.rs:10–118` 優先取文件 meta 與目前 origin 組合 API，否則依編譯值、目前路徑與環境決定。`/staging` 對明確等於設定中正式 URL 的值已有防護，單靠比對設定字串仍不足以證明實際隔離。`src/contexts/chapter_context.rs:49–56`、`src/contexts/paragraph_context.rs:171–179` 和 `src/pages/story.rs:227–244,575–589,742–759` 都會讀取。`src/pages/dashboard.rs:226,252,1000–1055` 新增及修改共用同一基址，故有錯寫風險。沒有嘗試繞過權限或送出真實寫入。

`scripts/deploy-termux.sh:271–279,319–363,405–451` 在啟動後處理路徑、meta 與靜態檢查。`tools/deploy-remote/src/main.rs:112–128,237–249` 另有改寫 HTML 的流程，未見相同的 meta 注入。無法從公開 HTML 反推實際執行的是哪支工具。最小修正與驗收見 [IFC-101 下一個 PR](#summary)。

**歷史查證**　[#236](https://github.com/ifecaro/Ifecaro-Engine/pull/236) 確實存在，標題為 *Fail fast on missing staging nginx config*。2026-05-30 04:35:55 UTC 合併到 main，`4cbe2ede9deb219f006f9b98ff2291ec46d8f61e`，[CI 通過](https://github.com/ifecaro/Ifecaro-Engine/actions/runs/26674642955)。`5da316f` 處理掛載來源與遠端路徑，`c4b90e3` 序列化環境測試。`docker-compose.staging.yml:50–55` 的 `create_host_path: false` 仍在。適用於設定檔缺失，不能證明 VPS 掛載正確或本次路由問題已修復。

<a id="delivery"></a>

## IFC-102　待驗收 · Actions、映像、部署與回復

### 觸發條件與實際產物（T2–T8）

| 流程 | 原始碼及運作方式 | 已查證的執行 |
|---|---|---|
| 送往 main／master 的 PR | `.github/workflows/pr-build.yml:3–49` 在開啟、同步、重開、轉草稿、可審查時，以唯讀權限測試合併結果，執行 T2、T3、T5。 | [#241](https://github.com/ifecaro/Ifecaro-Engine/pull/241) 的 [PR 執行 49159237801](https://github.com/ifecaro/Ifecaro-Engine/actions/runs/49159237801) 兩個 job 均成功。 |
| 同庫非 Dependabot PR，含草稿 | `.github/workflows/pr-build.yml:51–139` 在 staging 環境另取 PR head，以 `GITHUB_TOKEN` 的 packages 寫入權限建立 `pr-<編號>-<SHA>-staging`，驗證指定產物再更新 `latest-staging`。 | head `3a42f85974b946eed9c46ba69087ad10752c0376`，映像 digest `sha256:c8d43b570532916a87c3401b6bbd598572c4a864070cb957429971b5b7a93ce6`。 |
| main／master push | `.github/workflows/ci.yml:3–73,74–176,179–257` 建置開發映像及 production、staging 矩陣。依環境取 API 變數，推送後按 digest 查 URL 字串和版本檔。 | [push 49162228747](https://github.com/ifecaro/Ifecaro-Engine/actions/runs/49162228747) 成功。開發 job `151233558130` 產生 `ifecaro-development:latest`、`v0.15.1-beta168`。正式與 Staging job 為 `151233558319`、`151233558436`。 |

**目前由人工觸發部署。** 兩份 workflow 均未見 Actions 登入 VPS。手動部署便於先核對版本與資料風險，但入口差異會增加配置漂移。保留人工核可，若有自動化需求再決定權限和保護條件。環境變數名稱與 workflow 權限可見。實際值、審核人、主機密鑰保管和兩站 secrets 的隔離未能核實。API URL 會編入前端，不能當作秘密。CI 的字串存在檢查無法判定執行時選用了哪個 URL。

`Dockerfile.frontend:1–14,25–30,43–70` 分段建置 Rust、dx、Tailwind、Web 與 `version.json`，由 Alpine 3.20 承載 `/dist`。`Dockerfile:1–16,38–41` 為 Arch 開發工具映像。正式標籤為 `latest`、`0.15.1-production`，測試標籤為 `latest-staging`、`0.15.1-staging`。同版本可再建置，同庫 PR 也可更新測試浮動標籤，回復時應保存每次的完整 digest。

| GHCR 路徑 `ghcr.io/ifecaro/ifecaro-engine@sha256:` | 取自 Actions 並實際拉取的 digest |
|---|---|
| Production #241 | `7f40dc879920f0c7f2c85cf6d2fe684c1f934ab4f15aa56a8aefc0f963eeb991` |
| Staging #241 | `58729702c056fd60c2a884276f514d38252ba98225bc1076314048d33195370e` |
| Staging #240 | `c845ae5dcdcae4948f4792cea91712a1ee705e5fbbb38f4a618e316e15b07244` |

T7 在隔離 Docker daemon 對指定 digest 執行 `docker pull "$ref"`、`docker image inspect`。僅取 OCI revision、version、environment。兩個 #241 映像對應 acfa676、0.15.1 和各自環境。用 `docker create --network none --entrypoint /bin/true "$ref"` 建立未啟動的暫存容器，以 `docker cp "$id:/dist" <空白目錄>` 抽取檔案，僅移除該暫存容器。依 HTML 的 script 及 JS 真正引用的 WASM 路徑執行 `curl -fsS "$url" | sha256sum`，與抽取檔案比對。下表為完整內容相符的雜湊前 12 碼。

| 檔案 | Production | Staging |
|---|---|---|
| `version.json` | `a8c27bbc1e8d` | `a698b237a81a` |
| `tailwind.css` | `02aa7e9f5676` | `02aa7e9f5676` |
| JS | `ifecaro-dxh1da4e9c883861e9c.js` · `3a3083b99867` | `ifecaro-dxh695d6a3bd6d0e3c.js` · `62dcbacb5277` |
| WASM | `ifecaro_bg-dxhf6c463758fe22f.wasm` · `36107944c719` | `ifecaro_bg-dxhb848c9866b5f5ae.wasm` · `60b625a7b92d` |

JS 與 WASM 分別位於 `/assets/`、`/staging/assets/` 下。MIME 為 `application/javascript`、`application/wasm`，CSS 為 `text/css`。直接猜測無指紋的 `ifecaro_bg.wasm` 會取得 SPA HTML 200。必須核對 MIME 與內容。對外資源符合這批前端產物，實際容器 ID 和 digest 仍需在 VPS 讀取。

### 現行入口與回復邊界

- **Termux**　`README.md:319–367`、`scripts/deploy-termux.sh:22–87,107–206,245–317` 使用分環境 SSH profile、主機金鑰檢查及可選私鑰路徑，預設 `ifecaro-staging`、`ifecaro-production`。可核對預期 SHA、映像標籤與 digest，偵測 Compose 專案、環境檔和覆寫，使用部署鎖。另會拉取後端及 Nginx。`scripts/deploy-termux.sh:319–363,405–451` 處理路徑及檢查公開版本、健康、載入器和有條件的 WASM，最多重試五次。失敗會返回錯誤，未見自動還原整套服務。
- **Rust 部署工具**　`src/bin/deploy.rs:386–425,652–669,916–930,1029–1036` 有快速 Staging 與打包流程。`tools/deploy-remote/src/main.rs:21,76–82,188–207,309–345,661–670` 要求預期 SHA，指定 SSH identity，預設 `/root/.ssh/id_rsa`。開發 `docker-compose.yml:6` 的掛載目的為 `/home/deck/.ssh`。未登入主機，不能認定某把金鑰缺失。先核對實際執行使用者與 profile，勿複製私鑰。
- **選錯來源的風險**　`docker-compose.production.yml:3`、`docker-compose.staging.yml:3` 與 `tools/deploy-remote/src/main.rs:489–503` 預設 owner 為 `muchobien`，與 CI 和 `scripts/deploy-termux.sh:70` 的 `ifecaro` 不同。核對實際覆寫值與 revision。`docker-compose.deploy.yml:3–50` 混用舊標籤、Staging 名稱與正式設定。`tools/tag-production/src/main.rs:13–19` 的重打標籤不會重建環境，不可當成正式矩陣產物。
- **只驗靜態回復**　以 `docker run --rm --network none` 啟動一次性 Nginx 1.27.5。唯讀掛入上述兩份 Staging `/dist`，僅在暫存配置把 root 指向 `current`。於容器內以 `ln -s`、`mv -Tf` 依序切換 #240 → #241 → #240。每輪用 `wget -Y off -qO` 讀 localhost，再以 `cmp` 核對版本、首頁、CSS、被引用的 WASM 和 `/zh-TW/dashboard` fallback。**15/15 通過**。這個實驗不涵蓋現行 Compose 的清空再複製、外層代理、憑證、資料或 migration。
- **尚缺驗收**　保留各服務既有 digest、有效設定與經還原驗證的備份。在隔離副本上演練部署失敗、流量切回、狀態讀取及相容性。若 schema 或資料不向下相容，需用配套還原方案或向前修正，不承諾只換前端即可回滾。

### 歷史 PR 比對

以 GitHub PR 狀態、`git log --first-parent --oneline`、`git show --stat <SHA>` 與祖先關係交叉比對。歷史主題的現況以本次測試為準。

| PR 及 commit | 與目前判定的關係 |
|---|---|
| [#74](https://github.com/ifecaro/Ifecaro-Engine/pull/74) `78d75c8`、[#79](https://github.com/ifecaro/Ifecaro-Engine/pull/79) `70728df` | 前者加入 GitHub 預發行，後者移除。現行流程使用 GHCR，不追補歷史 Release。 |
| #165 `0fb432e`、#200 `8e5a949`、#202 `4d78864`、#206 `e925515` | #165 更動 Compose 命名，不能以分支名當成安全修正證據。後三項分別涉及 API 選擇、Staging 代理及標籤。 |
| #207 `64c9f8b`、#214 `67e21c5`、#216 `d3ba7fc`、#217 `29f3bb5`、#219 `f2b33b6`、#220 `9017043`、#221 `57b7baa`、#222 `16ee217` | 遠端部署拆分、API 檢查與預設、版本 metadata、dist 處理、快速 Staging 和 SSH profile。保留各工具差異。 |
| #229 `75c83ec`、#231 `101bb9e`、#233 `feb3248`、#234 `b9cce91`、#235 `5d2d584`、[#236](#staging)、`331aae9` | 深層資源、Staging 入口、主機及掛載修正，後續又調整環境載入。 |
| [#237](https://github.com/ifecaro/Ifecaro-Engine/pull/237) `15940b4` | 查核時仍開啟。可選 SSH identity 尚不能算已合併至 Rust 主流程。 |
| [#238](https://github.com/ifecaro/Ifecaro-Engine/pull/238) `82ee5f9`，含 `fba5d68` | Termux 與 runtime meta。[當時 push](https://github.com/ifecaro/Ifecaro-Engine/actions/runs/49052558932) Staging 在 dx／wasm-bindgen 失敗，正式工作取消。 |
| [#239](https://github.com/ifecaro/Ifecaro-Engine/pull/239) `c6fde74` | PR 合併目標為 `codex/review-before-debugmode-82ee5f9`。main 歷史可確認 `006e0f5` 與 `3270ef5`，分別保留初始 query 和固定工具版本。 |
| [#240](https://github.com/ifecaro/Ifecaro-Engine/pull/240) `58954ba`、[#241](https://github.com/ifecaro/Ifecaro-Engine/pull/241) `acfa676` | 五步導覽及 Dioxus 0.7.10。[#240 push](https://github.com/ifecaro/Ifecaro-Engine/actions/runs/49146249082) 與本次 main 均成功。 |

<a id="security"></a>

## IFC-103　受阻 · 主機暴露面與資料保護

### 可由 main 驗證的設定（T7）

在無正式環境檔的隔離目錄執行下列指令。`fixture` 僅供解析，不啟動服務。省略 env、命令列及未篩選輸出。

```bash
for f in docker-compose.production.yml docker-compose.staging.yml docker-compose.deploy.yml pocketbase/docker-compose.yml; do
  PB_ENCRYPTION_KEY=fixture docker compose --env-file /dev/null -f "$f" config --format json |
    jq '.services | map_values([.ports[]? | [.host_ip,.published,.target]])'
done
for f in nginx/conf.d/default.conf nginx/conf.d/staging/default.conf; do
  test -f "$f" && docker run --rm --network none \
    --add-host pocketbase:127.0.0.1 --add-host host.docker.internal:127.0.0.1 \
    --entrypoint nginx -v "$PWD/$f:/etc/nginx/conf.d/default.conf:ro" \
    -v "$PWD/nginx/mime.types:/etc/nginx/mime.types:ro" nginx:1.27-alpine -t
done
```

四份 Compose 解析成功，PocketBase 獨立範例有過時 `version` 警告。開發用 `docker-compose.yml:13–14` 需要未追蹤的 `.env`，原目錄無此檔。在暫存副本配空白 `.env` 後 `docker compose --env-file /dev/null -f docker-compose.yml config --quiet` 通過。沒有執行 `up`。

| 核對項目 | 結果、風險與最小處置 |
|---|---|
| 發佈連接埠 | `docker-compose.production.yml:15–51` 與 `docker-compose.staging.yml:15–55` 解析的 host IP 都是 null。正式預設 `80/443/8090`，測試 `18080/18443/18090`。未指定綁定位址時通常發佈到所有介面，與 `nginx/vps/README.md:40–44` 所述 loopback 有落差。Docker、主機與供應商防火牆均會影響實際可達性。 |
| 網路及資料 | 兩份 Compose 的第 2–13、25–36、38–65 行 使用各專案 web bridge、一次性 frontend 複製至分環境靜態卷，Nginx 等待複製完成及 PocketBase 健康。但 `./data`、`./public`、`./hooks` 均相對於各自專案目錄。若實際解析到同一處就有共用風險。專案名及回應相同或不同都不足以判定。 |
| 正式代理 | `nginx/conf.d/default.conf:1–43` 僅 listen 80，SPA fallback、版本 no-store、`/db/` 利用 `proxy_pass http://pocketbase:8090/` 去前綴。轉送 Host、X-Real-IP、X-Forwarded-For、X-Forwarded-Proto、Upgrade、Connection。未見獨立管理路由限制或正式前綴的自訂 redirect 規則。需核對實際外層 TLS、可信代理、管理入口政策與重導向。 |
| Staging 代理 | `nginx/conf.d/default.conf:45–76` 經 `host.docker.internal:18080` 去除 `/staging/`，另將 `/staging/db/` rewrite 至 `:18090` 並設定 X-Forwarded-Prefix 與 proxy_redirect。`nginx/conf.d/staging/default.conf:12–34` 在根路徑提供 SPA，站內 `/db/` 走自身 PocketBase。兩層各有職責。 |
| 替代設定 | `nginx/vps/production/conf.d/default.conf:6–24,47–101`、`nginx/vps/staging/conf.d/default.conf:6–38,40–82` 另有 TLS 範本。根目錄 `nginx.conf:10–53` 也是另一入口。預設 Compose 並未直接掛入這三套完整設定。發佈 443 不足以證明對應服務有監聽。`nginx/mime.types:3–8` 包含 CSS、JS、WASM。 |
| 後端資料 | 兩份 Compose 第 15–34 行 使用 `ghcr.io/muchobien/pocketbase:latest`、`--encryptionEnv` 與健康檢查。設定加密無法涵蓋整個資料卷、備份或 Collection 存取控制。`.gitignore:3–11` 排除部分執行資料。`git ls-files` 未找到可核對的現行 schema、pb_migrations、Collection rules 或還原演練紀錄。 |

**語法測試**　隔離映像 `nginx:1.27-alpine` 實測 `nginx -v` 為 1.27.5，digest `sha256:65645c7bb6a0661892a8b03b89d0743208a18dd2f3f17a54ef4b76fb8e2f2a10`。兩份預設設定 `nginx -t` 通過。TLS 範本最初因缺測試憑證而停止。使用公開 openssl crate 0.10.80 的 `test/` 測試夾唯讀掛至 `/etc/nginx/certs`，將各套 `nginx.conf`、`conf.d`、`mime.types` 唯讀掛到 `/etc/nginx` 對應位置，再跑同一命令。兩套 VPS 設定與獨立根設定均通過。替代的主機解析和測試憑證只驗證語法。

**版本與公告**　[NGINX 官方公告](https://github.com/nginx/nginx.org/blob/main/xml/en/security_advisories.xml#L28-L40) 列出的 CVE-2026-137663、CVE-2026-141128 版本範圍涵蓋本次測試的 1.27.5，公告列出 1.30.9+ 或 1.31.11+ 修正分支。須再依實際映像、發行版回補與啟用功能判定。`pocketbase/Dockerfile:6–20` 接受版本參數，`pocketbase/README.md:102` 的 0.22.10 是範例。對照 [PocketBase 變更紀錄](https://github.com/pocketbase/pocketbase/blob/master/CHANGELOG.md#L1-L37) 中 0.40.5／0.40.6 的 Go 安全更新，需先取得實際執行版本。這些資訊無法證明 VPS 正在使用有問題的版本。

**剩餘工作**　若實機確認正式 PocketBase 只有同網路代理需要，優先取消不必要的 host 發佈。Staging 的 18080／18090 目前有 gateway 相依，直接限綁 loopback 可能使代理失效。先驗證私有網路或限制 gateway 來源的方案，確認代理與健康正常，再收斂規則。核定管理介面存取範圍、分環境資料目錄及最小權限。將驗證過的映像固定至 digest，在副本比對 migration、還原、升級後讀取與回復相容性。

<a id="php"></a>

## IFC-104　受阻 · Contabo PHP 通知

T7 補查 `git ls-files | grep -Ei '(\.php$|composer\.json$|composer\.lock$)'` 無命中。`Dockerfile:1–41`、`Dockerfile.frontend:1–70`、`pocketbase/Dockerfile:1–20` 和兩站 Compose 未見直接安裝 PHP。基底映像、其他站台、停用的服務及 Arch 主機仍需個別檢查。缺原通知的受影響元件、版本範圍、事件日期與目標主機，不能結案。補齊清冊後，若無相關元件即可記錄排除依據。若有命中，依發行版修補紀錄評估升級或停用，先核對相依服務。

<a id="vps"></a>

## VPS 唯讀核對清單　IFC-101～104

**以下未在 VPS 執行。** 由有權限的維運人員在對應主機查閱。範例採 Compose 預設名稱，先按第一組輸出替換，並核對實際 host port。僅記錄比對結果，勿貼回整份 inspect、env、主機路徑、原始日誌、憑證或防火牆規則。

### 1　找出部署專案、容器、映像與掛載

```bash
docker compose ls --all
docker ps -a --format '{{.Names}} {{.Status}} {{.Label "com.docker.compose.project"}} {{.Label "com.docker.compose.service"}}'
for c in frontend frontend-staging nginx nginx-staging pocketbase pocketbase-staging; do
  docker inspect -f '{{.Name}} {{.State.Status}} {{.State.ExitCode}} {{if .State.Health}}{{.State.Health.Status}}{{end}} {{.Config.Image}} {{.Image}}' "$c" || continue
  docker inspect -f '{{json .NetworkSettings.Ports}} {{range $n, $_ := .NetworkSettings.Networks}}{{$n}} {{end}}' "$c"
  docker inspect -f '{{range .Mounts}}{{println .Destination .Source .RW}}{{end}}' "$c" |
    grep -E '^(/etc/nginx/conf.d|/pb_(data|hooks|public)|/shared|/usr/share/nginx/html)(/| )'
  iid=$(docker inspect -f '{{.Image}}' "$c")
  docker image inspect -f '{{json .RepoDigests}} {{index .Config.Labels "org.opencontainers.image.revision"}} {{index .Config.Labels "org.opencontainers.image.version"}} {{index .Config.Labels "org.opencontainers.image.environment"}}' "$iid"
done
```

預期兩站專案與可寫資料來源分開，每站 frontend 的 `/shared` 對應同站 Nginx 的唯讀靜態卷。frontend 正常可為 exited 0。Nginx 應 running，兩個 PocketBase 應 healthy。按容器的 image ID 查 digest，與該次發佈單核對。若標籤或 RepoDigests 缺失應保留未知狀態。主機執行的 Nginx 另查 `systemctl is-active nginx`、`nginx -v`、`nginx -t`。

### 2　檢查有效入口、版本、上游與監聽

```bash
for c in nginx nginx-staging; do
  docker exec "$c" test -f /etc/nginx/conf.d/default.conf
  docker exec "$c" nginx -v
  docker exec "$c" nginx -t
  docker exec "$c" cat /usr/share/nginx/html/version.json | jq '{git_sha,app_version,build_time,runtime_deployment_config}'
  docker exec "$c" grep -Ec 'name="ifecaro-base-path"' /usr/share/nginx/html/index.html
  docker exec "$c" wget -Y off -qO- http://pocketbase:8090/api/health | jq '{code}'
done
docker exec nginx wget -Y off -qO- http://host.docker.internal:18080/version.json | jq '{git_sha,app_version}'
docker exec nginx wget -Y off -qO- http://host.docker.internal:18090/api/health | jq '{code}'
for c in pocketbase pocketbase-staging; do
  docker exec "$c" pocketbase --version
done
ss -lnt | grep -E ':(80|443|8090|18080|18090|18443)[[:space:]]'
curl -fsS http://127.0.0.1:18080/version.json | jq '{git_sha,app_version}'
curl -fsS http://127.0.0.1:18090/api/health | jq '{code}'
```

預期掛載為一般檔案，語法成功，健康回應 code 200，內外版本與各自預期 SHA 相符。Staging 入口應能確定 `/staging` 基址。meta 計數為 0 時檢查交付流程，並執行 [T8](#staging)。若使用主機代理或已取消 host port，改核對該架構的私有上游。工具不存在、路徑不同及網路不可達要分開記錄。不要為測試在容器內安裝套件。

- 僅在主機本地比對 `docker port <容器>`、`ss -lnt`、`nft list ruleset` 或 `iptables -S`、`ip6tables -S`，以及 Contabo 的 IPv4／IPv6 入站規則。包含 Docker 轉送與 NAT。單看 ss 或主機 INPUT 不足以排除直接可達性。標出非預期的公開綁定及缺少允許清單的服務。
- 由授權管理者逐站唯讀檢查 Collection 的 list、view、create、update、delete 規則與管理入口限制。核對最後成功備份、存放隔離、保留期、版本與最近一次在副本還原的紀錄。不讀取玩家列資料。在隔離環境才做兩個測試帳號的交叉驗證。
- SSH 僅在部署端以 `ssh -G ifecaro-staging` 和 `ssh -G ifecaro-production` 檢視解析後設定，在本機核對目標、identity 存在性與主機金鑰策略。不要轉貼輸出或連線部署。

### 3　區分主機、服務和映像中的 PHP

```bash
pacman -Q | grep -Ei '^php([0-9]+)?(-|[[:space:]])'
systemctl list-unit-files --type=service --no-legend | grep -Ei 'php|fpm'
systemctl list-units --all --type=service --no-legend | grep -Ei 'php|fpm'
docker image ls --digests --format '{{.Repository}}:{{.Tag}} {{.Digest}}'
for c in nginx nginx-staging pocketbase pocketbase-staging; do
  docker exec "$c" sh -c '
    if command -v php >/dev/null; then php -n -v | head -1; fi
    if command -v apk >/dev/null; then apk info -v
    elif command -v dpkg-query >/dev/null; then dpkg-query -W
    elif command -v pacman >/dev/null; then pacman -Q
    else echo NO_PACKAGE_INVENTORY; fi' |
    grep -Ei '^(php|NO_PACKAGE_INVENTORY)'
done
```

若主機非 Arch，使用該系統的套件清冊。依第 1 步補查其他服務。已停止的 frontend、沒有 shell／套件管理器的最小映像，改查同一 digest 的 SBOM 或既有建置清冊，勿為此啟動容器。沒有 grep 命中只代表該次查詢未找到。需有通知範圍、實際版本與部署範圍的交集才能判定影響。

<a id="version"></a>

## IFC-105　已驗收 · 現行條件式版本標籤

- `build.rs:6–28`、`src/constants/config.rs:121–164` 以編譯值決定版本，優先序為 `GHCR_TAG` → `IFECARO_APP_VERSION` → `CARGO_PKG_VERSION`。環境為 `VITE_APP_ENV` → `IFECARO_APP_ENV` → `development`。另外由 `Dockerfile.frontend:62–70` 寫入 revision、版本與時間。兩個來源須分別驗證。
- `src/main.rs:116–169,269–308,335–345`、`src/pages/home.rs:37–76` 使用初始 query，保留語系轉址時的參數與 hash。左下角標籤僅在 production／staging 啟動且 query 含 `debugmode=true` 時顯示。故事除錯面板另受 `debug_assertions` 和資料載入狀態控制，見 `src/pages/story.rs:2031–2042`。
- T5、T6、T8 在全新瀏覽器上下文對照 `/zh-TW`、`?debugmode=false`、`?debugmode=true`，另驗 `/?debugmode=true#top` 的語系導向。開發與未指定環境的 PR release 都隱藏。兩站無參數或 false 隱藏，true 分別顯示 `v0.15.1 · ENV=production`、`v0.15.1 · ENV=staging`。版本及 SHA 比對見 [T7](#delivery)。
- **驗收邊界**　可識別當前前端的環境與版本，commit 由 `version.json` 查閱。標籤不驗證後端身份。若產品要常駐顯示或附短 SHA，另作決策。

<a id="loader"></a>

## IFC-201　待實作 · 現行 JSON Loader 與 IndexedDB

**來源與格式**　`src/pages/story.rs:38–147,388–412,575–715,742–898` 取得 PocketBase chapters 和 paragraphs 清單，讀取 JSON，處理 BOM。段落按記錄 ID 與 chapter_id 關聯，`texts[]` 按語系保存正文及選項文字。`choices[].to` 可為字串或陣列，另有 `same_page`、`time_limit`、`timeout_to` 和可選 impacts。完成設定後找 `storystartpoint`，未設定或找不到時回到當頁首筆。快照首筆恰為設定流程，需留意排序變動。`src/pages/dashboard.rs:995–1055` 新建 payload 沒有指定段落 ID。無證據支持以正文 hash 當作正式 ID。

`git grep -nEi 'StoryBinary|\.ifecaro\b|\bK_(app|user|chapter)\b' -- src tools Cargo.toml package.json` 未找到歷史二進位 Loader 或三級金鑰。現況應先定義 JSON 版本和相容性。錯誤 Key、章節金鑰輪替、加密檔毀損及分使用者解密測試沒有適用入口。不得把可在瀏覽器使用的內嵌秘密當成保密邊界，已授權取得的內容可能被擷取。伺服端仍需實施授權。

### T9　載入與升級重現

`src/pages/story.rs:2044–2055,2083–2088` 及 `src/components/story_content.rs:856–879,962–990` 為錯誤與選項顯示依據。使用 T8 的攔截方式，固定章節回應，每次重建瀏覽器上下文，只替換段落 GET。觀察 `.story-load-error`、`article ol li` 和未捕捉例外。

| 隔離輸入 | 實測 |
|---|---|
| 原始完整 JSON，或前置 UTF-8 BOM | 皆有 2 個起始選項，無錯誤區塊。 |
| 截斷為 `{"items": [`，或 HTTP 503 | 各顯示 1 個載入錯誤區塊，0 個選項，未捕捉例外為 0。 |
| 同一份 28 筆回應改成每頁 1 筆，`totalPages=28`，按 page 切片 | 首次載入兩個請求皆只取第 1 頁。原本兩個可選項目都變成停用。此為分頁模擬。公開清單尚未超出一頁。 |

`src/services/indexeddb.rs:3–83`、`src/services/indexeddb_js.js:1–31,48–68,117–136,443–459,481–497` 對 `ifecaro` 資料庫使用版本 6。一般入口建立 `settings`、`choices`、`disabled_choices`、`random_choices`、`choice_impacts`、`character_states`。隨機讀寫有獨立升級邏輯，只建立前四個。歷史 [#2](https://github.com/ifecaro/Ifecaro-Engine/pull/2) `df3c91d`、[#193](https://github.com/ifecaro/Ifecaro-Engine/pull/193) `cb9ca52` 涉及狀態與診斷。

**重現方法**　在無敏感資料的隔離 checkout 執行 `python -m http.server 8765 --bind 127.0.0.1 --directory src/services`，使用全新的暫存瀏覽器開啟 `http://127.0.0.1:8765/`。每組用獨立上下文，僅操作測試 IndexedDB。以下等效於 Playwright 的模組呼叫，勿在實際玩家頁面執行。

```js
const m = await import('/indexeddb_js.js')
const fromV5 = true
const randomFirst = true
const opened = request => new Promise((resolve, reject) => {
  request.onsuccess = () => resolve(request.result)
  request.onerror = () => reject(request.error)
})
if (fromV5) {
  const req = indexedDB.open('ifecaro', 5)
  req.onupgradeneeded = () => req.result.createObjectStore('choices').put(['old'], 'ch1')
  const db = await opened(req)
  db.close()
}
if (randomFirst) await new Promise(done => m.getRandomChoiceFromIndexedDB('node', 0, done))
console.log(await m.getChoiceFromIndexedDB('ch1'))
const db = await opened(indexedDB.open('ifecaro'))
console.log(db.version, Array.from(db.objectStoreNames))
db.close()
await m.setLatestCharacterStateToIndexedDB('fixture')
```

| 初始狀態 | 一般讀取優先 | 隨機讀取優先 |
|---|---|---|
| 新建 | v6，6 個 store，角色狀態可寫 | v6，4 個 store，寫入出現 `NotFoundError` |
| 合成 v5，含既有 ch1 | v6，6 個 store，保留舊路徑 | v6，4 個 store，保留舊路徑，但角色與影響資料皆缺 store |

同版本再開庫不會觸發補建。一般流程可先初始化完整結構，因此不推論每名讀者都會遇到。**最小修正**為共用一個升級入口，讓受影響的既有 v6 也有下一版本可升級。驗收新建、v5、殘缺與完整 v6、隨機優先和升級失敗，保留進度。分頁另以跨頁目標驗證載入完整性，不要靠刪除讀者存檔修復。

<a id="state"></a>

## IFC-202　待實作 · 進度可恢復，同源環境共用資料

**目前保存內容**　`src/pages/story.rs:1332–1430,1442–1510,1588–1675,1933–1948` 依章節載入 ID 路徑。倒數由段落選項初始化，逾時可切分多個候選。`src/services/indexeddb_js.js:187–245,249–321,368–399,522–580` 依章節、段落和選項記錄狀態，另有單一最新角色快照。沒有找到逐回合儲存整篇生成正文的流程。`src/pages/auth.rs:24–35,176–192,269–278` 展示表單本機檢查與導頁，無法據此驗收伺服器登入或存檔權限。

### T9　讀者操作與隔離

1. 以正式前端靜態檔、匿名快照、全新 Chromium context 完全本機回放。走完五步導覽，在 `.story-content-container` 聚焦，依次按 `1 2 1 1 2 1 2`。選擇「帶男孩一起走」後，第一章記錄為 `[storystartpoint, q7h72c0a2p997q4]`。重整回到醫院，五個選項中只有三樓可操作。按鍵及停用邏輯見 `src/components/story_content.rs:287–330,676,1024–1049`。
2. 同 context 另開 `https://ifecaro.com/staging/zh-TW`，回放 Staging 前端與相同快照。**直接回到醫院，且不再顯示首次導覽**。另一個全新 context 不繼承。相同 scheme、host 和 port 共享 IndexedDB，路徑前綴無法提供儲存隔離。
3. 在測試模組分別用 `setChoicesToIndexedDB` 寫入 ch1 和 ch2，再用 `setDisabledChoiceToIndexedDB('node',1)`。章節路徑能分開，但同源另一頁可讀到兩份路徑與停用索引。呼叫 `clearChoicesAndRandomChoices()`、`clearAllDisabledChoices()` 後，路徑和停用項消失，先寫的角色與 impact 測試值仍存在。`src/components/settings.rs:71–86,292–309` 在多個非同步清理完成前即可顯示成功。須定義「清除進度」應保留哪些項目。
4. `src/models/impacts.rs:55–74,199–204,237–241,411–417` 定義狀態效果，故事頁的快照更新過濾出角色數值及關係，部分寫入忽略錯誤，路徑與角色更新也分開。公開第一章沒有 impacts 可做完整旗標驗收。無法確認中斷、重複選擇、跨分頁競爭或倒數恢復的一致性。

**最小修正與決策**　先讓 Staging 使用獨立儲存空間，保留原正式進度。既有資料來源若混雜，避免自動覆寫或合併。分別驗證兩站首次導覽、設定、進度、停用、隨機、快照及清除操作互不影響。分區可防止誤混用，同源腳本仍屬相同信任域。若要安全邊界需考慮分 origin。帳號與跨裝置功能需核定存檔歸屬、重試、衝突、斷線與倒數規格，再以隔離後端、兩帳號與已知 rules 驗證。現無上述條件，不將本機重整視為重新登入成功。

<a id="web"></a>

## IFC-203　待驗收 · Web 建置、啟動與瀏覽器

- **T5、T6**　以本機快取工具分別執行 `VITE_APP_ENV=production dx build --release --platform web`、`VITE_APP_ENV=staging dx build --release --platform web --base-path staging`，兩者成功。未套用 GitHub 私有環境設定。每次保存該次輸出，依實際 HTML 載入，避免選到前一次殘留的指紋檔。T1 CSS 為 `aac6c3dee9ba`，追蹤檔為 `b8874e5f8992`，GHCR 及公開檔為 `02aa7e9f5676`。生成工具與掃描環境不同，未將位元差異認定為顯示故障。
- **瀏覽器套件**　依 `src/bin/test_runner.rs:348–354` 執行 `wasm-pack test --headless --chrome --release`，wasm-pack 0.15.1、ChromeDriver 與 Chromium 版本相符。`tests/reader_mode_tests.rs` 10、`tests/toast_auto_dismiss_tests.rs` 1、`tests/wasm_indexeddb_tests.rs` 4，共 **15 個瀏覽器案例通過**，另有 2 個文件測試。runner 提示 release strip 使 `target_features` 缺失，以及版本查詢警告，最終 exit 0。未把同名文件測試重複加總。
- **實際初始化**　`src/enums/route.rs:15–42`、`src/main.rs:116–169,317–346,428–448,488–519`。為開發、PR、Production、Staging 的 web/public 依序啟動隔離 loopback 靜態伺服器，模擬 SPA fallback 與 Staging 前綴去除，攔截全部 API。每組在 1280×844 測試 `/zh-TW?debugmode=true`、false、`/zh-TW/dashboard` 重整及 `/en-US/login?node_runtime_demo=1&debugmode=true` 點擊切換。**16/16 通過**，未見未捕捉例外、Runtime scope panic 或空白頁。初版測試攔截器漏放行 debug 的 `/wasm/snippets/` 並有大型 WASM 傳輸逾時，換成本機提供原始輸出後通過。localhost 有獨立 API fallback，公開路由判定採 T8。
- **剩餘問題**　`index.html:8–16,39` 仍有 data-trunk 字樣，建置入口已是 dx。預載 `/public/fonts/NotoSansTC-Regular.woff2` 兩站實測回 HTML 200。`public/manifest.json:5–20` 起始路徑和圖示仍指根目錄。`tests/static_asset_paths_tests.rs:11–55` 的字串測試無法保證瀏覽器取得正確檔案。應驗證字型 MIME、manifest 啟動範圍與深層重整。
- **行動版示範**　390×844 的 Staging 重播中，Node demo 按鈕中心被下方導覽列攔截，`document.elementFromPoint` 回 DIV，Playwright 點擊逾時。聚焦後 Enter 可從 intro 進 camp_success 或 camp_failure。1280×844 點擊正常。見 `src/components/navbar.rs:230`。這是選用的 demo，未因此判定故事主路徑中斷。
- **平台限制**　[#238 至 #241](#delivery) 可追到過往 wasm-bindgen 建置失敗及後續成功。未取得 Android／Termux 裝置。現可用 Linux CI 打包、Termux 作部署入口，沒有驗收在手機本地編譯。

<a id="graph"></a>

## IFC-301　已驗收 · 第一章公開節點索引

### 資料來源與限制（T10）

2026-12-13 22:01 UTC，匿名 GET `https://ifecaro.com/db/api/collections/{chapters,paragraphs}/records` 與 `https://ifecaro.com/staging/db/api/collections/{chapters,paragraphs}/records`。兩組原始回應的 SHA-256 前 12 碼均為 chapters `ba19663b1e85`、paragraphs `91d6a0197503`。每組 3 章、28 個段落，page 1、perPage 30、totalPages 1。另在 22:05:56–57 UTC 只對資料中明列但清單未見的三個目標逐一查詢正式公開記錄，均回 404。

**界線**　兩邊可見內容相同，無法區分獨立副本、共用後端或代理錯置。404 可能來自可見性規則、未發佈、無效引用或資料不存在。未讀取管理端、未下載玩家記錄，交付物不含正文快照。以下只記錄本次可見的節點與關聯。

| 章節 ID | 起點與設定 | 節點 | 選項 | 空的 `to` |
|---|---|---:|---:|---:|
| `settingschapter` | 本次首筆 `1klc9er09p22t05`，9 個皆可達。`settings_done=true` 導入第一章。 | 9 | 18 | 4 |
| `95sgckeh993s51a` | `storystartpoint` | 19 | 37 | 22 |
| `wnkwc11xnd022oc` | 有第二章記錄，目前清單沒有對應段落。 | 0 | 0 | 0 |

設定章的 `ao15x09mf4abn5w` 選項 1–3 和 `i087835hr68v5x1` 選項 0 目標為空。前者在手動導覽中只有第一個角色選項可操作。是否刻意保留待核定。

### 第一章完整連結表

表內序號僅便於查閱。資料沒有獨立 choice ID，以 **段落 ID + 從 0 開始的選項索引** 定位。調整排序前要比對既有存檔。`0→02` 代表第一個選項連到表中第 02 列。∅ 為空目標，無選項不自動視為結局。逾時欄列出原始候選，即使未設定正倒數仍保留。計時單位為秒。「同頁」代表 `same_page=true`，其餘均為 false。依 `src/pages/story.rs:68–147,1461–1484,1623–1675` 解讀。

| 序號 | 段落 ID | 選項索引 → 目標序號 | 倒數、逾時與同頁條件 | 到達方式 |
|---|---|---|---|---|
| 01 | `storystartpoint` | 0→17，1→02 | — | 起點 |
| 02 | `q7h72c0a2p997q4` | 0→03，1→∅，2→∅，3→∅，4→∅ | — | 一般 |
| 03 | `3w13s03oc6r7xk4` | 0→04，1→∅ | — | 一般 |
| 04 | `e9f2y9smi67259f` | 0→05，1→12，2→∅，3→∅，4→∅ | 0 限 3 秒、同頁，1–3 各限 10 秒 | 一般 |
| 05 | `oav44jgq8s3yi6b` | 0→06 | 0 限 5 秒、逾時→07、同頁 | 一般 |
| 06 | `4v73gi19m0rw15s` | 0→∅ | 0 無正倒數、逾時→`42k8v84be857pu7`（404）、同頁 | 一般 |
| 07 | `uaq879ltri57log` | 0→08 | 0 限 5 秒、逾時→09、同頁 | 含逾時 |
| 08 | `8xt5930ir2i6e8i` | 無選項 | — | 含逾時 |
| 09 | `04k6d5hi5bg1b00` | 0→10、11 | 0 無正倒數、逾時→10、11、同頁 | 含逾時 |
| 10 | `oy07ozpc2x1864f` | 無選項 | — | 含逾時 |
| 11 | `w7sua8a54g0l811` | 無選項 | — | 含逾時 |
| 12 | `u0z7cowfkrb0527` | 0→13，1→14，2→15，3→16 | — | 一般 |
| 13 | `2d8utnws52tk2iz` | 0→∅，1→∅，2→∅ | — | 一般 |
| 14 | `9p8a23842w1vh28` | 0→∅，1→∅，2→∅，3→∅ | — | 一般 |
| 15 | `ienjiq473i815x9` | 0→∅，1→∅，2→∅ | — | 一般 |
| 16 | `2f0gge38fv924gb` | 無選項 | — | 一般 |
| 17 | `f90g2l7u5bok0at` | 0→`0df9fs208n4f9kt`（404），1→`0jyw4i03j44vsi1`（404），2→∅，3→∅，4→∅ | — | 一般 |
| 18 | `m3l6s2cl1ic795e` | 無選項 | — | 不可達 |
| 19 | `bu725595ipln9nd` | 無選項 | — | 不可達 |

<a id="validation"></a>

## IFC-306　待驗收 · 可達性、語系與狀態

- **圖形結果**　28 個段落和 3 個章節 ID 各自唯一，所有 chapter_id 均可解析。第一章 16 個非空一般目標引用中 14 個可見。5 個逾時引用中 4 個可見。含多目標，引用數與選項數不同。從起點只跟 `to` 可達 12/19，再納入正倒數的 `timeout_to` 可達 17/19。其餘兩個沒有從起點進入的路徑。所有已知邊未檢出循環。後續如有循環要依設計判定。
- **遊玩限制**　加計逾時的數字只是上限。是否開啟計時、語系、停用狀態、已讀紀錄和隨機選取都會影響實際路徑。六個節點沒有選項，其中兩個不可達。另有五個節點雖有選項，卻沒有本快照可解析的後繼。尚缺作者核定的結局、鎖定與草稿欄位。
- **翻譯**　第一章繁中 19 節點。en-US、en-GB、es-ES、es-CL 各 9，zh-CN 6。只加上目的節點正文語系限制後，含逾時上限分別為 17、各 8、6。已有正文未發現空字串。第 05 列 zh-CN 有 1 個動作卻沒有對應的選項文字。第 04→12、05→06、07→08 有前後語系覆蓋落差。`src/components/story_content.rs:856–879,962–990` 會因目的地缺譯停用選項。UI 有 98 份 `i18n/*.ftl`，不能推論正文支援 98 種語系。
- **作者核對**　起點提及醫療魔法受限與總部命令，第 03 列另有五分鐘時限。需要原始人物設定、任務計時起點及時間線才能核定後續救治、命令、語氣和結果。公開選項未列 impacts，無法以資料確定所有人物狀態變更。此次不自行判定前後矛盾或改寫故事。
- **下一步**　待核定發布範圍後，按發布語系掃描孤立節點、空目標、孤立譯文、選項索引、逾時與結局。校驗器應可接受已授權匯出，逐頁讀取，對核准鎖定及合法循環允許例外。再用隔離存檔逐支驗證角色、旗標、倒數及重整。此輪僅提供唯讀檢查方式，未增加 CI 或產品工具。

### 重跑公開清單分析

以下 Python 3 片段以 curl 對公開故事清單發送 GET，輸出計數、ID 與索引。可在隔離目錄將 `base` 改成 `/staging` 分別比對。資料會隨發布改變。遇到多頁或不完整回應會停止，避免依不完整資料判定缺口。初次用 urllib 收到 HTTP 403，改用與端點查核相同的 curl 後，兩個環境皆重現上表結果。

```python
import hashlib, json, subprocess
from collections import Counter

base = ""
def records(name):
    url = f"https://ifecaro.com{base}/db/api/collections/{name}/records"
    raw = subprocess.check_output(["curl", "-fsS", "--max-time", "20",
                                   "-H", "Cache-Control: no-cache", url])
    data = json.loads(raw)
    assert data["totalPages"] == 1 and len(data["items"]) == data["totalItems"]
    print(name, len(data["items"]), hashlib.sha256(raw).hexdigest()[:12])
    result = {row["id"]: row for row in data["items"]}
    assert len(result) == len(data["items"])
    return result

chapters, all_nodes = records("chapters"), records("paragraphs")
assert all(p["chapter_id"] in chapters for p in all_nodes.values())
nodes = {k: p for k, p in all_nodes.items() if p["chapter_id"] == "95sgckeh993s51a"}
assert "storystartpoint" in nodes
def direct(c):
    value = c.get("to") or []
    return [s for s in (value if isinstance(value, list) else [value]) if s]
def timed(c):
    return [s.strip() for s in (c.get("timeout_to") or "").split(",") if s.strip()]
def walk(mode, lang=None):
    seen, active, cycles = set(), set(), set()
    def visit(key):
        if key in active:
            cycles.add(key)
        if key in seen or key not in nodes:
            return
        p = nodes[key]
        if lang and not any(t["lang"] == lang and t["paragraphs"].strip() for t in p["texts"]):
            return
        seen.add(key)
        active.add(key)
        for c in p["choices"]:
            extra = mode == "all" or (mode == "clock" and (c.get("time_limit") or 0) > 0)
            for dest in direct(c) + (timed(c) if extra else []):
                visit(dest)
        active.remove(key)
    visit("storystartpoint")
    return seen, cycles

choices = [(k, i, c) for k, p in nodes.items() for i, c in enumerate(p["choices"])]
print(len(nodes), len(choices), sum(not direct(c) for _, _, c in choices))
for f in (direct, timed):
    edges = [(k, i, dest) for k, i, c in choices for dest in f(c)]
    print(f.__name__, len(edges), [e for e in edges if e[2] not in all_nodes])
for mode in ("direct", "clock", "all"):
    found, cycles = walk(mode)
    print(mode, len(found), sorted(set(nodes) - found), sorted(cycles))
coverage = Counter(t["lang"] for p in nodes.values() for t in p["texts"] if t["paragraphs"].strip())
print(coverage, {lang: len(walk("clock", lang)[0]) for lang in coverage})
print([(k, t["lang"]) for k, p in nodes.items() for t in p["texts"]
       if len(t["choices"]) != len(p["choices"])])
```

針對表中 3 個 404 目標，可逐一使用 `curl -sS -o /dev/null -w '%{http_code}\n' "https://ifecaro.com/db/api/collections/paragraphs/records/$id"` 重新確認，不擴大查詢範圍。

<a id="branches"></a>

## IFC-302～305　分支比對與作者待確認清單

以 [T10 連結表](#graph) 的列號和選項索引定位，沿用 `src/pages/story.rs:75–147,1442–1510` 及 `src/components/story_content.rs:962–990` 的解讀方式。T9 僅用本機測試存檔。

| 任務 | 查核結果與限制 | 作者端所需決定或證據 |
|---|---|---|
| **IFC-302　待決策** | 第 02 列只有索引 0 的三樓連至 03。八樓、九樓、地下室與分隊的 1–4 均空。T9 五個選項僅首項可用。 | 核定哪些路線應開放、隱藏或鎖定。九樓用途與分隊後的會合條件無從依選項名稱推定。 |
| **IFC-303　待決策** | 第 03 列索引 0 接 04。索引 1「我不能拿全隊生命開玩笑。」沒有公開目標。 | 比對總部命令、時間線及作者版連結，確認該項是否應開放及如何保留狀態。 |
| **IFC-304　待決策** | 第 04 列非攻擊索引 1 的「我們只是想幫忙」已有 12 及 13–16 四個後繼。13–15 合計 10 個選項沒有目標，16 無選項。04 的 2–4 也空。 | 先核定既有內容與缺稿分界。不可把四項都列為全無後文。 |
| **IFC-305　受阻** | 第 01 列索引 0 接 17。在另一個乾淨 context 設為完成設定、關閉閱讀模式，按 1 後五個回答均停用。「他走了」與「我們走的時候，他還活著」指向兩個匿名 404 目標。其他三項皆空。 | 需要作者端核對記錄與公開規則，區分未發布、鎖定、缺稿或無效連結。不可據此推論男孩的結果。 |

**IFC-304 結果稿**　第 05 列的一般與逾時路徑不同。第 06 列沒有正倒數卻保留不可見逾時目標。第 09 列有 `aaaaa` 占位文字及兩個候選結果。第 18、19 列另有父親離開或受控制的不同敘述，圖中均不可達。不能據此將兩段指定為正式選項。請作者逐路核定稿件用途、金塊傷勢、父親狀態、物品歸屬、撤離條件及對應存檔，避免不同結果共用狀態。阿誠加入時點、不可逆事件與重大設定均留待作者決定。

<a id="tools"></a>

## IFC-401、IFC-402　待決策 · 作者工具與 AI

T10 在指定 main 執行以下檢索。`git grep` 無符合項時 exit 1 為正常結果。檢索範圍限本 repository 和所列路徑，無法排除另有私有服務。

```bash
git grep -nEi 'chatgpt|openai|\bmcp\b|orchestrator|start_session|get_scene_context|player_turn|summarize_turn|load_session|get_character_state' -- src tools Cargo.toml package.json .cursor
git grep -nEi 'journal\.css|JournalPage|sample_journal|/journal-demo' -- src public tools
git grep -nE 'reader_mode|ReaderTour|ChoiceImpactsEditor' -- src
git ls-files 'i18n/*.ftl' | wc -l
```

- **IFC-401　待決策**　首項僅命中 `.cursor/rules/ReviewGateV2.mdc:6–12` 等編輯器規則。未見產品的 MCP server、六個歷史工具、API Worker 或 Orchestrator。`Cargo.toml:24–47` 與 `src/main.rs:130–169` 顯示的是前端依賴與 provider。缺服務端規格和測試端點，未調用 AI 服務。先決定是否只給作者離線輔助、是否需要玩家執行時能力。若採用，另定伺服端金鑰、身份與最小資料、輸入輸出 schema、成本上限、超時、重試及審核責任。
- **IFC-402　待決策**　`src/pages/dashboard.rs:1000–1055` 已有人工編輯、保留其他翻譯及送出流程。`src/components/choice_impacts_editor.rs:587–593` 支援選項效果。`src/pages/story.rs:68–85` 以同一選項序列配各語系文字。T10 顯示 UI 翻譯資源與正文覆蓋不同。未見已驗收的自動生成、世界觀版本管理或發布審核流程。先核定權威來源、術語表、角色與時間線、人工審核、退回及發布權限。若後續自動化，先檢查 schema、目標、翻譯順序與狀態，避免直接寫入正式內容。本輪沒有生成或翻譯劇情。

<a id="reader"></a>

## IFC-403　待決策 · Reader Mode 與 Journal

**既有能力**　T10 的 Journal 檢索未找到指定的 Journal 名稱或路由。`src/enums/route.rs:15–42`、`src/components/settings.rs:39–44,163–178`、`src/pages/story.rs:307–349,1004–1116,1182–1235` 和 `src/components/story_content.rs:962–990` 已有閱讀設定、依語言展開、避免重複、存回路徑與隱藏一般手動選項。`src/components/reader_tour.rs:14–26,59–79,108–159` 及 [#240](https://github.com/ifecaro/Ifecaro-Engine/pull/240) 是首次導覽與重播的依據。

**T6、T9 結果**　既有閱讀模式 WASM 案例 10/10。於 1280×844 和 390×844 以繁中開啟新 context，依序按 `dialog[open] .tour-next`，確認 `data-target` 依序為 settings、reader、theme、page-turn、reading。每步 `.tour-card` 都落在視窗內，結束後重整沒有再次自動開啟。另以本機 fixture 設定 `settings_done=true`、`reader_mode=true`，本次自動展開表中 01→02→03→04→12→16，記錄六個段落 ID，正文沒有手動選項。樣本只代表一次選路。

**待定範圍**　若需求只是連續閱讀與基本操作，可由現有模式承接。若仍需日誌式排版，先核定設計、是否允許手動分支、繁中排印、鍵盤焦點與輔助技術驗收條件。未有核定設計或實機讀屏測試，暫不將 Journal 列為已取代。

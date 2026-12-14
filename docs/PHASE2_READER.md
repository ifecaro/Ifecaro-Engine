# Phase 2 閱讀進度與故事載入

2026-12-14 UTC · [基準 main ade3cee](https://github.com/ifecaro/Ifecaro-Engine/commit/ade3ceea6003d91606592b2894ff62ec97ead991) · [原始重現紀錄](ROADMAP_AUDIT.md#state)

## IFC-202　同源存檔

原本兩站都開啟 `ifecaro`。在同一個 Chromium 工作階段回放兩個前端，正式站略過首次導覽後，Staging 也不再顯示導覽。兩頁的 IndexedDB 清單只有一個 v6 資料庫。

現在 [前端啟動](../src/main.rs)先驗證部署位置，再以[建置環境](../src/constants/config.rs)選定資料庫。切換語言、深層路由、查詢參數或自訂掛載位置都不會改變選擇。部署位置不符時會在開庫前停止。

| 建置 | IndexedDB 名稱 | 同分頁的語言與網址暫存前綴 |
|---|---|---|
| Production | `ifecaro` | `ifecaro_` |
| Staging | `ifecaro-staging` | `ifecaro-staging_` |
| 開發及其他 | `ifecaro-development` | `ifecaro-development_` |

- 正式站保留原本的資料。Staging 第一次啟動時使用空庫。舊資料缺少可靠的環境來源，無法區分先前混入的測試進度，因此不自動搬移、刪除或合併。若同源下有多個 Staging 掛載，仍會共用 Staging 存檔。
- 設定、首次導覽、章節路徑、停用選項、隨機結果、選擇效果與最新角色快照均使用同一分區。除錯選單的「清除所有故事選擇」維持原有範圍，只清路徑、停用選項及隨機結果。現在於一筆交易完成後才回報成功，保留設定、角色快照和選擇效果。重整後由儲存內容重新載入。
- 名稱分區防止應用程式誤用存檔。同源程式仍能存取其他庫。需要瀏覽器強制隔離時應分設 origin。此處只驗證本機續讀，尚未驗證帳號登入、伺服器權限、跨裝置同步、倒數或同站多分頁寫入衝突。

## IFC-201　資料升級與分頁

原本先讀隨機選項時，v6 只會建立四個 object store，寫角色快照會出現 `NotFoundError`。[共用開庫流程](../src/services/indexeddb_js.js)升到 v7，僅補齊缺少的 store，保留所有既有資料。升級遭舊連線阻擋時會回報錯誤，關閉較舊分頁後重整再試。清除操作失敗時保留原紀錄。

**回復限制**　舊版程式明訂開啟 v6，無法讀取升級後的 v7，可能發生 `VersionError`。如需回復前端，應保留 v7 讀寫與環境分區相容程式。避免直接退回 v6 客戶端或要求讀者刪庫。舊版 Staging 分頁仍可能操作原庫，切換版本時應關閉或重整。

### 故事 JSON 相容規則

沿用現行 PocketBase JSON，沒有新增二進位檔、密鑰或資料庫 migration。現行第一版格式沒有獨立的線上版本欄位。段落以記錄 ID 和 `chapter_id` 關聯，`texts` 保存各語系內容，選項 `to` 支援字串或字串陣列。新增可選欄位時舊客戶端忽略未知欄位，必填欄位或型別變更須先提供相容解析及測例。

[清單載入器](../src/services/api.rs)依序取回 `page`、`perPage`、`totalItems`、`totalPages` 和 `items`。支援 UTF-8 BOM、空清單與只有 `items` 的舊單頁回應。頁碼重複、筆數不全、總數改變、JSON 損壞或 HTTP 失敗時，該清單不發布部分結果。故事頁等章節和段落都載入完成後才顯示正文、產生選項或自動展開。頁面之間若資料變動但筆數相同，僅靠分頁資訊無法保證一致快照。

## IFC-203　路由切換、網址和行動版

[路由測試](../tests/frontend_mount.py)用一筆寫入交易暫緩停用選項的讀取，等故事頁切到 Dashboard 後才釋放。修正前，讀取完成時會更新已卸載的元件，在 `StoryContent` 觸發 `Dropped(ValueDroppedError)`。現在故事頁的讀取工作會隨元件卸載而取消。元件仍在時，也會先核對段落 ID，再套用該段落的停用選項。已送出的存檔寫入可繼續完成。

Manifest 的啟動位置、範圍與圖示相對於 manifest 自身解析，避免 Staging 從根目錄開啟正式站。移除 Dioxus 設定中不存在的字型與固定檔名預載，保留建置工具產生的指紋資源。行動版的 Node Runtime Demo 避開底部導覽列。除錯選單在建立路由前記錄啟動模式。

## 重跑測試

本次兩份發行版建置、8 種掛載情境和同源互動測試均通過。包含正式站、Staging、自訂路徑上的延遲讀取，以及部署錯誤時不開啟資料庫。另通過 363 項本機 Rust 測試、15 項瀏覽器 WASM 測試與 15 項部署工具測試。

在 Linux 安裝 Python Playwright 與 Chromium 或 Chrome。以下前端測試使用拋棄式瀏覽器環境，攔截網路請求，搭配合成記錄。未連線至線上資料庫或 VPS。

```bash
python tests/phase2_reader.py
cargo test --locked --no-fail-fast -- --test-threads=1

# 在暫存目錄保存兩份獨立建置，套用與部署相同的掛載設定
work=$(mktemp -d)
config="$PWD/scripts/configure-frontend.sh"
for env in production staging; do
    mount=""
    flags=()
    if [ "$env" = staging ]; then mount=/staging; flags=(--base-path staging); fi
    VITE_APP_ENV="$env" dx build --locked --release --platform web --bin ifecaro "${flags[@]}"
    cp -R target/dx/ifecaro/release/web/public "$work/$env"
    (cd "$work/$env" && sh "$config" "$mount" "<meta name=\"ifecaro-base-path\" content=\"$mount\">")
    python tests/frontend_mount.py "$work/$env" "$env"
done
python tests/phase2_reader.py "$work/production" "$work/staging"
```

- [IndexedDB 測試](../tests/player_storage.js)覆蓋新建、v5、完整及缺表的 v6、先讀隨機、舊連線阻擋、較新版本、交易中斷與兩站交互操作。
- [瀏覽器測試](../tests/phase2_reader.py)使用一頁一筆的兩頁章節及段落，驗證跨頁選擇、兩站重整、導覽、清除與語言隔離。分別對章節與段落的第二頁注入截斷 JSON 和 HTTP 503，確認只顯示錯誤，無法操作殘留選項。另檢查啟動位置、圖示回應以及 1280×844 和 390×844 的實際按鈕點擊。行動尺寸由 Chromium 模擬，未驗證 Android／Termux 實機。

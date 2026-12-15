# IFC-301、IFC-306　引擎驗證

本 repo 只保存引擎、資料規格、通用工具與合成測試。作品正文、角色、實際記錄 ID、分支圖、匯出檔、編務註記與檢查報告均留在 repo 外。提交問題或 PR 時，請以最小合成資料重現。

## 在本機檢查外部匯出資料

[離線檢查工具](../scripts/check_story.py)只用 Python 標準函式庫，不會連線或修改資料。先在 repo 外準備輸入及輸出目錄。`EXPORT_DIR` 內的 `chapters.json` 和 `paragraphs.json` 各為一個含 `items` 的完整回應，或按頁碼排列的完整回應陣列。有分頁時須保留 `page`、`perPage`、`totalItems` 和 `totalPages`。

以 `START_ID` 指定要檢查的起點。報告和錯誤訊息可能含有記錄 ID 或連結，請將 `OUTPUT_DIR` 設為 repo 外已存在的目錄，勿貼到 PR、issue 或 CI。

```sh
python3 scripts/check_story.py "$EXPORT_DIR" --start "$START_ID" \
    > "$OUTPUT_DIR/story-report.json" 2> "$OUTPUT_DIR/story-errors.log"
```

- 檢查範圍是起點所屬章節。跨章節會核對目的地並列為出口，不再往下遍歷。
- `--locale` 可重複指定。省略時逐一檢查該章節出現的語系，包括文字缺失、標籤數量、空白選項及目標譯文。
- `direct` 只計算一般連結，`with_timers` 加入有正倒數的逾時連結。這是結構上的可達性，玩家狀態、隨機選擇與實際倒數仍需另外驗證。
- 可用 `--review "$REVIEW_FILE"` 載入外部 JSON 物件。選填的 `endings` 列出無選項的終點 ID，`locked` 列出 `[來源 ID, 選項索引]`，`loop_edges` 列出 `[來源 ID, 選項索引, 欄位, 目標 ID]`。索引從 0 開始，欄位為 `to` 或 `timeout_to`。只接受與資料相符的分類，無法略過缺失目標。

| 結束碼 | 含義 |
|---|---|
| 0 | 已輸出報告，`issues` 各項皆空。 |
| 1 | 已輸出報告，有待檢查的項目。 |
| 2 | 參數、檔案、分頁、記錄格式或外部分類無效，未產生有效報告。 |

## 驗證引擎行為

CI 與本機測試用合成資料，無須準備作品。發佈時從空的輸出目錄建置，避免封裝先前版本殘留的靜態檔。下列指令從 repo 根目錄執行。瀏覽器測試需安裝 Playwright 及 Chrome 或 Chromium，`DIST` 指向對應環境的 Web 建置目錄，`ENVIRONMENT` 為 `production` 或 `staging`。

```sh
python3 -B -m unittest discover -s tests -p 'test_check_story.py'
cargo test --locked --test story_branches
python3 -B tests/frontend_mount.py "$DIST" "$ENVIRONMENT"
python3 -B tests/phase3_reader.py "$DIST" "$ENVIRONMENT"
```

[Dashboard 測試](../tests/frontend_mount.py)檢查空清單及 API 提供的選項。[瀏覽器回歸測試](../tests/phase3_reader.py)攔截網路請求，在獨立瀏覽器內驗證連續更新、重整續讀、缺譯、多目標、閱讀模式與倒數切換。測試結果只表示引擎在這些條件下的行為。

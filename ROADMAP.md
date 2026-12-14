# Ifecaro Roadmap

2026-12-13 UTC · [ifecaro/Ifecaro-Engine · main @ acfa676](https://github.com/ifecaro/Ifecaro-Engine/commit/acfa6768689fa3b943706556fa813bf8514fd521) · [查核報告與 PR 摘要](docs/ROADMAP_AUDIT.md)

> **Phase 2 進度（2026-12-14 UTC）**　[#244](https://github.com/ifecaro/Ifecaro-Engine/pull/244) 已合併。[閱讀進度隔離、分頁與瀏覽器測試](docs/PHASE2_READER.md)已在隔離環境驗證。實機版本和後端權限仍待查核，建議維持暫停 Staging Dashboard 編輯及發布。

## 1. 如何使用

本清單由提供的 Roadmap 更新，保留 18 個 ID 和各階段驗收條件。狀態連至本次結論。勾選只代表該條件已有證據，未勾選的項目包括部分通過、需現場查證及待決策事項。下次評估以當時的 main 和資料快照重查。

- **P0** 優先保護環境和資料。部署前先核對 [IFC-101 路由](docs/ROADMAP_AUDIT.md#staging)、[IFC-103 實機與權限](docs/ROADMAP_AUDIT.md#vps)及 [IFC-202 存檔相容性](docs/PHASE2_READER.md)。
- **P1** 著重引擎、建置和第一章。**P2** 涵蓋需核定的進階工具與閱讀體驗。IFC-202 因重現跨環境共用進度，由原 P1 提升為 P0，僅限隔離問題。
- 沿用 Rust、Dioxus/WASM、PocketBase 與 Nginx。以驗收結果決定下一個獨立 PR，已證實存在的功能不重做。部署、修改 VPS、正式資料或劇情均須另行授權。
- 受阻項目見 [VPS 唯讀清單](docs/ROADMAP_AUDIT.md#vps) 與 [作者待確認事項](docs/ROADMAP_AUDIT.md#branches)。不記錄私鑰、Token、密碼或玩家資料。

### 狀態定義

| 狀態 | 意義 |
|---|---|
| 待查核 | 有歷史討論，但尚未取得目前版本的完成證據 |
| 素材缺口待比對 | 專案附檔未提供續篇，須比對實際故事資料 |
| 待決策 | 曾提案或討論，不代表已正式排定實作 |
| 待實作 | 已重現與既有要求不符的缺口，修正留給獨立任務 |
| 開發中 | 已有對應工作分支或 PR |
| 待驗收 | 已有實作或內容，尚未通過全部驗收條件 |
| 已驗收 | 有足夠證據確認完成 |
| 已取代／不適用 | 經查核已由其他機制取代，或不再適用 |
| 受阻 | 缺少必要權限、環境、資料或決策 |

## 2. Phase 0 — 現況盤點

| ID | 優先級 | 任務 | 狀態 | 查核結果與下一步 |
|---|---|---|---|---|
| IFC-000 | P0 | 盤點 main、PR、CI、部署架構及全部 Roadmap 項目 | [已驗收](docs/ROADMAP_AUDIT.md#scope) | 已完成 18 項盤點。證據、未測原因與 PR 摘要見報告。 |

### IFC-000 驗收

- [x] 記錄當前 main commit SHA、日期、查核範圍及工具鏈版本。
- [x] 檢查 repo 的 README、部署／建置文件、CI workflows、Docker／Compose、Nginx、PocketBase migrations（如有）、前端路由、故事格式、儲存機制及現有測試。
- [x] 比對歷史 PR（包含先前提及的 #236，若仍可取得），確認是否合併、已被取代或仍有效。
- [x] 每個 IFC 任務標示現況、證據（檔案路徑、行號、commit／PR、測試結果）、剩餘工作與阻礙。
- [x] 區分 repo 可證明的設定與 VPS 實際運作狀態，不以 CI 綠燈或 merged PR 推論 Production 已部署。
- [x] 輸出 `docs/ROADMAP_AUDIT.md`（若 repo 有既定文件目錄或命名規則，沿用並說明），並更新 Roadmap 狀態。
- [x] 確定下一個最值得實作的任務。此次僅盤點與文件更新，不改產品行為。

## 3. Phase 1 — VPS、部署、版本與安全

| ID | 優先級 | 任務 | 狀態 | 查核結果與下一步 |
|---|---|---|---|---|
| IFC-101 | P0 | Staging 可用性與 Nginx 路由 | [待驗收](docs/ROADMAP_AUDIT.md#staging) | 前端與部署工具已統一掛載路徑。[隔離測試](tests/frontend_mount.py) 覆蓋讀寫。線上路由和後端資料隔離仍待維運確認。 |
| IFC-102 | P0 | GitHub Actions、GHCR、部署與回復機制 | [待驗收](docs/ROADMAP_AUDIT.md#delivery) | 兩個入口已共用部署檢查。[前端切換與回復](docs/PHASE1_DEPLOYMENT.md)通過隔離演練，待核實部署帳號和環境權限。 |
| IFC-103 | P0 | Production Nginx / PocketBase 暴露面與資料保護 | [受阻](docs/ROADMAP_AUDIT.md#security) | 正式站範本預設限制 8090，已測代理、資料目錄檢查和同版測試副本還原。仍缺實機規則、版本、資料及權限驗證。 |
| IFC-104 | P0 | Contabo PHP 通知與實際安裝情況 | [受阻](docs/ROADMAP_AUDIT.md#php) | 隔離映像未見 PHP CLI 或套件。仍缺 Contabo 通知原文、實機套件與容器清冊。 |
| IFC-105 | P1 | 版本號顯示、建置版本及部署一致性 | [已驗收](docs/ROADMAP_AUDIT.md#version) | 已比對建置、公開版本與條件式標籤。常駐顯示另議。 |

### IFC-101 — Staging

歷史 502 本次未重現。#236 已合併，處理掛載來源缺失。本次發現的 API 路徑問題另見報告。

- [x] 驗證 repo 的兩份預設 Nginx 設定及三套替代設定通過隔離語法檢查。
- [ ] 核對 VPS 實際 Compose 掛載來源、檔案類型與生效設定。
- [x] 驗證 Staging 首頁、深層路由重整、JS、WASM 與 CSS。
- [ ] 排除讀寫請求跨環境，並處理字型、manifest 與入口路徑差異。
- [x] 兩站公開 PocketBase 健康端點均回 HTTP 200 和 JSON code 200。
- [ ] 確認實際反向代理、PocketBase 權限與 Production 資料隔離。
- [ ] 確認 Staging 部署對 Production 沒有非預期影響。
- [x] 如有 Cloudflare，檢查快取是否造成版本不一致。不預設需要清除所有快取。
- [x] VPS 若不可存取，提供以現行 Compose 設定為基礎的唯讀檢查指令及判讀方法。

### IFC-102 — 建置、發佈、部署

- [x] 核對 CI 觸發、GHCR 發佈和 repo 提供的 VPS 手動部署流程。
- [ ] 確認正式與測試環境如何識別版本、分隔 secrets 與部署目標。
- [ ] 核對部署端的 SSH profile、執行使用者和 identity，釐清過去回報的 `/root/.ssh/id_rsa` 缺失。不得新增或輸出私鑰。
- [x] 發佈產物可追溯至 commit。已確認舊 GitHub 預發行流程由 GHCR 發佈取代。
- [x] 確認部署健康檢查、失敗處理及[安全回復策略](docs/PHASE1_DEPLOYMENT.md)。不對含有新資料庫 migration 的版本承諾無條件回滾。
- [x] 在安全測試環境驗證兩站部署、Staging 前端失敗與手動回復。Production 實際部署須另行授權。
- [x] 記錄目前手動部署的利弊。
- [ ] 決定是否需要自動化。未核定前不增加遠端部署權限。

### IFC-103 — Production 資安與資料保護

- [x] 盤點 repo 的 `/db/` 和 `/staging/db/` 代理、rewrite、redirect 與 headers。
- [ ] 核對實際生效的 Nginx 設定、可信代理與管理介面存取策略。
- [ ] 比對 Compose port binding、Docker 網路、防火牆及外部可達性。不以單一設定推論安全性。
- [ ] 若確認 PocketBase 不必直接對外，提出限制暴露面的最小修改，並驗證反向代理仍能正常連線。
- [ ] 比對 Nginx、PocketBase 及其他元件的實際版本、更新策略及官方公告，避免拉取未測試的浮動版本。
- [ ] 檢查資料備份、還原、migration 相容性及 Collection API rules。只於測試副本驗證還原。

### IFC-104 — PHP 通知

- [ ] 區分 Arch Linux 主機套件、執行中的服務及各 Docker Image 內的元件。
- [ ] 確認是否真的存在受該公告影響的 PHP 版本或元件。若缺原公告內容，標記待補資料。
- [ ] 若未使用且未安裝受影響元件，記錄證據並結案。若有，依官方公告評估更新或安全移除。
- [x] 若沒有 VPS 權限，提供唯讀查詢方式，例如 `pacman -Q | grep -Ei '^php([0-9]+)?(-|[[:space:]])'`、服務清單與容器檢查，避免僅憑 repo 判定。

### IFC-105 — 版本號顯示

正式和 Staging 建置在啟動網址帶 `debugmode=true` 時於左下角顯示版本。development 即使帶此參數也隱藏。辨識 commit 請讀各站的 `version.json`。

- [x] 找出版本來源、編譯期優先順序和 commit metadata。
- [x] 記錄版本號的顯示位置、條件與不顯示時的行為，驗證開發／正式／Staging 建置差異。
- [x] 確認發佈產物及對外提供的前端版本可追溯到 commit。是否改成永久顯示須另行決策。
- [x] 依目前條件式設計結案，不擴充 UI。

## 4. Phase 2 — 引擎核心與可靠性

| ID | 優先級 | 任務 | 狀態 | 查核結果與下一步 |
|---|---|---|---|---|
| IFC-201 | P1 | `.ifecaro` Loader、加密與章節 Key 管理 | [待驗收](docs/PHASE2_READER.md) | 已驗證 JSON 多頁載入及 IndexedDB v7 補表。現行故事沒有二進位或章節 Key 流程。 |
| IFC-202 | P0 | PocketBase 玩家狀態與 Session 恢復 | [待驗收](docs/PHASE2_READER.md) | 已隔離兩站本機進度並保留正式站原庫。帳號、權限、跨裝置及並行一致性另待確認。 |
| IFC-203 | P1 | Dioxus Runtime、WASM 與建置環境 | [待驗收](docs/PHASE2_READER.md) | 已修正離開故事頁時的崩潰，驗證掛載、manifest 與行動尺寸點擊。尚未驗證 Android／Termux 實機。 |

### IFC-201 — 故事 Loader 與本機儲存

歷史設計包含 `K_app`、`K_user`、`K_chapter`、StoryBinary、Hash 段落 ID、IndexedDB。先查核是否仍採此方案。原本提過的 per-node 加密、完整故事切換與真實後端下載不自動納入本階段。

- [x] 確認現有故事格式、ID 來源及讀取流程。
- [x] 定義 JSON 版本與相容策略，驗證多頁資料載入。
- [x] 驗證 JSON 正常載入、重整、BOM、截斷資料與 HTTP 503。
- [ ] 若採二進位格式，補測損毀檔案與錯誤 Key。
- [ ] 若日後採用使用者／章節獨立 Key，另驗證跨使用者與跨章節隔離、金鑰生命週期與本機快取。現行 JSON 流程不適用。
- [x] 確認 IndexedDB 適用時的版本升級、資料清理與錯誤回復。
- [x] 記錄瀏覽器端的安全限制。可解密的內容仍可能被授權使用者擷取。前端內嵌秘密不可作為可信安全邊界。
- [x] 補足實際缺少的單元／整合測試，若目前採用其他格式或儲存方式，先記錄差異。

### IFC-202 — 玩家狀態與 Session

歷史設計希望儲存 scene、stats、flags、countdown、injuries、trust 等精確狀態。不將每回合生成的整篇劇情全文寫入玩家狀態資料庫。故事正文與玩家存檔是不同概念。

- [x] 隔離同源兩環境的設定、路徑、停用、隨機與角色資料，保留既有正式進度。
- [ ] 確認現有 schema、migration、身份驗證及 API rules。
- [x] 以隔離存檔重現開局、分支選擇與重整續讀。
- [ ] 驗證重新登入、跨帳號與 Session 恢復。
- [ ] 驗證不同帳號不能讀取或修改他人的存檔。伺服端應有適當的權限與資料驗證。
- [ ] 處理重複請求、並行更新、斷線、存檔失敗等會破壞狀態一致性的案例。
- [ ] 驗證倒數及其他狀態在跨裝置、暫停、恢復時符合核定規格。若尚無規格，先列為待決策。
- [ ] 若現行策略不是每回合同一筆快照，評估等效行為與資料一致性，不為了符合舊討論強行改 schema。

### IFC-203 — Dioxus / WASM 建置

- [x] 使用 repo 規定的工具鏈及 CI 命令，重現開發、PR、正式與 Staging Web 建置。
- [x] 主要路由可初始化和重整，已執行無頭瀏覽器測試。
- [x] 處理字型、manifest 與行動版示範按鈕，再驗證資源和操作。
- [x] 重現並修正切換至 Dashboard 後，延遲的讀取結果寫入已卸載元件造成的 panic。
- [ ] 僅在能重現時處理其他空白畫面、Trunk entry point、Termux 的 wasm-bindgen 相容問題。
- [x] 記錄 Termux 實機測試限制和 Linux CI 建置方式。
- [x] 保留最小重現步驟、測試結果及修復證據。

## 5. Phase 3 — 第一章故事分支與內容驗證

資料來源為公開 PocketBase 的 chapters、paragraphs 和原清單的情節線索。公開 API 的空目標或 404 只能說明該時點的可見性。作者端底稿、發布規則及人物設定仍需另查。

| ID | 優先級 | 任務 | 狀態 | 查核結果與下一步 |
|---|---|---|---|---|
| IFC-301 | P1 | 建立第一章節點圖與既有內容索引 | [已驗收](docs/ROADMAP_AUDIT.md#graph) | 已建立公開快照的 19 節點、37 選項索引。限本次匿名可見資料。 |
| IFC-302 | P1 | 醫院樓層與隊伍分開行動 | [待決策](docs/ROADMAP_AUDIT.md#branches) | 三樓有連結，八、九樓、地下室及分隊的目標皆空。請作者確認開放範圍。 |
| IFC-303 | P1 | 違抗總部命令的分支 | [待決策](docs/ROADMAP_AUDIT.md#branches) | 總部命令分支一通一空。查明第二個選項是否應鎖定。 |
| IFC-304 | P1 | 父親持槍對峙與兩種攻擊結果的後續 | [待決策](docs/ROADMAP_AUDIT.md#branches) | 四個非攻擊選項中一項已有後文。另有倒數、孤立節點與結果稿待核定。 |
| IFC-305 | P1 | 放棄男孩路線的後續 | [受阻](docs/ROADMAP_AUDIT.md#branches) | 五個回答皆未能前進。兩個目標公開讀取為 404，另外三個為空，需作者端比對。 |
| IFC-306 | P1 | 劇情狀態、分支可達性及內容一致性 | [待驗收](docs/ROADMAP_AUDIT.md#validation) | 公開圖未通過。三個不可見目標、兩個不可達節點，另有翻譯錯位。 |

### 第一章查核範圍

以 [公開節點與選項索引](docs/ROADMAP_AUDIT.md#graph) 取代附件推測圖。設定章 9 個節點，第一章 19 個，第二章有章節記錄但清單中無所屬段落。第一章從 `storystartpoint` 僅沿選項可達 12 個節點，加入有正倒數的逾時候選後可達 17 個。這是圖形分析的上限。

### IFC-301 / 302 / 303 — 節點、醫院、總部命令

- [x] 記錄公開故事來源、章節 ID、node ID、選項索引、下一節點及條件。資料未提供獨立 choice ID。
- [x] 檢查八樓、九樓、地下室及分開行動的公開連結，標出九樓用途待確認。
- [x] 檢查「我不能拿全隊生命開玩笑。」的公開連結。
- [ ] 作者確認保留、鎖定、結局與待補項目，核定後再設計續篇。

### IFC-304 / 305 — 阿誠與男孩

- [x] 比對四個非攻擊選項的公開目標。
- [ ] 請作者確認兩份結果稿的定位、角色與物品狀態和撤離選項。各路線應分別保存狀態。
- [x] 逐一檢查拋棄男孩路線中以下五種回答的連結，包括「他走了。」「我們走的時候，他還活著。」「我們把他留在那裡，他沒救了。」「你太晚回去了。」「（沉默）」。
- [ ] 未經作者確認不得自行決定男孩是否死亡、阿誠何時入隊、是否有不可逆的角色死亡或重大世界觀揭露。

### IFC-306 — 故事驗收

- [ ] 所有正式發布的選項均有可達的下一節點、明確結局或已定義的鎖定條件。不把未寫完的節點誤當結局。
- [x] 檢查公開節點 ID 唯一性、目標、起點可達性與循環。
- [ ] 排除未核定的斷鏈和不可達節點，另核定合法循環。不把所有循環一律當 Bug。
- [ ] 使用測試存檔或 fixtures 驗證角色狀態、旗標、條件、倒數、狀態恢復與不同路線的隔離。
- [ ] 檢查人物設定與各分支的時間線、總部命令、醫療魔法限制、角色語氣等一致性。發現矛盾先回報作者。
- [x] 檢查多語共用 ID、選項次序及缺譯處理。
- [ ] 確認各語系發布範圍，排除已知錯位與未翻譯路徑造成的中斷。
- [x] 評估依現行資料格式建立唯讀故事檢查。報告附可重現的查核方法，尚未新增 CI。

## 6. Phase 4 — 進階功能與閱讀體驗

| ID | 優先級 | 任務 | 狀態 | 查核結果與下一步 |
|---|---|---|---|---|
| IFC-401 | P2 | ChatGPT / MCP / API Worker 整合 | [待決策](docs/ROADMAP_AUDIT.md#tools) | 未找到應用程式的 AI Worker 或 MCP 介面。先定義用途和授權。 |
| IFC-402 | P2 | 劇情分支生成、多語言與世界觀資料管理 | [待決策](docs/ROADMAP_AUDIT.md#tools) | 現有人工編輯與翻譯流程。生成、審稿及世界觀資料管理尚未核定。 |
| IFC-403 | P2 | Journal 閱讀展示與現有 Reader Mode 整合 | [待決策](docs/ROADMAP_AUDIT.md#reader) | 已有 Reader Mode 與五步導覽。獨立 Journal 的視覺需求待確認。 |

### IFC-401 / 402 — 內容工具

- [x] 查核是否已實作 API Worker、Orchestrator 或 MCP 相關工具。歷史名稱有 `start_session`、`get_scene_context`、`player_turn`、`summarize_turn`、`load_session`、`get_character_state`。
- [ ] 確認內容產製是作者輔助流程或玩家執行時流程（或兩者皆有），並分別定義安全邊界與責任。
- [ ] 若仍要建置，先核定最小範圍、輸入輸出 schema、模型成本、重試、權限與人工審稿機制。
- [ ] 若有自動生成分支／多語言資料，加入格式、節點連結、專有名詞、世界觀與人物一致性檢查。不能自動將未審稿內容發布到正式環境。
- [ ] 未核定需求前，不新增外部 AI 依賴或儲存 API Key 至前端。

### IFC-403 — Journal / Reader Mode

- [x] 搜尋歷史構想 `journal.css`、`JournalPage`、`sample_journal`、`/journal-demo` 與現行 Reader Mode。
- [x] 驗證五步導覽、閱讀模式自動展開及重整行為。
- [ ] 若既有 Reader Mode 已滿足需求，標為已取代並結案。
- [ ] 若仍需要軍事行動日誌風格，先取得設計確認，再做最小原型，驗證手機與桌面閱讀、繁體中文排版、選項操作與無障礙。
- [ ] 不為純視覺效果重寫核心故事引擎。WebGPU 等效果屬另行評估的選配。

## 7. 里程碑及變更範圍

1. **已完成 Phase 0**　[查核證據和重現方式](docs/ROADMAP_AUDIT.md#scope) 已涵蓋全部任務。
2. **部署與資料隔離**　先封住跨環境風險，再由維運人員核對權限、實機版本、備份與還原。
3. **引擎可靠性**　修正已重現的儲存和載入缺口。登入策略、倒數語義與跨裝置需求另定。
4. **第一章發布**　作者可同步比對節點。發布前須通過連結、狀態、翻譯與結局驗收。
5. **進階工具**　僅實作核定的內容工作流程或閱讀設計，不預排交付日期。

## 8. 後續 PR 回報

每個 PR 記錄 IFC ID、基準 SHA、重現條件、變更檔案、指令、通過與失敗結果、未測原因，以及對 Production、Staging、資料和回復的影響。另列待決策項目與下一步。參見 [IFC-000 PR 摘要](docs/ROADMAP_AUDIT.md#summary)。

## 9. 依據與限制

查核使用兩份委託附件、GitHub main、相關 PR 與 Actions、GHCR 產物、公開唯讀 HTTP 回應和隔離測試。未取得 VPS、後台規則、私人故事底稿、測試帳號或 Contabo 通知。版本、資料和可達性均有時間範圍。未部署、修改產品或正式資料。

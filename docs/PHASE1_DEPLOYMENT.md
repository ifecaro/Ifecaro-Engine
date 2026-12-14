# Phase 1 部署與回復手冊

2026-12-14 UTC · 基準 [main 29da884](https://github.com/ifecaro/Ifecaro-Engine/commit/29da88401194211655e331be7057bbd338de299d) · [Phase 0 查核報告](ROADMAP_AUDIT.md#delivery)

本次在本機隔離環境演練，未連線至 VPS。GitHub Actions 發布映像，維運人員另行決定部署時間與目標。更新 repo 不會同步更新 VPS 上的 Compose、Nginx 或環境檔。

## 選擇版本與環境

1. 從該次 Actions 摘要記下目標環境、完整 Git SHA、前端 `sha256:…` 和目前服務中的上一組已知可用版本。兩站分開記錄。浮動標籤可被其他建置覆蓋，特別是同庫 PR 共用的 `latest-staging`。請使用相應環境建置的映像，改標籤無法改變環境。
2. 用部署帳號在本機檢查 `ssh -G ifecaro-staging` 或 `ssh -G ifecaro-production` 的主機、使用者及 identity。先經可信管道核實主機指紋。不要貼出 SSH 設定、私鑰、完整 Compose 模型或容器環境。Rust 入口沒有指定金鑰時沿用 OpenSSH profile 或 agent。Termux 捷徑的指定金鑰仍優先。
3. 依[唯讀查核清單](ROADMAP_AUDIT.md#vps)比對實際專案、掛載及連接埠。兩站使用獨立目錄、前端 volume、`data`、`hooks`、`public`、環境檔及加密金鑰。`PB_DATA_DIR` 預設仍為 `./data`。保留既有路徑和原本的 32 位元組金鑰。若需搬遷或更換金鑰，先另訂資料遷移計畫。
4. 更新完整服務前，記下 Nginx 與 PocketBase 的實際 digest、設定、資料版本和還原點。以支援的一致性備份方式保存 `pb_data`、外部檔案和相關設定，金鑰分開保管。先在隔離副本測試還原、migration、登入與 Collection API rules。未確認相容性時不要直接更換後端版本。

[Production](../docker-compose.production.yml) 預設綁 `127.0.0.1:8090`，Nginx 走 Docker 網路 `pocketbase:8090`。既有 `POCKETBASE_HOST_PORT=8090` 會覆蓋預設值並可能公開服務。確認直接連線需求後移除舊設定或明訂 `127.0.0.1:8090`。[Staging](../docker-compose.staging.yml) 預設 18080、18443、18090 未限主機 IP。正式入口經 Docker host gateway 存取 18080、18090，改綁 loopback 前須先調整代理。需核對 Docker 轉送、主機及供應商的 IPv4／IPv6 規則。

三份範本固定 Nginx 1.30.9 與 PocketBase 0.43.1 的映像摘要。升級前比對[官方公告](ROADMAP_AUDIT.md#security)及變更紀錄，以 `NGINX_IMAGE`、`POCKETBASE_IMAGE` 指定已驗證的完整映像參照。舊 `docker-compose.deploy.yml` 僅供 Staging，保留舊 volume 名稱。使用新版時 `NGINX_CONF_PATH` 要指向單一 Staging 設定檔。

## 部署及故障處理

[Termux 和 Rust 的設定方式](../README.md#-deployment)略有不同，兩者皆以單次 SSH 執行 [deploy-vps.sh](../scripts/deploy-vps.sh)。部署前會解析映像 digest，核對 OCI 環境、revision、`version.json` 和指定的 SHA，再以相同 digest 檢查 Compose 設定。Termux 完整部署若省略 SHA，就只核對映像內的一致性。建議每次指定 SHA。

同一工作目錄以 `flock` 互斥。腳本會比對目前 Docker daemon 上仍存在的 Compose 服務容器，包含已停止的容器，拒絕衝突的前端 volume、重疊的 PocketBase 資料目錄及既有專案的資料目錄變更。已刪除容器、不同主機、不同目錄同時初次部署或儲存系統的其他別名仍需人工核對。直接執行 Compose 會略過腳本的保護。

**只切換前端**　同一套指令可更新或回復前端。以 Staging 為例，先將 `DIGEST` 和 `COMMIT` 設為確認相容的同一組版本，選用一個入口。

```bash
bash scripts/deploy-termux.sh staging "${DIGEST:?}" "${COMMIT:?}" --frontend-only

# 或使用已設定 .env.staging 的 Rust 入口
FRONTEND_IMAGE="ghcr.io/ifecaro/ifecaro-engine@${DIGEST:?}" \
DEPLOY_EXPECTED_GIT_SHA="${COMMIT:?}" \
cargo run --manifest-path tools/deploy-remote/Cargo.toml --release -- staging --frontend-only
```

此模式要求 Nginx 正在使用目標 volume。一次性容器先準備檔案，保留舊指紋資源，再依序替換 `index.html`、`version.json`。不會重建 Nginx、PocketBase 或還原資料庫。整個目錄的更新無法一次完成，未帶指紋的資源可能先變動，舊檔也會累積。持久部署設定須另行同步，避免之後直接啟動 Compose 覆蓋本次切換。

**完整部署**　省略 `--frontend-only` 會拉取後端映像並執行 Compose。新版範本等 PocketBase 健康後才清空並重填前端 volume，期間可能短暫中斷。若後端版本有變，啟動可能執行資料遷移。

**檢查失敗**　結束碼非零時先確認失敗階段。線上檢查會比對 Nginx 及公開版本、PocketBase 健康狀態、首頁、CSS、JS 與 WASM 類型。公開檢查失敗時新版可能已生效。先查兩站版本、路由和 API，停止後續發布。若只有前端有問題且舊版仍相容，以上一組 digest 和 SHA 執行前端切換，再驗證讀寫是否抵達正確環境。遇到資料庫或 migration 問題，暫停寫入並保留現場副本，經授權後再按驗證過的還原計畫處理。腳本不會自動降版或覆寫資料。

## 隔離驗證紀錄

- [部署回歸測試](../tests/deployment.sh)使用真實 Compose 設定解析，模擬 SSH、容器執行及 HTTP。涵蓋三份範本、兩個入口、錯誤環境與 SHA、金鑰缺失或長度錯誤、掛載衝突、符號連結、錯誤路徑、Nginx 版本及 WASM 類型。可在有 Bash、Rust、Docker Compose v2 和 jq 的 Linux 執行以下指令。

  ```bash
  cargo test --manifest-path tools/deploy-remote/Cargo.toml -- --test-threads=1
  bash tests/deployment.sh
  ```

- 另在本機 Docker 建立兩個獨立 Compose 專案，使用拋棄式金鑰與資料，覆寫容器名稱和對外連接埠。兩份 Nginx 設定通過 `nginx -t`。本機入口使用正式站設定，以隔離網路轉送 Staging。SSH 和外部網址由測試轉接至本機。首次 PocketBase 健康檢查因代理回 403，改用 `wget -Y off` 直連 `127.0.0.1` 後兩站正常啟動。
- 先拒絕錯誤的資料目錄，再將 Staging 從 `acfa676` 切換至 [#243](https://github.com/ifecaro/Ifecaro-Engine/pull/243) 的 `92bedae`，模擬公開健康檢查回 503。指令正確回報失敗，手動切回 `acfa676` 再切至 `92bedae`。每步比對兩站版本、深層路由、健康端點、各站專屬測試檔和四個服務容器 ID。Production 保持 `a6c20bc`。舊版僅用於演練，仍有 [IFC-101 風險](ROADMAP_AUDIT.md#staging)，不可當成線上安全回復建議。
- 取出 #243 的 `/dist`，執行 `python tests/frontend_mount.py <dist> staging`，七組 Chromium 情境通過。網路請求由測試攔截。
- 將測試用 Staging PocketBase 停機複製後，在隔離容器用相同版本和金鑰還原。SQLite `PRAGMA integrity_check` 通過，六個內建集合存在，健康端點回 200。未使用真實帳號或正式資料，未驗證跨版遷移。
- IFC-104 僅檢查測試前端、Nginx 和 PocketBase 映像中的 `command -v php` 及 Alpine 套件清冊，未見 PHP CLI 或 PHP 套件。仍缺 Contabo 通知、實際主機與完整容器清冊，無法判定 VPS 是否受影響。

| 本機演練使用的 GHCR 前端 | Git SHA | sha256 摘要 |
|---|---|---|
| Production | `a6c20bc4af184eeeca2ccbfe4ac9b03a947a7aca` | `a89c1a6552ba2e9787d00237fd20e7c731ff1dcc2f5e0364ba633e5ec311ad59` |
| Staging 舊版 | `acfa6768689fa3b943706556fa813bf8514fd521` | `58729702c056fd60c2a884276f514d38252ba98225bc1076314048d33195370e` |
| Staging #243 | `92bedae83ec41b0f54e619a55b16504a4b8bde12` | `edc45955009495deb253382aec9146dcb20bd08a48d4a20ad5a249ab95e2c265` |

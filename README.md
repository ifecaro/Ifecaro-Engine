# Ifecaro Engine 🚀

A modern web-based interactive story engine built with Rust and Dioxus, featuring comprehensive testing suite, automated deployment tools, and an intuitive command-line interface.

## 📋 Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Quick Start](#quick-start)
- [Development Tools](#development-tools)
- [Interactive Menu](#interactive-menu)
- [Deployment](#deployment)
- [Testing](#testing)
- [Project Structure](#project-structure)
- [Contributing](#contributing)

## 🎯 Overview

Ifecaro Engine is a sophisticated web application for creating and managing interactive stories. Built with:

- **Frontend**: Dioxus (Rust-based web framework)
- **Styling**: Tailwind CSS (compiled via build.rs)
- **Architecture**: PWA-ready with Service Worker support
- **Testing**: Comprehensive test suite with 97+ unit tests
- **Deployment**: Automated Rust-based deployment pipeline with interactive CLI

## ✨ Features

### Core Features
- 📚 Interactive story content management
- 🎮 Dynamic choice system with countdown timers
- 🌐 Multi-language support (i18n)
- 📱 Responsive design with mobile optimization
- ♿ Accessibility-first approach
- 🔄 Real-time state management
- 💾 IndexedDB integration for offline support
- The reading guide opens on your first visit to a story. To see it again, choose **Settings → Replay guide** on the story page.
- 📖 **Advanced Reader Mode with Smart Auto-Expansion**
  - 🎯 Automatic random choice selection
  - 🔄 Continuous story path expansion until completion
  - 🚫 Infinite loop prevention with visited tracking
  - 📊 Statistical choice distribution validation
  - 🌐 Multi-language story path consistency
- 📝 **Dashboard page with comprehensive content management**
- 🔧 **Advanced paragraph editing and chapter management**
- ⚡ **Multi-language content creation and validation**
- 🎯 **Real-time form validation with dynamic button states**
- 🌍 **Comprehensive language switching in edit mode**

### Development Features
- 🦀 **Rust-powered deployment tools with interactive menu**
- 🖥️ **Beautiful, user-friendly command-line interface**
- 🧪 Comprehensive testing (25+ reader mode tests, 182+ unit tests, 28+ integration tests, 25+ performance tests)
- 🎨 Automated Tailwind CSS compilation
- 🐳 Docker-based development environment
- 📦 PWA resource bundling
- 🚀 Automated remote deployment with SSH
- 🎯 **Complete Dashboard testing suite with 59 specialized tests**
- 🔍 **Advanced UI/content language switching test coverage**
- ⚡ **Form validation and button state management testing**
- 📖 **Reader Mode testing with 20 unit tests + 6 integration tests**

## 🚀 Quick Start

### Prerequisites

- Docker and Docker Compose
- Git

### Using Docker (Recommended)

1. Start the development environment:
```bash
docker compose up -d
```

2. Launch the interactive deployment menu:
```bash
docker compose exec app cargo run --bin deploy
```

This will show you a beautiful, easy-to-use menu:

```
🚀 Ifecaro Engine Deployment Tool
================================================

Please select an operation:

  1.  📋 Quick Check (cargo check)
  2.  🧪 Run Test Suite
  3.  🏗  Build Project
  4.  🧹 Clean Build Files
  5.  ⚡ Development Mode (check + quick test)
  6.  🎯 Production Mode (complete one-click deployment)
  7.  🌐 Remote VPS Deploy (GHCR pull + docker compose up)
  0.  ❌ Exit

Please enter option (0-7):
```

3. Or use direct commands for automation:
```bash
# Test commands (using Rust test runner)
cargo run --bin test-runner full      # Complete test suite
cargo run --bin test-runner quick     # Quick tests (compile + basic UI + API mock)
cargo run --bin test-runner internal  # Container-optimized testing
cargo run --bin test-runner category compile  # Specific test category
cargo run --bin test-runner benchmark # Performance benchmarks
cargo run --bin test-runner report    # Generate test report

# Deployment commands (using Rust deployment tool)
cargo run --bin deploy check      # Quick check (cargo check)
cargo run --bin deploy test full  # Run complete test suite
cargo run --bin deploy build      # Build project
cargo run --bin deploy deploy     # Full deployment pipeline
cargo run --bin deploy dev        # Development mode (check + quick test)
cargo run --bin deploy prod       # Production mode (full test + build + deploy)
cargo run --manifest-path tools/deploy-remote/Cargo.toml --release -- staging     # Standalone remote deploy (staging)
cargo run --manifest-path tools/deploy-remote/Cargo.toml --release -- production  # Standalone remote deploy (production)
cargo run --bin deploy remote staging     # Wrapper: delegates to standalone remote deploy (staging)
cargo run --bin deploy remote production  # Wrapper: delegates to standalone remote deploy (production)
```

## 🛠️ Development Tools

### Rust Deployment CLI

The project includes a powerful Rust-based CLI tool for managing development workflows with both interactive and command-line modes:

```bash
# Interactive mode - Beautiful menu interface
docker compose exec app cargo run --bin deploy

# Command-line mode - Direct automation
docker compose exec app cargo run --bin deploy <command>
```

#### Available Commands

| Command | Description | Execution Details | Use Case | Duration |
|---------|-------------|-------------------|----------|----------|
| `check` | Quick cargo check | Compilation verification only | Quick syntax check | ~5s |
| `test` | Run test suite with submenu | Interactive test mode selection | Test-specific scenarios | 15s-60s |
| `build` | Build Rust + Dioxus project | cargo build + dx build | Build verification | ~90s |
| `clean` | Clean build artifacts | Remove target/ and dx/ directories | Cleanup, fresh start | ~5s |
| `dev` | Development mode | check + quick test | **Daily development** | ~20s |
| `prod` | Production mode | full test + build + deploy + remote | **Production deployment** | ~90s |
| `remote staging` | Remote VPS staging deploy (wrapper) | run standalone `tools/deploy-remote` binary for staging | **Deploy GHCR staging image** | ~10-30s |
| `remote production` | Remote VPS production deploy (wrapper) | run standalone `tools/deploy-remote` binary for production | **Deploy GHCR production image** | ~10-30s |

#### Menu Options Detailed Comparison

| Option | Name | Execution Flow | Steps | Output | Best For |
|--------|------|----------------|-------|---------|----------|
| **1** | 📋 Quick Check | `cargo check` | 1. Compilation check | ✅ Syntax verification | Quick verification |
| **2** | 🧪 Run Test Suite | Opens test submenu | 1. Test mode selection<br>2. Test execution | ✅ Test results | Specific testing needs |
| **3** | 🏗 Build Project | `build()` | 1. Rust release build<br>2. Dioxus web build | ✅ Built artifacts | Build verification |
| **4** | 🧹 Clean Build Files | `clean()` | 1. Remove target/<br>2. Remove dx/ | ✅ Clean workspace | Fresh start, disk space |
| **5** | ⚡ Development Mode | `check() + test(quick)` | 1. Cargo check<br>2. Quick test suite | ✅ Development ready | **Daily development** |
| **6** | 🎯 Production Mode | `deploy()` | 1. Full test suite<br>2. Rust + Dioxus build<br>3. PWA bundling<br>4. Deploy package<br>5. Remote upload<br>6. Service restart | ✅ Production deployed | **Production deployment** |
| **7** | 🌐 Remote Deploy Staging | `run_remote_deploy_binary(staging)` | 1. Run standalone deploy binary (staging)<br>2. GHCR image pull<br>3. docker compose up -d | ✅ Staging services running | **Fast staging refresh** |
| **8** | 🌐 Remote Deploy Production | `run_remote_deploy_binary(production)` | 1. Run standalone deploy binary (production)<br>2. GHCR image pull<br>3. docker compose up -d | ✅ Production services running | **Fast production refresh** |

#### Performance Comparison

| Mode | Time | Test Coverage | Build | Deploy | SSH Upload | Remote Restart |
|------|------|---------------|-------|--------|------------|----------------|
| **Quick Check** | ~5s | ❌ None | ❌ No | ❌ No | ❌ No | ❌ No |
| **Test Suite** | 15-60s | ✅ Configurable | ❌ No | ❌ No | ❌ No | ❌ No |
| **Build** | ~90s | ❌ None | ✅ Yes | ❌ No | ❌ No | ❌ No |
| **Clean** | ~5s | ❌ None | ❌ Removes | ❌ No | ❌ No | ❌ No |
| **Development** | ~20s | ✅ Quick tests | ❌ No | ❌ No | ❌ No | ❌ No |
| **Production** | ~90s | ✅ Full tests | ✅ Yes | ✅ Yes | ✅ Yes | ✅ Yes |

#### Recommended Workflows

##### 🔄 Daily Development Workflow
```bash
# Start development environment
docker compose up -d

# Launch interactive menu
docker compose exec app cargo run --bin deploy

# Select option 5: ⚡ Development Mode (check + quick test)
# This runs: cargo check + quick test suite (~20s)
```

##### 🚀 Production Deployment Workflow
```bash
# For production deployment
docker compose exec app cargo run --bin deploy

# Select option 6: 🎯 Production Mode (complete one-click deployment)
# This runs: Full test → Build → Package → Upload → Restart (~90s)
```

##### 🐛 Debugging Workflow
```bash
# For testing specific issues
docker compose exec app cargo run --bin deploy

# Select option 2: 🧪 Run Test Suite
# Then choose specific test category (Full/Quick/Internal)
```

##### 🧹 Maintenance Workflow
```bash
# Clean up before fresh start
docker compose exec app cargo run --bin deploy

# Select option 4: 🧹 Clean Build Files
# Then run development or production mode
```

#### Command Line Automation

For automated scripts and CI/CD:

```bash
# Direct command execution (no interactive menu)
docker compose exec app cargo run --bin deploy dev    # Development check
docker compose exec app cargo run --bin deploy prod   # Production deployment
docker compose exec app cargo run --bin deploy check  # Quick verification
docker compose exec app cargo run --bin deploy clean  # Cleanup
```

## 🖥️ Interactive Menu

### Main Menu Features

- **🎨 Beautiful Visual Design**: Clean, colorful interface with emoji icons
- **📝 Clear Options**: Numbered menu items with descriptive text
- **🔄 Easy Navigation**: Simple number input system
- **⚡ Quick Actions**: Direct access to common development tasks
- **🛡️ Error Handling**: Invalid input protection and user feedback

### Test Submenu

When selecting "Run Test Suite" (option 2), you get a specialized test menu:

```
🧪 Test Suite Menu
================================================

Please select test mode:

  1.  🎯 Complete Test Suite (all tests)
  2.  ⚡ Quick Test (compile + basic tests)
  3.  🐳 Container Optimized Test
  0.  ↩️ Return to Main Menu

Please enter option (0-3):
```

#### Test Mode Comparison

| Mode | Description | Test Coverage | Duration | Use Case |
|------|-------------|---------------|----------|----------|
| **Complete Test Suite** | All 97+ tests | Unit + Integration + E2E | ~60s | Full verification |
| **Quick Test** | Essential tests only | Basic UI + API mock | ~15s | Quick verification |
| **Container Optimized Test** | Docker optimized | Full suite optimized | ~45s | Container environment |

#### 🚀 Efficiency Optimization

The menu has been optimized to eliminate redundant operations:

**Previous Issue:**
- "Complete Deployment Process" and "Production Mode" performed duplicate operations
- Tests were run twice, builds were executed twice
- Total time: ~180 seconds with redundancy

**Current Optimization:**
- Single **🎯 Production Mode** provides optimized one-click deployment
- No duplicate test or build steps
- Total time: ~90 seconds (50% improvement)

**Why Each Option Matters:**
- **Options 1-4**: Individual operations for specific needs
- **Option 5 (Development)**: Fast daily workflow (check + quick test)
- **Option 6 (Production)**: Complete optimized deployment pipeline

### Menu Benefits

- **👨‍💻 Developer-Friendly**: No need to remember complex commands
- **🚀 Faster Workflow**: Quick access to common operations
- **📱 Consistent UX**: Same interface across all development tasks
- **🎯 Reduced Errors**: Guided menu prevents command typos
- **📚 Self-Documenting**: Each option clearly explains what it does

#### Examples

```bash
# Interactive development workflow (recommended for new users)
docker compose exec app cargo run --bin deploy
# Then select: 5 (Development mode) - Fast daily workflow

# Interactive production deployment
docker compose exec app cargo run --bin deploy  
# Then select: 6 (Production mode) - Complete one-click deployment

# Interactive testing with options
docker compose exec app cargo run --bin deploy
# Then select: 2 (Test suite) → 2 (Quick test) for fast verification

# Command-line production deployment (for CI/CD)
docker compose exec app cargo run --bin deploy prod

# Quick verification without menu
docker compose exec app cargo run --bin deploy check

# Clean workspace before fresh start
docker compose exec app cargo run --bin deploy clean
```

## 🚀 Deployment

### 手機 Termux 一鍵部署

GitHub Actions 建好 GHCR 映像後，Termux 透過 SSH 讓 VPS 拉取映像並執行 Docker Compose。這個入口適用於已配置 Ifecaro Compose、Nginx、憑證和 PocketBase 的 VPS。VPS 需要 Bash、Docker Compose v2、`curl`、`jq` 和 `flock`，SSH 帳號需要能執行 Docker。

先在 Termux 完成一次設定。

1. 安裝 Git 和 OpenSSH，取得部署腳本。若手機已有專案 checkout，更新到含有 `scripts/deploy-termux.sh` 的版本即可。

   ```bash
   pkg install git openssh
   git clone https://github.com/ifecaro/Ifecaro-Engine.git ~/Ifecaro-Engine
   ```

2. 將手機 SSH **公鑰**加入 VPS 部署帳號的 `authorized_keys`。可使用現有金鑰，或在 Termux 執行 `ssh-keygen -t ed25519 -f ~/.ssh/ifecaro_deploy` 建立一組。依需要在手機的 `~/.ssh/config` 加入 staging、production 或兩者，並填入實際的主機、帳號和金鑰路徑。

   ```sshconfig
   Host ifecaro-staging
       HostName vps.example.com
       User deploy
       IdentityFile ~/.ssh/ifecaro_deploy

   Host ifecaro-production
       HostName vps.example.com
       User deploy
       IdentityFile ~/.ssh/ifecaro_deploy
   ```

   首次用 `ssh ifecaro-staging true` 或 `ssh ifecaro-production true` 連線時，先跟 VPS 控制台核對主機金鑰指紋。從 Termux 終端部署時，可以依提示輸入 SSH 密碼或私鑰密碼。若私鑰有密碼，也可先用 `eval "$(ssh-agent -s)"` 和 `ssh-add ~/.ssh/ifecaro_deploy` 解鎖當前工作階段。

往後每次部署只需在 Termux 執行一條指令。

```bash
bash ~/Ifecaro-Engine/scripts/deploy-termux.sh staging
bash ~/Ifecaro-Engine/scripts/deploy-termux.sh production
```

既有部署會從 VPS 上的 `nginx-staging` 或 `ifecaro-production` 專案的 `nginx` 自動取得 Compose 目錄和設定檔。首次部署的預設目錄是 SSH 帳號家目錄下的 `ifecaro-staging` 或 `ifecaro`，並使用 `docker-compose.staging.yml` 或 `docker-compose.production.yml`。如需自訂，可在 Termux 的 `~/.config/ifecaro/deploy.sh` 設定 `STAGING_DEPLOY_PATH`、`DEPLOY_PATH`、`STAGING_DEPLOY_COMPOSE_FILE` 或 `DEPLOY_COMPOSE_FILE`。PocketBase 金鑰及其他 Compose 設定由 VPS 上的 `.env.staging`、`.env.production` 或 `.env` 提供。

預設使用 `ghcr.io/ifecaro/ifecaro-engine` 上的 `latest-staging` 或 `latest`。也可以在環境後指定已發佈的映像標籤（如 `0.15.1-staging`），再加上完整 Git SHA，讓版本不符時在啟動容器前停止。若使用不同的公開網址，可在手機設定檔設定 `STAGING_PUBLIC_URL` 或 `PRODUCTION_PUBLIC_URL`，例如 `https://staging.example.com`。公開網址的路徑若含有 `&`、引號、角括號或反斜線，請使用百分比編碼。

同一儲存庫中以 `main` 或 `master` 為目標的 PR，無論是 Draft 或 Ready for review，每次推送新 commit 或切換草稿狀態，都會在檢查通過後自動發布 staging 映像到 GHCR。Fork PR 和 Dependabot 觸發的建置只執行唯讀檢查。

這些 PR 和主分支共用 `latest-staging`，後續建置可能更新這個標籤。測試特定 PR 時，請從 GitHub Actions 的 **PR build** 摘要複製部署指令。指令會指定 `pr-<PR 編號>-<完整 SHA>-staging` 並核對該 commit。建置完成後仍需手動部署。

公開的 Ifecaro 或 PocketBase GHCR 映像若遇到授權拒絕，腳本會在同一個 Docker daemon 上以暫存設定匿名重試。

腳本會列出容器狀態，比對映像、Nginx 和公開 `version.json` 的 commit，並檢查 PocketBase `/db/api/health`、JavaScript 和入口 WASM 的回應。Staging 和使用自訂公開網址的 production 會依公開網址設定資源路徑、瀏覽器路由和同網域的 `/db/api`，支援共用網域的 `/staging` 和獨立網域的根目錄。自訂公開網址需要用支援執行期部署設定的版本重新建置映像。若容器已啟動但公開檢查失敗，指令會回傳錯誤。

如果既有 VPS 的 staging Nginx 掛載了正式站的設定，出現 `/staging/version.json` 轉址到 `/version.json`，可以從 Termux 執行一次 `bash ~/Ifecaro-Engine/scripts/repair-staging-nginx.sh`。腳本會讀取 `nginx-staging` 的實際 Compose 專案名，確認埠與掛載，用既有憑證測試 staging 專用設定，再只重建 staging Nginx。後續部署會自動沿用同一個專案和產生的 staging Compose override。

要從 Android 桌面點一下部署，請從與 Termux 相同的來源安裝 Termux:Widget，再為想使用的環境在 Termux 執行一次下列設定。腳本會為各環境的捷徑建立獨立 Ed25519 金鑰，存放在 Termux 私有目錄，並使用你既有的 SSH 登入方式將公鑰加入 VPS。安裝公鑰時依提示輸入 VPS 密碼，後續捷徑使用各自的免解鎖金鑰登入。

```bash
bash ~/Ifecaro-Engine/scripts/setup-termux-widget.sh staging
bash ~/Ifecaro-Engine/scripts/setup-termux-widget.sh production
```

兩個環境位於同一台 VPS 且使用相同 SSH 帳號時，也可以用 `SSH_PROFILE=ifecaro-staging bash ~/Ifecaro-Engine/scripts/setup-termux-widget.sh production` 沿用現有的 SSH 別名設定 production 捷徑。

完成後，在 Android 桌面長按空白處，加入或重新整理 Termux:Widget 小工具。點 `ifecaro-staging` 或 `ifecaro-production` 就會開啟 Termux 執行對應環境的部署並顯示結果。

### Configuration

Create a `.env` file with deployment configuration:

```env
# Server connection settings
DEPLOY_USER=your-username        # Your SSH username on the server
DEPLOY_HOST=your-server-ip       # Server IP address or domain name
DEPLOY_PATH=/home/your-username/ifecaro  # Deployment directory on server
# Optional: omit SSH_KEY_* to use your SSH config, default identities, or ssh-agent
# SSH_KEY_PATH=/home/your-local-username/.ssh  # SSH key directory (used with SSH_KEY_NAME)
# SSH_KEY_NAME=id_ed25519                    # SSH key filename in SSH_KEY_PATH (defaults to id_rsa if SSH_KEY_PATH is set)
# SSH_KEY_FILE=/home/your-local-username/.ssh/id_ed25519  # Full key path (overrides path + name)

# Example:
# DEPLOY_USER=developer
# DEPLOY_HOST=192.168.1.100
# DEPLOY_PATH=/home/developer/ifecaro
# SSH_KEY_PATH=/home/user/.ssh
# SSH_KEY_NAME=id_ed25519
# SSH_KEY_FILE=/home/user/.ssh/id_ed25519
# DEPLOY_COMPOSE_FILE=docker-compose.deploy.yml
# STAGING_API_URL=https://ifecaro.com/staging/db/api
# PRODUCTION_API_URL=https://ifecaro.com/db/api
```

Note: Make sure to:
1. Replace `your-username` with your actual server username
2. Replace `your-server-ip` with your server's IP address
3. Replace `your-local-username` with your local machine username
4. If needed, set `SSH_KEY_NAME` (for example `id_ed25519`) or `SSH_KEY_FILE` (full path); otherwise the remote deploy tool omits `ssh -i` and lets OpenSSH use your `~/.ssh/config`, default identity files, or active `ssh-agent`
5. Ensure the deployment path exists on the server
6. Verify SSH key permissions (600 for private key, 644 for public key)
7. Place `docker-compose.deploy.yml` in `DEPLOY_PATH` (or set `DEPLOY_COMPOSE_FILE` to match)

### Staging mode (fast one-click) 必填變數

`cargo run --bin deploy deploy`（選單 option 6: **Staging mode**）現在採用**嚴格隔離**：

- 只會讀取 `STAGING_DEPLOY_USER` / `STAGING_DEPLOY_HOST` / `STAGING_DEPLOY_PATH`
- **不會** fallback 到 `DEPLOY_USER` / `DEPLOY_HOST` / `DEPLOY_PATH`

請在 `.env` 內同時設定三個值：

```env
# Staging upload target (required for `deploy` / option 6)
STAGING_DEPLOY_USER=staging-user
STAGING_DEPLOY_HOST=staging.example.com
STAGING_DEPLOY_PATH=/home/staging-user/ifecaro-staging
```

如果你在 `~/.ssh/config` 已定義 profile，也可以改用：

```env
# Use SSH config profile (Host alias)
STAGING_SSH_PROFILE=ifecaro-staging
STAGING_DEPLOY_PATH=/home/staging-user/ifecaro-staging
```

> 使用 `STAGING_SSH_PROFILE` 時，`STAGING_DEPLOY_USER` / `STAGING_DEPLOY_HOST` 可省略。
> 如果該 profile 已透過 `IdentityFile` 或 `ssh-agent` 設定金鑰，通常也不需要設定 `SSH_KEY_FILE` / `SSH_KEY_PATH` / `SSH_KEY_NAME`；deploy-remote 只有在這些變數明確設定時才會加入 `ssh -i`。

建議同時保留 production 目標（供 production / dev 流程使用）：

```env
# Production upload target
DEPLOY_USER=prod-user
DEPLOY_HOST=prod.example.com
DEPLOY_PATH=/home/prod-user/ifecaro
```

Production 也支援 SSH profile：

```env
SSH_PROFILE=ifecaro-prod
DEPLOY_PATH=/home/prod-user/ifecaro
```

若 `STAGING_DEPLOY_*` 任一缺少，staging 部署會直接失敗並提示錯誤，避免誤部署到 production。

### Staging 部署完成驗證（必要）

CLI 顯示上傳成功、或遠端命令有正常返回，**不代表 staging 已完成可用部署**。部署完成必須再確認容器是否真的啟動且服務正常。

部署後請至少執行以下人工檢查：

```bash
docker compose -f <compose-file> ps
docker logs <staging-container> --tail=100
```

若你的 staging/production 使用同一台主機並以 path（例如 `/staging`）區隔，請務必先 `cd` 到 `STAGING_DEPLOY_PATH`，再執行上述 `docker compose` 指令，避免誤查到 production 專案：

```bash
cd <STAGING_DEPLOY_PATH>
docker compose -f <compose-file> ps
docker logs <staging-container> --tail=100
```

### 取得 VPS 的 SSH Key（建議流程）

以下流程避免包含任何敏感資訊，僅提供一般做法：

1. 在本機產生一組 SSH 金鑰（若已存在可略過）：
   ```bash
   ssh-keygen -t ed25519 -C "your-email"
   ```
2. 將 **公開金鑰**（如 `~/.ssh/id_ed25519.pub`）加入 VPS：
   - 透過雲端主機提供的控制台／Web 介面上傳公鑰，或
   - 使用 VPS 的緊急／主控台登入，將公鑰加入 `~/.ssh/authorized_keys`
3. 確認 `~/.ssh` 權限與檔案權限正確：
   ```bash
   chmod 700 ~/.ssh
   chmod 600 ~/.ssh/authorized_keys
   ```
4. 在本機用以下方式測試連線：
   ```bash
   ssh -i ~/.ssh/id_ed25519 your-username@your-server-ip
   ```

> 提醒：請勿將私鑰（例如 `id_ed25519`）分享或提交到版本控制。

### Remote Compose File (GHCR Deploy)

The standalone remote deploy program (`tools/deploy-remote`) runs `docker compose -f <file> pull` and `up -d` on the server.
`cargo run --bin deploy remote staging` and `cargo run --bin deploy remote production` now act as wrappers that forward execution to this standalone program, reducing dependency loading and startup overhead for remote-only deployment.

> ✅ **Production is GHCR `/dist` flow only**  
> Production remote deploy must use `docker-compose.production.yml` (or `DEPLOY_COMPOSE_FILE` pointing to an equivalent file) with frontend command:  
> `rm -rf /shared/* && cp -r /dist/. /shared`  
> and **must not** mount `./frontend:/frontend:ro`.

> ✅ **Staging also uses GHCR `/dist` flow**  
> `docker-compose.staging.yml` now follows the same GHCR image + `/dist` copy pattern as production (with staging tag/defaults).
Create a deployment-specific compose file at `DEPLOY_PATH`, for example:

```yaml
services:
  pocketbase:
    image: ghcr.io/muchobien/pocketbase:latest
    environment:
      ENCRYPTION: ${PB_ENCRYPTION_KEY}
    ports:
      - "8090:8090"
    volumes:
      - ./data:/pb_data
      - ./public:/pb_public
      - ./hooks:/pb_hooks

  nginx:
    image: ${FRONTEND_IMAGE:-ghcr.io/muchobien/ifecaro-engine:${GHCR_TAG:-latest}}
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./certs:/etc/nginx/certs:ro
      - ./nginx/mime.types:/etc/nginx/mime.types:ro
      - ${NGINX_CONF_PATH:-./nginx/conf.d}:/etc/nginx/conf.d:ro
```

Set `PB_ENCRYPTION_KEY` in the server-side env file (`.env.staging` or `.env.production`), and optionally set `NGINX_CONF_PATH` / `FRONTEND_IMAGE` to control the nginx config mount and the prebuilt frontend image tag. For staging, `NGINX_CONF_PATH` must point to the server-block file (default `./nginx/conf.d/staging/default.conf`); for production, it points to the config directory (default `./nginx/conf.d`).
The frontend image is meant to be built in CI and pushed to GHCR, so VPS nodes only need to pull the image and start the containers (no local frontend build or dist mount required).
The remote deploy binary now requires an explicit target argument (`staging` or `production`). Staging deploys use staging container names (`nginx-staging` / `pocketbase-staging`), production deploys use production container names (`nginx` / `pocketbase`).
For path-based ingress deployments, remote staging deploys now default `NGINX_CONF_PATH` to the single file `./nginx/conf.d/staging/default.conf`, while production keeps the directory `./nginx/conf.d`. Mounting the staging server block as a file makes Docker fail fast if the file is missing instead of starting `nginx-staging` with an empty `/etc/nginx/conf.d` directory and no port-80 listener.
To avoid port collisions when staging and production run on the same host, staging and production should use different compose project names (`-p`) and different frontend volumes:
- Production: `ifecaro-production` + `frontend_assets_production`
- Staging: `ifecaro-staging` + `frontend_assets_staging`

> ❌ **禁止混搭（Do not mix）**  
> GHCR frontend image + `/frontend` copy command is an invalid combination and now blocked by deploy preflight.
For production deployment, set `NGINX_HTTP_HOST_PORT=80`, `NGINX_HTTPS_HOST_PORT=443`, and `POCKETBASE_HOST_PORT=8090` in the server `.env`.
When keeping a single public domain (`https://ifecaro.com`) with a path-based staging URL (`/staging`), the production nginx acts as ingress and reverse-proxies `/staging/*` to staging frontend (`18080`) and `/staging/db/*` to staging PocketBase (`18090`).
The nginx service includes `host.docker.internal:host-gateway` so this forwarding works even when production and staging are started as different compose projects.
The deploy compose now mounts `./nginx/mime.types` into `/etc/nginx/mime.types`, so staging and production both use the same MIME mapping (including WASM as `application/wasm`).


**Production nginx.conf template and VPS sync**

This repository now includes a root-level `nginx.conf` template for production ingress (`./nginx.conf`) and an explicit `./nginx/mime.types` file (including `application/wasm wasm`) for consistent content types.
If your VPS production container bind-mounts `/etc/nginx/nginx.conf` and `/etc/nginx/mime.types` directly (as in your current setup), copy these files to the deploy path before restarting nginx:

```bash
# From local repo to VPS deploy directory
scp ./nginx.conf <DEPLOY_USER>@<DEPLOY_HOST>:<DEPLOY_PATH>/nginx/nginx.conf
scp ./nginx/mime.types <DEPLOY_USER>@<DEPLOY_HOST>:<DEPLOY_PATH>/nginx/mime.types

# If needed, also sync the path-based staging/proxy server blocks
scp ./nginx/conf.d/default.conf <DEPLOY_USER>@<DEPLOY_HOST>:<DEPLOY_PATH>/nginx/conf.d/default.conf
```

Then reload/recreate nginx on the VPS so the new config is actually applied:

```bash
ssh <DEPLOY_USER>@<DEPLOY_HOST> "cd <DEPLOY_PATH> && docker compose -f docker-compose.deploy.yml up -d nginx"
# or
ssh <DEPLOY_USER>@<DEPLOY_HOST> "docker exec nginx nginx -s reload"
```

You can verify the active config with:

```bash
ssh <DEPLOY_USER>@<DEPLOY_HOST> "docker exec nginx sh -lc 'nginx -T | sed -n \"1,260p\"'"
```

**GHCR tag versioning rules**

- `GHCR_TAG` **must stay in sync** with the version in `Cargo.toml` under `[package] version`.
- If you add a prefix (e.g. `v<version>` or any other prefix), keep the same underlying version from `Cargo.toml` and include the prefix in `GHCR_TAG`.
  - Example with `v` prefix: `GHCR_TAG=v{version}` (matches `Cargo.toml` version `{version}`).
- The deploy tool can generate tags from `GHCR_TAG_FORMAT` (e.g. `v{version}`) when `GHCR_TAG` is not set, using the build-time `CARGO_PKG_VERSION`.
- CI now builds **two frontend image variants** with public mounts in the generated HTML:
  - staging: `ghcr.io/.../ifecaro-engine:latest-staging` (default mount `/staging`)
  - production: `ghcr.io/.../ifecaro-engine:latest` (default root mount)



The router and PocketBase client share the public mount from `<meta name="ifecaro-base-path">`. Deployed clients use the page origin plus the mount and `/db/api`. Compile-time API overrides apply only to native clients and unmounted development builds. For a separate staging host at its root, set `STAGING_PUBLIC_URL` in Termux and keep `scripts/configure-frontend.sh` beside the launcher. The generated empty mount explicitly selects that host's root. A staging build on the production root or with a mismatched mount stops before loading data.

To test an isolated web build, run `VITE_APP_ENV=staging dx build --locked --platform web --bin ifecaro --base-path staging`, then `python tests/frontend_mount.py target/dx/ifecaro/debug/web/public staging` with Playwright and Chromium installed. For production, change both environment arguments to `production` and omit `--base-path staging`. The test intercepts all browser requests and serves local files and synthetic records.

### Standalone Remote Deploy Binary

For fastest startup and minimal dependency loading, use the dedicated binary:

```bash
cargo run --manifest-path tools/deploy-remote/Cargo.toml --release -- staging
# or
cargo run --manifest-path tools/deploy-remote/Cargo.toml --release -- production
```

It intentionally uses only Rust standard library (no clap/anyhow/dotenv/colored), and supports the same environment variables:
`DEPLOY_USER`, `DEPLOY_HOST`, `DEPLOY_PATH`, `SSH_KEY_FILE`, `SSH_KEY_PATH`, `SSH_KEY_NAME`, optional `DEPLOY_COMPOSE_FILE`, `DEPLOY_ENV_FILE`, `GHCR_TAG`, `GHCR_TAG_FORMAT`,
`STAGING_API_URL`, `PRODUCTION_API_URL`, `FRONTEND_IMAGE`, `NGINX_CONTAINER_NAME`, `POCKETBASE_CONTAINER_NAME`.
By default it loads `.env.staging` for `staging` and `.env.production` for `production`, so the two environments remain isolated.

### Staging vs Production Boundary Definition

| Layer | Staging | Production |
|------|---------|------------|
| Frontend URL | `https://ifecaro.com/staging` | `https://ifecaro.com/` |
| Frontend build env | `VITE_APP_ENV=staging` | `VITE_APP_ENV=production` |
| Frontend API base | Same origin, `/staging/db/api` | Same origin, `/db/api` |
| Visible environment marker | `ENV=staging` shown in app footer | `ENV=production` shown in app footer |
| PocketBase / API endpoint | `https://ifecaro.com/staging/db/api` (or `STAGING_API_URL`) | `https://ifecaro.com/db/api` (or `PRODUCTION_API_URL`) |
| Database / data volume | Staging PocketBase container + staging volume/data directory | Production PocketBase container + production volume/data directory |
| Container names | `frontend-staging`, `nginx-staging`, `pocketbase-staging` | `frontend`, `nginx`, `pocketbase` |
| Exposed host ports (default) | `18080`, `18443`, `18090` | `80`, `443`, `8090` |

This boundary ensures staging can be visually verified (`ENV=staging`) while keeping API/database/container resources isolated from production.

### 如何驗證目前線上版本

部署後可透過版本端點確認前端是否已更新到預期 commit：

```bash
# Production
curl -fsSL https://ifecaro.com/version.json

# Staging
curl -fsSL https://ifecaro.com/staging/version.json
```

### 部署後三層驗證（Production）

每次 production 部署後，請依序確認：

```bash
# 1) Image 層：確認 image 內含 /dist/version.json
docker run --rm --entrypoint cat ghcr.io/<owner>/ifecaro-engine:<tag> /dist/version.json

# 2) Shared volume 層：確認 compose volume 已寫入 version.json
docker run --rm -v ifecaro-production_frontend_assets_production:/shared --entrypoint cat alpine:3.20 /shared/version.json

# 3) Nginx 層：確認 nginx 服務目錄可讀到 version.json
docker compose -p ifecaro-production -f docker-compose.production.yml exec -T nginx cat /usr/share/nginx/html/version.json

# 4) 外網層：確認正式站 version endpoint
curl -fsSL https://ifecaro.com/version.json
```

回傳 JSON 至少包含：

- `git_sha`: 前端映像建立時寫入的 commit SHA
- `build_time`: 映像建立時間（UTC）
- `app_version`: `Cargo.toml` 的版本號

如果要自動比對（例如在 CI/部署腳本），可用：

```bash
EXPECTED_SHA=<your_commit_sha>
curl -fsSL https://ifecaro.com/staging/version.json   | jq -e --arg sha "$EXPECTED_SHA" '.git_sha == $sha'
```

當 `.git_sha` 與預期 SHA 不一致時，指令會以非 0 退出碼失敗。

### Deployment Pipeline

The automated deployment process includes:

1. **Testing Phase**
   - ✅ Compilation checks
   - ✅ 97+ unit tests
   - ✅ Integration tests
   - ✅ API mock tests

2. **Build Phase**
   - 🏗️ Rust release build
   - 🎯 Dioxus web compilation
   - 🎨 Tailwind CSS processing
   - 📦 PWA resource bundling

3. **Deployment Phase**
   - 📤 Secure SCP upload
   - 📁 Remote extraction to `frontend/` directory
   - 🔄 Docker service restart
   - ✅ Deployment verification

### Manual Deployment

```bash
# Full production deployment
docker compose exec app cargo run --bin deploy prod

# Deploy only (skip tests/build)
docker compose exec app cargo run --bin deploy deploy
```

## 🧪 Testing

### Test Architecture

The comprehensive test suite consists of **208+ tests total** covering everything from basic UI components to complex API integrations, dashboard functionality, reader mode auto-expansion, and performance optimizations:

```
src/
├── components/
│   ├── story_content_tests.rs              # Basic UI Tests (27 tests)
│   ├── story_content_advanced_tests.rs     # Advanced Feature Tests (28 tests)
│   └── story_content_api_integration_tests.rs # API Integration Tests (1 test)
├── pages/
│   ├── story_tests.rs                       # Story Logic Tests (16 tests)
│   └── dashboard_tests.rs                   # Dashboard Tests (31 tests)
├── services/
│   └── api_tests.rs                         # API Mock Tests (0 tests)

tests/
├── integration_tests.rs                    # Core Integration Tests (4 tests)
├── main_code_usage_example.rs             # Code Usage Examples (6 tests)
├── story_flow_tests.rs                    # Story Flow Tests (4 tests)
├── reader_mode_tests.rs                   # Reader Mode Unit Tests (10 tests) ✨ NEW
├── reader_mode_integration_tests.rs       # Reader Mode Integration Tests (6 tests) ✨ NEW
├── dashboard_tests.rs                      # Dashboard Unit Tests (31 tests)
├── dashboard_interaction_tests.rs          # Dashboard Interaction Tests (17 tests)
└── dashboard_benchmark_tests.rs           # Dashboard Performance Tests (11 tests)
```

### Test Coverage Summary

#### Functional Coverage
- ✅ **Basic UI Rendering**: Text display, choice lists, chapter titles (story_content_tests.rs)
- ✅ **Interactive Features**: Choice enable/disable, countdown timers, keyboard navigation (story_content_advanced_tests.rs)  
- ✅ **Responsive Design**: Multiple screen sizes, dark mode support (story_content_tests.rs)
- ✅ **Accessibility Features**: Semantic tags, focus management, WCAG compliance (story_content_tests.rs)
- ✅ **Data Processing**: JSON serialization, multilingual support (story_tests.rs + story_content_advanced_tests.rs)
- ✅ **API Integration**: Mock testing, error handling, data flow (story_content_api_integration_tests.rs + api_tests.rs)
- ✅ **Reader Mode Auto-Expansion**: Random choice selection, story path continuation, loop prevention (reader_mode_tests.rs + reader_mode_integration_tests.rs) ✨ **NEW**
- ✅ **Dashboard Management**: Content creation, editing, validation, multi-language support (dashboard_tests.rs)
- ✅ **Dashboard Interactions**: User workflows, form validation, state management, comprehensive language switching (dashboard_interaction_tests.rs)
- ✅ **Dashboard Performance**: Large dataset handling, concurrent operations, stress testing (dashboard_benchmark_tests.rs)
- ✅ **Advanced Form Features**: Real-time validation, dynamic button states, comprehensive language switching (dashboard_interaction_tests.rs)
- ✅ **Edge Cases**: Empty data, extremely long content, special characters (story_content_tests.rs + dashboard_tests.rs)
- ✅ **Performance Testing**: Large dataset rendering, memory optimization (story_content_tests.rs + dashboard_benchmark_tests.rs)
- ✅ **Regression Testing**: Protection against known issues (story_content_tests.rs + dashboard_tests.rs)
- ✅ **Core Business Logic**: Paragraph merging, countdown timers, reader mode (story_tests.rs)
- ✅ **End-to-End Flows**: Complete user journeys and integration scenarios (tests/ directory)

#### Complete Test Coverage Mapping

**1. Story Content UI Component Layer (56 tests)**
- **Visual Rendering Tests**: HTML structure, CSS classes, responsive design
- **User Interaction Tests**: Click events, keyboard navigation, state changes  
- **Accessibility Tests**: WCAG compliance, screen reader support, focus management
- **Performance Tests**: Large datasets, complex UI structures, rendering optimization
- **Edge Case Tests**: Unicode, emoji, special characters, extremely long content
- **Integration Tests**: Component props, event handling, state synchronization

**2. Dashboard Management Layer (59 tests)**
- **Unit Tests**: Data structures, language state, chapter state, paragraph state (31 tests)
- **Interaction Tests**: User workflows, form validation, content editing, comprehensive language switching (17 tests)
- **Performance Tests**: Large datasets, concurrent operations, stress testing (11 tests)
- **Component Tests**: Rendering, language switching, state management
- **Integration Tests**: API compatibility, data serialization, accessibility
- **Benchmark Tests**: Memory usage, rapid operations, massive datasets
- **Advanced Features**: Real-time form validation, dynamic button states, comprehensive UI/content language switching

**3. Story Business Logic Layer (16 tests)**
- **Core Algorithm Tests**: `merge_paragraphs_for_lang` function with all scenarios
- **Data Processing Tests**: Serialization, deserialization, validation  
- **Business Rule Tests**: Reader mode logic, chapter filtering, language processing
- **Integration Tests**: Complete data flow from raw data to processed output
- **Multilingual Tests**: Content processing for Chinese, English, Japanese

**4. API Service Layer (7 tests)**
- **CRUD Operations**: Success and failure scenarios for all API endpoints
- **Data Transformation**: API response processing and error handling
- **Mock Integration**: Realistic API simulation and edge case testing

**5. Integration & System Tests (20 tests)**
- **Context Integration**: Settings, story state, keyboard state management
- **Cross-Component Flow**: Complete user journey testing
- **Main Code Usage**: Direct testing of exported functions and components  
- **Story Flow Tests**: Reader mode vs normal mode, multi-chapter scenarios

**6. Reader Mode Expansion Tests (16 tests) ✨ NEW**
- **Unit Tests**: Paragraph merging logic, language filtering, random choice simulation (10 tests)
- **Integration Tests**: Story network expansion, multiple ending paths, loop prevention (6 tests)
- **Performance Tests**: Large story path handling, statistical distribution validation
- **Edge Case Tests**: Empty choice targets, single paragraphs, complex choice structures

#### Test Distribution Strategy

| Layer | Purpose | File Location | Test Count | Coverage Focus |
|-------|---------|---------------|------------|----------------|
| **UI Component** | Visual & Interactive | `story_content_*_tests.rs` | 56 | User interface, events, styling |
| **Dashboard Management** | Content Management | `dashboard_*_tests.rs` | 59 | Content creation, editing, validation, language switching |
| **Business Logic** | Core Algorithms | `story_tests.rs` | 16 | Data processing, business rules |
| **API Service** | Data Layer | `api_tests.rs` | 7 | External integrations, mocking |
| **System Integration** | End-to-End | `tests/` directory | 20 | Complete workflows, contexts |
| **Reader Mode** | Auto-Expansion | `reader_mode_*_tests.rs` | 16 | Story auto-expansion, random selection, loop prevention |
| **Total Coverage** | **Complete Application** | **All test files** | **208** | **100% functional coverage** |

### Dashboard Test Suite Details

The Dashboard component has its own comprehensive testing suite with 83 tests covering all aspects of content management:

#### Dashboard Unit Tests (31 tests)
- **Data Structure Tests**: Language state, chapter state, paragraph state
- **Component Tests**: Dashboard rendering, language switching
- **Integration Tests**: State management, localization, API compatibility
- **Form Validation Tests**: Content validation, error handling, real-time validation
- **Accessibility Tests**: Screen reader support, keyboard navigation
- **Performance Tests**: Large dataset handling, memory usage
- **Serialization Tests**: JSON processing, data integrity
- **UI State Tests**: Form state management, edit mode transitions
- **Button State Tests**: Dynamic submit button enable/disable logic

#### Dashboard Interaction Tests (17 tests)
- **User Workflow Tests**: Complete editing workflows, language switching
- **Form Validation Tests**: Real-time validation, error handling
- **Multi-language Tests**: Content switching, UI language independence
- **Edit Mode Tests**: Comprehensive language switching with content updates
- **Choice Management Tests**: Dynamic choice creation and validation
- **Edge Case Tests**: Error handling, invalid data, circular references

#### Dashboard UI Tests (24 tests) ✨ **New**
- **UI Rendering Tests**: Basic structure, form layout, responsive design
- **Language Tests**: Multi-language rendering, language switching
- **State Tests**: Edit mode layout, form areas, selector grids
- **Accessibility Tests**: Semantic structure, color contrast, responsive accessibility
- **Error State Tests**: Toast notifications, validation structure
- **Performance Tests**: Render performance, multiple language renders
- **Edge Case Tests**: Empty/invalid languages, special characters

#### Dashboard Benchmark Tests (11 tests)
- **Performance Benchmarks**: Large dataset processing, memory optimization
- **Stress Tests**: Concurrent operations, massive data handling
- **Optimization Tests**: Query performance, rendering efficiency

### Performance Improvements
- **Tailwind CSS Compilation**: Optimized to skip during tests
- **Build Cache Management**: Automatic cache clearing
- **Test Execution Speed**: 50-90% faster depending on test type
- **Dashboard Tests**: Optimized for large dataset handling

### Detailed Test Categories

| Category | Tests | File | Description |
|----------|-------|------|-------------|
| **Basic UI Tests** | 3 | `story_content_tests.rs` | Core component rendering |
| **Choice System** | 6 | `story_content_tests.rs` | Interactive choice mechanics |
| **Responsive Design** | 3 | `story_content_tests.rs` | Mobile/desktop layouts |
| **Accessibility** | 3 | `story_content_tests.rs` | WCAG compliance, screen readers |
| **Edge Cases** | 6 | `story_content_tests.rs` | Error handling, Unicode, special chars |
| **Integration Style** | 2 | `story_content_tests.rs` | CSS classes, complete UI structure |
| **Performance** | 2 | `story_content_tests.rs` | Large datasets, complex structures |
| **Reader Mode Unit** | 10 | `reader_mode_tests.rs` | Paragraph merging, language filtering, random choice simulation ✨ **NEW** |
| **Reader Mode Integration** | 6 | `reader_mode_integration_tests.rs` | Story network expansion, loop prevention, performance ✨ **NEW** |

### Reader Mode Test Suite Details ✨ **NEW**

The Reader Mode functionality has its own comprehensive testing suite with 16 tests covering all aspects of automatic story expansion:

#### Reader Mode Unit Tests (10 tests)
- **Paragraph Display Tests**: All expanded paragraphs shown in reader mode
- **Mode Comparison Tests**: Reader mode vs normal mode behavior differences  
- **Settings Chapter Tests**: Special handling for settings chapters
- **Language Filtering Tests**: Multi-language content processing
- **Random Selection Tests**: Statistical validation of choice distribution (1000 iterations)
- **Choice Structure Tests**: Complex choice validation and target handling
- **Edge Case Tests**: Empty paragraphs, single paragraphs, no valid choices

#### Reader Mode Integration Tests (6 tests)
- **Story Network Expansion**: Complete story path auto-expansion simulation
- **Multiple Ending Paths**: Testing different story completion scenarios
- **Loop Prevention Tests**: Visited tracking and circular reference prevention
- **Performance Tests**: Large story path handling (50+ paragraphs)
- **Language Consistency Tests**: Multi-language story expansion
- **Empty Choice Handling**: Graceful handling of paragraphs with no targets

#### Key Testing Achievements
- **Random Choice Validation**: 1000-iteration statistical testing ensuring proper distribution
- **Story Network Simulation**: Complete story graph traversal testing
- **Performance Benchmarking**: Linear story handling up to 50+ paragraphs
- **Edge Case Coverage**: Empty targets, loops, language mismatches, complex structures

### Test Execution Methods

```bash
# Using Rust test runner (recommended) - All options have Tailwind compilation optimization
cargo run --bin test-runner full      # Complete test suite (all 150 tests)
cargo run --bin test-runner quick     # Quick tests (compile + unit + integration)
cargo run --bin test-runner internal  # Container-optimized testing
cargo run --bin test-runner check     # Compile check only
cargo run --bin test-runner category <category>  # Specific test category
cargo run --bin test-runner bench     # Performance benchmark tests
cargo run --bin test-runner report    # Generate test report

# Available categories:
# compile, ui, advanced, mock-api, integration, unit, external, dashboard

# Dashboard-specific testing
cargo run --bin test-runner category dashboard  # All Dashboard tests (53 tests)

# Using deployment tool
cargo run --bin deploy test full      # Run complete test suite
cargo run --bin deploy dev            # Development mode (check + quick test)

# Direct cargo commands
cargo test --lib                      # Unit tests (136 tests)
cargo test --test integration_tests   # Core integration tests (4 tests)
cargo test --test main_code_usage_example  # Code usage examples (6 tests)
cargo test --test story_flow_tests    # Story flow tests (4 tests)
cargo test --test dashboard_tests     # Dashboard unit tests (28 tests)
cargo test --test dashboard_interaction_tests  # Dashboard interaction tests (14 tests)
cargo test --test dashboard_benchmark_tests    # Dashboard performance tests (11 tests)
```

### Code Quality Assurance

- ✅ **Compilation Check**: Zero warnings, zero errors
- ✅ **Type Safety**: Guaranteed by Rust type system  
- ✅ **Memory Safety**: No memory leak risks
- ✅ **Concurrency Safety**: Appropriate synchronization mechanisms
- ✅ **Performance Monitoring**: Test execution time tracking
- ✅ **Coverage Analysis**: Comprehensive functional coverage including Dashboard
- ✅ **Dashboard Testing**: Complete content management workflow validation

### Continuous Integration

- **Pre-commit**: Automatically execute complete test suite (150+ tests)
- **Pre-build**: Run all tests before production compilation
- **Docker Environment**: Ensures consistent test environment
- **Automated Deployment**: Tests must pass before deployment
- **Dashboard Validation**: Specialized Dashboard tests integrated into CI pipeline

### GitHub Actions builds

- [PR build](.github/workflows/pr-build.yml) runs when a pull request targeting `main` or `master` opens, reopens, receives new commits, or changes draft status. The read-only job runs `cargo check --locked --all-targets` and `cargo test --locked --no-fail-fast -- --test-threads=1` before building the Dioxus web app in release mode with the checked-in Tailwind stylesheet.
- After those checks pass, both Draft and Ready for review PRs from the same repository publish a staging image to GHCR. A separate job builds `Dockerfile.frontend` with the `/staging` mount and tags the image `pr-<number>-<head-sha>-staging`. It checks the image labels, public mount and `version.json` by digest before updating `latest-staging`. Only this job has package write access. Fork PRs and runs triggered by Dependabot stop after the read-only checks.
- [CI](.github/workflows/ci.yml) builds and publishes the development, staging and production images to GHCR on pushes to `main` or `master`, including merged pull requests.

Open the pull request’s **Checks** tab or the repository’s **Actions** tab to inspect build logs. Pushing a new commit to the same PR cancels any unfinished PR build.

## 📁 Project Structure

```
Ifecaro-Engine/
├── src/
│   ├── bin/
│   │   ├── deploy.rs           # Interactive Rust deployment CLI
│   │   └── test_runner.rs      # Comprehensive Rust test runner CLI
│   ├── components/             # Dioxus components
│   │   ├── story_content.rs    # Main story component
│   │   ├── story_content_tests.rs              # Basic UI Tests (27 tests)
│   │   ├── story_content_advanced_tests.rs     # Advanced Feature Tests (28 tests)
│   │   └── story_content_api_integration_tests.rs # API Integration Tests (1 test)
│   ├── contexts/               # State management
│   ├── pages/                  # Page components
│   │   └── story_tests.rs      # Story Logic Tests (16 tests)
│   ├── services/               # API services
│   │   └── api_tests.rs        # API Mock Tests (0 tests)
│   └── main.rs                 # Application entry
├── tests/                      # External integration tests
│   ├── integration_tests.rs    # Core Integration Tests (4 tests)
│   ├── main_code_usage_example.rs # Code Usage Examples (6 tests)
│   └── story_flow_tests.rs     # Story Flow Tests (4 tests)
├── docs/                       # Documentation
│   └── Test-Documentation.md   # Comprehensive test documentation
├── public/                     # Static assets
│   ├── manifest.json           # PWA manifest
│   ├── sw.js                   # Service worker
│   └── img/icons/              # App icons
├── build.rs                    # Build script (Tailwind CSS)
├── docker-compose.yml          # Development environment
├── Dockerfile                  # Container configuration
├── tailwind.config.js          # Tailwind configuration
└── .env                        # Deployment configuration
```

## 🔧 Build System

### Tailwind CSS Integration

Automatic Tailwind CSS compilation via `build.rs`:

```rust
// Triggers on file changes:
// - src/input.css
// - tailwind.config.js  
// - src/ directory changes
```

### Performance Optimizations

**Tailwind CSS Compilation Optimization**: All test commands now automatically skip Tailwind CSS compilation during tests, resulting in significant performance improvements:

- **Compile Check**: ~4.5s → ~1.2s (73% faster)
- **Unit Tests**: ~4s → ~2.9s (27% faster) 
- **Integration Tests**: ~5s → ~0.5s (90% faster)

**Build Cache Management**: Automatic build cache clearing ensures environment variables take impact properly.

### PWA Support

- 📱 Web App Manifest
- 🔄 Service Worker for offline support
- 🎨 App icons (multiple sizes)
- 📦 Optimized asset bundling

## 🤝 Contributing

### Development Workflow

1. **Setup development environment**
   ```bash
   docker compose up -d
   ```

2. **Use the interactive development menu (recommended)**
   ```bash
   docker compose exec app cargo run --bin deploy
   # Select option 5: ⚡ Development Mode (check + quick test)
   ```

3. **Or use direct commands for specific tasks**
   ```bash
   # Quick verification
   docker compose exec app cargo run --bin deploy check
   
   # Run tests interactively
   docker compose exec app cargo run --bin deploy
   # Then select: 2 (Test suite) → 2 (Quick test)
   
   # Command-line testing
   docker compose exec app cargo run --bin deploy test quick
   ```

4. **Build and verify**
   ```bash
   # Interactive build
   docker compose exec app cargo run --bin deploy
   # Select option 3: 🏗 Build Project
   
   # Or direct command
   docker compose exec app cargo run --bin deploy build
   ```

### Developer Experience Improvements

- **🖥️ Interactive Menu**: Beautiful, user-friendly CLI interface
- **🎯 Quick Access**: No need to memorize complex commands
- **📝 Clear Feedback**: Detailed status messages and progress indicators
- **🛡️ Error Prevention**: Menu validation prevents common mistakes
- **⚡ Streamlined Workflow**: Optimized for common development tasks

### Code Quality Requirements

- ✅ All tests must pass (83+ unit tests, 14+ integration tests)
- ✅ No compilation warnings
- ✅ Accessible UI components (WCAG compliance)
- ✅ Responsive design (mobile/desktop)
- ✅ Comprehensive error handling
- ✅ Type-safe Rust code
- ✅ Performance optimization

### Adding Tests

Tests are organized by category in multiple files:

```rust
// Basic UI Tests - src/components/story_content_tests.rs
#[cfg(test)]
mod basic_ui_tests {
    use super::*;

    #[test]
    fn test_your_ui_feature() {
        // Your UI test implementation
    }
}

// Advanced Features - src/components/story_content_advanced_tests.rs  
#[cfg(test)]
mod advanced_feature_tests {
    use super::*;

    #[test]
    fn test_your_advanced_feature() {
        // Your advanced feature test
    }
}

// API Integration - src/components/story_content_api_integration_tests.rs
#[cfg(test)]
mod api_integration_tests {
    use super::*;

    #[test]
    fn test_your_api_integration() {
        // Your API integration test
    }
}

// Page Logic - src/pages/story_tests.rs
#[cfg(test)]
mod page_logic_tests {
    use super::*;

    #[test]
    fn test_your_page_logic() {
        // Your page logic test
    }
}

// Integration Tests - tests/integration_tests.rs
#[cfg(test)]
mod integration_tests {
    use super::*;

    #[test]
    fn test_your_integration() {
        // Your integration test
    }
}
```

### Test Maintenance Guidelines

- **New Features**: Corresponding tests required for all new features
- **Bug Fixes**: Add regression tests to prevent reoccurrence  
- **Performance**: Include performance benchmarks for critical paths
- **Coverage**: Maintain high test coverage across all components
- **Documentation**: Update test documentation for significant changes

## 📄 License

This project is licensed under [LICENSE](LICENSE).

## 🆘 Support

For issues and questions:

1. **Use the Interactive Menu**: Launch `cargo run --bin deploy` for guided development workflows
2. **Check Test Results**: Use the test submenu to isolate specific issues
3. **Review Error Messages**: The Rust CLI tool provides detailed error information
4. **Verify Environment**: Ensure Docker environment is properly set up
5. **Check Configuration**: Verify deployment configuration in `.env` file
6. **Run Specific Tests**: Use test categories to isolate problems
7. **Consult Documentation**: Review test documentation for detailed descriptions

### Quick Troubleshooting

```bash
# Start with the interactive menu for guided troubleshooting
docker compose exec app cargo run --bin deploy

# Quick health check
docker compose exec app cargo run --bin deploy check

# Run quick tests to verify basic functionality
docker compose exec app cargo run --bin deploy test quick

# Check specific test categories
docker compose exec app cargo run --bin test-runner category compile
```

## 📚 Additional Documentation

- **[Test Documentation](docs/Test-Documentation.md)**: Comprehensive test suite documentation with detailed descriptions of all 97+ tests
- **Test Categories**: Basic UI, Advanced Features, API Integration, Performance, Accessibility, Story Logic, Integration Tests
- **Test Architecture**: Multiple test files covering complete application functionality

---

**Built with ❤️ using Rust and Dioxus** 

### Total Test Distribution
- **Dashboard Tests**: 83 tests (45.6%) - Complete Dashboard functionality including UI rendering
- **Basic UI Tests**: 27 tests (14.8%) - Component rendering and interaction
- **Advanced Feature Tests**: 28 tests (15.4%) - Complex UI logic and performance
- **Story Logic Tests**: 16 tests (8.8%) - Core story processing with real data
- **Integration Tests**: 20 tests (11.0%) - End-to-End workflows
- **API Integration Tests**: 1 test (0.5%) - API data integration
- **Additional Library Tests**: 7 tests (3.8%) - Supporting functionality and utilities
- **Total**: **182+ tests** providing comprehensive coverage 

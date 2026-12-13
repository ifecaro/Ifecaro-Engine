FROM archlinux:base-devel

# Install necessary tools
RUN pacman -Syu --noconfirm \
    curl \
    git \
    pkg-config \
    openssl \
    openssh \
    chromium \
    rustup \
    base-devel \
    procps-ng \
    mold \
    sccache

RUN pacman -Scc --noconfirm


# Download Tailwind CSS Standalone CLI
RUN curl -fsSL --retry 3 https://github.com/tailwindlabs/tailwindcss/releases/download/v4.3.5/tailwindcss-linux-x64 \
    -o /usr/local/bin/tailwindcss \
    && echo 'e47695cee3f0d90623a91f3939b08bdee610eb5ad99340adff9d4145b284d6cc  /usr/local/bin/tailwindcss' | sha256sum --check \
    && chmod +x /usr/local/bin/tailwindcss

# Add environment variables (persistent for all RUN and CMD steps)
ENV RUSTC_WRAPPER="sccache"
ENV SCCACHE_DIR="~/.cache/sccache"
ENV CHROME_BINARY="/usr/bin/chromium"
ENV PATH="/root/.cargo/bin:${PATH}"
# ENV RUST_LOG="error"

# Link chromium to common browser aliases (for headless testing etc.)
RUN ln -s /usr/bin/chromium /usr/bin/google-chrome || true
RUN ln -s /usr/bin/chromium /usr/bin/chromium-browser || true

# Setup Rust
RUN rustup default nightly && \
    rustup target add wasm32-unknown-unknown && \
    cargo install wasm-pack --locked && \
    cargo install dioxus-cli --version 0.7.10 --locked

# Set working directory (will be overridden in docker-compose)
WORKDIR /app

# Copy minimal files (actual source code will be volume mounted)
COPY Cargo.toml Cargo.lock ./
COPY tailwind.config.js ./
COPY src ./src
COPY public ./public

# Pre-fetch dependencies to layer cache
RUN cargo fetch --locked

CMD ["bash"]

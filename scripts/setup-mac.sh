#!/usr/bin/env bash
# Mac mini (macOS, Apple Silicon / Intel) で moNa2 ZMK config をビルドするための
# ローカルツールチェインをセットアップする。
#
# 使い方:
#   cd <このリポジトリ>
#   ./scripts/setup-mac.sh
#
# 詳細は docs/mac-mini-setup.md を参照。

set -euo pipefail

# ---- 設定 ---------------------------------------------------------------
ZMK_WORKSPACE="${ZMK_WORKSPACE:-$HOME/zmk}"
ZEPHYR_SDK_VERSION="${ZEPHYR_SDK_VERSION:-0.16.5-1}"
ZEPHYR_SDK_DIR="${ZEPHYR_SDK_DIR:-$HOME/zephyr-sdk-${ZEPHYR_SDK_VERSION}}"
VENV_DIR="${VENV_DIR:-$ZMK_WORKSPACE/.venv}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_NAME="$(basename "$REPO_ROOT")"

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

# ---- 前提チェック -------------------------------------------------------
[[ "$(uname -s)" == "Darwin" ]] || die "このスクリプトは macOS 専用です。"
command -v brew >/dev/null 2>&1 || die "Homebrew が見つかりません。https://brew.sh/ からインストールしてください。"

ARCH="$(uname -m)"
case "$ARCH" in
  arm64)  SDK_ARCH="aarch64" ;;
  x86_64) SDK_ARCH="x86_64"  ;;
  *)      die "未サポートのアーキテクチャ: $ARCH" ;;
esac
log "macOS / $ARCH を検出 (Zephyr SDK: macos-${SDK_ARCH})"

# ---- 1. Homebrew パッケージ ---------------------------------------------
log "Homebrew パッケージを導入"
BREW_PKGS=(cmake ninja gperf python3 ccache qemu dtc libmagic wget xz dfu-util)
brew install "${BREW_PKGS[@]}"

# ---- 2. ワークスペース準備 ----------------------------------------------
mkdir -p "$ZMK_WORKSPACE"
WORKSPACE_REPO="$ZMK_WORKSPACE/$REPO_NAME"
if [[ "$REPO_ROOT" != "$WORKSPACE_REPO" ]]; then
  if [[ -e "$WORKSPACE_REPO" ]]; then
    warn "$WORKSPACE_REPO が既に存在します。スキップして既存のものを使います。"
  else
    log "リポジトリを $WORKSPACE_REPO にシンボリックリンク"
    ln -s "$REPO_ROOT" "$WORKSPACE_REPO"
  fi
fi

# ---- 3. Python venv + west ---------------------------------------------
if [[ ! -d "$VENV_DIR" ]]; then
  log "Python venv を作成: $VENV_DIR"
  python3 -m venv "$VENV_DIR"
fi
# shellcheck disable=SC1091
source "$VENV_DIR/bin/activate"
pip install --quiet --upgrade pip
pip install --quiet west

# ---- 4. west init / update ---------------------------------------------
cd "$ZMK_WORKSPACE"
if [[ ! -f "$ZMK_WORKSPACE/.west/config" ]]; then
  log "west ワークスペースを初期化"
  (cd "$WORKSPACE_REPO" && west init -l config/)
fi
log "west update (初回は数分かかります)"
west update
west zephyr-export
pip install --quiet -r zephyr/scripts/requirements-base.txt

# ---- 5. Zephyr SDK -----------------------------------------------------
if [[ ! -x "$ZEPHYR_SDK_DIR/setup.sh" ]]; then
  log "Zephyr SDK ${ZEPHYR_SDK_VERSION} (${SDK_ARCH}) をダウンロード"
  TARBALL="zephyr-sdk-${ZEPHYR_SDK_VERSION}_macos-${SDK_ARCH}_minimal.tar.xz"
  URL="https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v${ZEPHYR_SDK_VERSION}/${TARBALL}"
  cd "$(dirname "$ZEPHYR_SDK_DIR")"
  curl -L -O "$URL"
  tar xf "$TARBALL"
  rm -f "$TARBALL"
fi
log "Zephyr SDK セットアップ (arm-zephyr-eabi)"
(cd "$ZEPHYR_SDK_DIR" && ./setup.sh -t arm-zephyr-eabi -h -c)

# ---- 6. 完了案内 -------------------------------------------------------
cat <<EOF

\033[1;32m==> セットアップ完了\033[0m

新しいターミナルでは下記を読み込んでから west を実行してください:

    source "$VENV_DIR/bin/activate"
    export ZEPHYR_SDK_INSTALL_DIR="$ZEPHYR_SDK_DIR"

試しにビルドする場合:

    cd "$ZMK_WORKSPACE"
    ./$REPO_NAME/scripts/build.sh right
    ./$REPO_NAME/scripts/build.sh left
    ./$REPO_NAME/scripts/build.sh reset

詳細は $REPO_NAME/docs/mac-mini-setup.md を参照。
EOF

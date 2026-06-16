#!/usr/bin/env bash
# moNa2 を west でローカルビルドする薄いラッパー。
#
# 使い方 (west ワークスペースのルートで実行):
#   ./<repo>/scripts/build.sh right     # 中央 (右手・トラックボール)
#   ./<repo>/scripts/build.sh left      # 周辺 (左手)
#   ./<repo>/scripts/build.sh reset     # settings_reset
#   ./<repo>/scripts/build.sh all       # 上記 3 つを連続ビルド
#
# 環境変数:
#   ZMK_CONFIG_DIR   config/ ディレクトリの絶対パス (デフォルトは自動検出)
#   BUILD_DIR        build/ の置き場所 (デフォルト: $PWD/build)
#   FIRMWARE_DIR     成果物のコピー先 (デフォルト: $PWD/firmware)
#   PRISTINE         "always" を指定すると west build に --pristine=always を付与

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZMK_CONFIG_DIR="${ZMK_CONFIG_DIR:-$REPO_ROOT/config}"
BUILD_DIR="${BUILD_DIR:-$PWD/build}"
FIRMWARE_DIR="${FIRMWARE_DIR:-$PWD/firmware}"
BOARD="seeeduino_xiao_ble"

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

command -v west >/dev/null 2>&1 || die "west が見つかりません。venv を有効化してください。"
[[ -d "$ZMK_CONFIG_DIR" ]] || die "ZMK_CONFIG_DIR が見つかりません: $ZMK_CONFIG_DIR"

mkdir -p "$FIRMWARE_DIR"

build_one() {
  local name="$1" shield="$2" snippet="${3:-}"
  local out="$BUILD_DIR/$name"
  local extra_args=()
  [[ -n "$snippet" ]] && extra_args+=("-S" "$snippet")
  [[ "${PRISTINE:-}" == "always" ]] && extra_args+=("--pristine=always")

  log "Build: $name (shield=$shield${snippet:+, snippet=$snippet})"
  west build -d "$out" -b "$BOARD" "${extra_args[@]}" \
    -- -DSHIELD="$shield" -DZMK_CONFIG="$ZMK_CONFIG_DIR"

  if [[ -f "$out/zephyr/zmk.uf2" ]]; then
    cp -f "$out/zephyr/zmk.uf2" "$FIRMWARE_DIR/mona2_${name}.uf2"
    log "Copied: $FIRMWARE_DIR/mona2_${name}.uf2"
  fi
}

target="${1:-}"
[[ -z "$target" ]] && die "ターゲット (right|left|reset|all) を指定してください。"

case "$target" in
  right) build_one right "mona2_r rgbled_adapter" "studio-rpc-usb-uart" ;;
  left)  build_one left  "mona2_l rgbled_adapter" "" ;;
  reset) build_one reset "settings_reset"        "" ;;
  all)
    build_one right "mona2_r rgbled_adapter" "studio-rpc-usb-uart"
    build_one left  "mona2_l rgbled_adapter" ""
    build_one reset "settings_reset"        ""
    ;;
  *) die "未知のターゲット: $target (right|left|reset|all)" ;;
esac

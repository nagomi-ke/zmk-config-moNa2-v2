# Mac mini ローカル開発環境セットアップ (moNa2 / ZMK)

このリポジトリを Mac mini 上で `west` を使ってビルドできるようにする手順です。
Apple Silicon (arm64) / Intel (x86_64) どちらでも動作します。

対象 ZMK: v0.3.0 系 (Zephyr 3.5 / Zephyr SDK 0.16.x)
ターゲット MCU: nRF52840 (Seeeduino XIAO BLE)

---

## 1. 前提

- macOS 13 (Ventura) 以降を推奨
- [Homebrew](https://brew.sh/) がインストール済みであること
- ターミナル (`zsh`) で実行する想定

ワークスペースを作る場所はどこでも構いません。本書では `~/zmk` を例に進めます。

```sh
mkdir -p ~/zmk && cd ~/zmk
git clone https://github.com/nagomi-ke/zmk-config-mona2-v2.git
cd zmk-config-mona2-v2
```

---

## 2. 一発セットアップ (推奨)

リポジトリ同梱の `scripts/setup-mac.sh` がツールチェイン導入から `west init && west update` まで一通り行います。

```sh
./scripts/setup-mac.sh
```

完了後、新しいターミナルを開くか、表示された `source ...` 行を実行して PATH を反映してください。

> 内部で行うこと:
> 1. Homebrew で Zephyr が必要とする依存パッケージを導入
> 2. `~/zmk/.venv` に Python 仮想環境を作成し、`west` と Zephyr の Python 依存を導入
> 3. リポジトリ親ディレクトリで `west init -l config/` → `west update` → `west zephyr-export`
> 4. Zephyr SDK 0.16.5-1 を `~/zephyr-sdk-0.16.5-1` に展開 (arm-zephyr-eabi のみ)

---

## 3. 手動セットアップ (内訳)

スクリプトの中身を自分で実行する場合の手順です。

### 3.1. Homebrew パッケージ

```sh
brew install cmake ninja gperf python3 ccache qemu dtc libmagic wget xz dfu-util
```

### 3.2. Python venv と west

```sh
python3 -m venv ~/zmk/.venv
source ~/zmk/.venv/bin/activate
pip install --upgrade pip
pip install west
```

### 3.3. west ワークスペース初期化

```sh
cd ~/zmk/zmk-config-mona2-v2
west init -l config/
cd ..
west update
west zephyr-export
pip install -r zephyr/scripts/requirements-base.txt
```

### 3.4. Zephyr SDK

```sh
cd ~
# Apple Silicon
SDK_ARCH=aarch64
# Intel Mac の場合は SDK_ARCH=x86_64
SDK_VER=0.16.5-1
curl -L -O https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v${SDK_VER}/zephyr-sdk-${SDK_VER}_macos-${SDK_ARCH}_minimal.tar.xz
tar xvf zephyr-sdk-${SDK_VER}_macos-${SDK_ARCH}_minimal.tar.xz
cd zephyr-sdk-${SDK_VER}
./setup.sh -t arm-zephyr-eabi -h -c
```

---

## 4. ビルド

ワークスペース親ディレクトリ (`~/zmk`) に居る前提で、リポジトリ同梱のラッパーを使います。

```sh
cd ~/zmk
source .venv/bin/activate
./zmk-config-mona2-v2/scripts/build.sh right     # 右手 (中央 / トラックボール側)
./zmk-config-mona2-v2/scripts/build.sh left      # 左手
./zmk-config-mona2-v2/scripts/build.sh reset     # settings_reset
./zmk-config-mona2-v2/scripts/build.sh all       # 上記 3 つを連続ビルド
```

成果物 (`zmk.uf2`) は `build/<name>/zephyr/zmk.uf2` に出力されます。
末尾でビルド成果物を `firmware/` ディレクトリにコピーします。

直接 `west` を叩く場合の例:

```sh
west build -d build/right -b seeeduino_xiao_ble \
  -S studio-rpc-usb-uart \
  -- -DSHIELD="mona2_r rgbled_adapter" \
     -DZMK_CONFIG="$(pwd)/zmk-config-mona2-v2/config"
```

---

## 5. 書き込み (フラッシュ)

1. Seeeduino XIAO BLE のリセットボタンを **ダブルタップ**するとマスストレージ (`XIAO-BOOT`) としてマウントされる
2. Finder で対象の `*.uf2` をドラッグ&ドロップ
3. デバイスが自動で再起動

左右と settings_reset で書き込む UF2 が異なるので注意。

---

## 6. トラブルシュート

- `west: command not found` → venv を `source ~/zmk/.venv/bin/activate` で有効化
- `CMake Error: ... arm-zephyr-eabi-gcc` → `~/zephyr-sdk-*/setup.sh -t arm-zephyr-eabi` の再実行 / `ZEPHYR_SDK_INSTALL_DIR` 設定確認
- `west update` で `pmw3610` などのリポジトリ取得が止まる → ネットワーク (社内 Proxy 等) を確認
- ビルドキャッシュが壊れた疑いがあるときは `rm -rf build/` してから再ビルド

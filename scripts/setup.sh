#!/bin/bash
# Fetches TinyASR at a pinned commit (source plus three model files, not the 1.4 GB repo) and builds it.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:$PATH"
REPO=dkaraush/tinyasr
COMMIT=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
SRC=vendor/tinyasr
MODELS=vendor/models

command -v cargo >/dev/null || { echo "Rust is missing: https://rustup.rs"; exit 1; }
mkdir -p "$MODELS"

if [ "$(git -C "$SRC" rev-parse --show-prefix HEAD 2>/dev/null | tr -d '\n')" != "$COMMIT" ]; then
  rm -rf "$SRC"
  git clone -q --filter=blob:none --no-checkout "https://github.com/$REPO" "$SRC"
  git -C "$SRC" sparse-checkout set --no-cone /Cargo.toml /LICENSE /src/ /include/
  git -C "$SRC" checkout -q "$COMMIT"
fi

fetch() { # file, sha256 of the .gz
  local out="$MODELS/${1%.gz}"
  [ -f "$out" ] && return
  curl -fsSL "https://raw.githubusercontent.com/$REPO/$COMMIT/models/$1" -o "$MODELS/$1"
  echo "$2  $MODELS/$1" | shasum -a 256 -c -
  gunzip -f "$MODELS/$1"
}
fetch en-ru-uk.tzf.gz    5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53 & en=$!
fetch hi-mr-ur.tzf.gz    5f537351717b1770462a9d5b5c073e02a8f861b7610afcf517f7b7127cff3840 & hi=$!
fetch silero_vad.onnx.gz 4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13 & vad=$!
wait $en; wait $hi; wait $vad

MACOSX_DEPLOYMENT_TARGET=14.4 cargo build --release --features c-api --manifest-path "$SRC/Cargo.toml"
ls -l "$SRC/target/release/libtinyasr.a" "$MODELS"

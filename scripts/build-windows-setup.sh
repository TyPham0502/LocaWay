#!/bin/bash
# Tạo "dist/LocaWay Setup.exe" từ máy Mac. Cần: brew install rustup mingw-w64, rồi
# rustup toolchain install 1.100.1 --profile minimal --target x86_64-pc-windows-gnu
set -euo pipefail
cd "$(dirname "$0")/../SetupWindows"
export PATH="$(brew --prefix rustup)/bin:$PATH"
# Không để đường dẫn trên máy Mac này lọt vào tệp gửi cho người khác.
export RUSTFLAGS="--remap-path-prefix=$HOME/.cargo=cargo --remap-path-prefix=$PWD=."
cargo build --release --locked --target x86_64-pc-windows-gnu
mkdir -p ../dist
cp target/x86_64-pc-windows-gnu/release/locaway-setup.exe "../dist/LocaWay Setup.exe"
echo "Xong: dist/LocaWay Setup.exe"

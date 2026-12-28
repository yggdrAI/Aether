#!/bin/sh
# Builds the service again from src/ (needs Rust; no other packages are downloaded) and puts it beside this script.
set -e; cd "$(dirname "$0")/src"; cargo test --offline --quiet; cargo build --release --offline
cp "${CARGO_TARGET_DIR:-target}/release/aether-nexus" ../aether-nexus-bin; echo "Built. Run ./install.sh to use it."

#!/bin/bash

# Build script for Firecracker NIF

set -e

cd "$(dirname "$0")/../native/firecracker_nif"

echo "Building Firecracker NIF..."

cargo build --release

echo "NIF built successfully: target/release/libhomunculus_firecracker.so"

# Copy to lib directory
cp target/release/libhomunculus_firecracker.so ../../../../priv/lib/

echo "NIF installed to priv/lib/"
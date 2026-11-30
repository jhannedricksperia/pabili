#!/bin/bash
# Build script for PABILI POS - generates all code using build_runner

set -e

echo "🔨 Starting code generation for PABILI POS..."

# Clean previous builds
echo "🧹 Cleaning previous builds..."
flutter clean

# Get dependencies
echo "📦 Getting dependencies..."
flutter pub get

# Generate code
echo "⚙️  Running build_runner..."
flutter pub run build_runner build --delete-conflicting-outputs

echo "✅ Code generation complete!"

# Run analyzer to check for issues
echo "🔍 Running analyzer..."
flutter analyze

echo "🎉 All done!"
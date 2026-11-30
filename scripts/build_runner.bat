@echo off
REM Build script for PABILI POS - generates all code using build_runner

echo 🔨 Starting code generation for PABILI POS...

REM Clean previous builds
echo 🧹 Cleaning previous builds...
flutter clean

REM Get dependencies
echo 📦 Getting dependencies...
flutter pub get

REM Generate code
echo ⚙️  Running build_runner...
flutter pub run build_runner build --delete-conflicting-outputs

echo ✅ Code generation complete!

REM Run analyzer to check for issues
echo 🔍 Running analyzer...
flutter analyze

echo 🎉 All done!
pause
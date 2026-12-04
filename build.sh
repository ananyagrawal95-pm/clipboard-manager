#!/bin/zsh
# Builds "Clipboard Manager.app" from main.swift.
#
# A Mac ".app" is really just a folder with a special layout:
#   Clipboard Manager.app/
#     Contents/
#       Info.plist          <- the app's ID card
#       MacOS/
#         ClipboardManager  <- the actual program
# Finder shows that folder as a single double-clickable app.

set -e                     # stop at the first error
cd "$(dirname "$0")"       # run from this script's folder

APP="Clipboard Manager.app"

echo "🔨 Compiling..."
swiftc -O main.swift -o ClipboardManager

echo "📦 Packaging $APP..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mv ClipboardManager "$APP/Contents/MacOS/ClipboardManager"
cp Info.plist "$APP/Contents/Info.plist"

# macOS expects apps to be "signed". "-" means a local signature,
# which is fine for apps you build and run on your own Mac.
echo "✍️  Signing..."
codesign --force --sign - "$APP"

echo "✅ Done! Built: $(pwd)/$APP"
echo "   Double-click it in Finder, or run:  open \"$APP\""

#!/bin/zsh
set -e
cd "${0:A:h}"
# Not built inside Documents: Finder metadata added there makes codesign fail.
APP="${1:-$HOME/Applications/Cute Mac Monitoring.app}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# cat, not cp: cp would also copy the Finder metadata.
for f in head head-hot; do cat "assets/$f.png" > "$APP/Contents/Resources/$f.png"; done
# A finer model of the MATCH ON cat. Optional: without it the one in assets/karakter is used.
if [ -f assets/head3d.bin ]; then cat assets/head3d.bin > "$APP/Contents/Resources/head3d.bin"; fi
for f in assets/karakter/*/*; do
  mkdir -p "$APP/Contents/Resources/karakter/${f:h:t}"
  cat "$f" > "$APP/Contents/Resources/karakter/${f:h:t}/${f:t}"
done
for f in assets/themes/*/*.{png,json}; do
  mkdir -p "$APP/Contents/Resources/themes/${f:h:t}"
  cat "$f" > "$APP/Contents/Resources/themes/${f:h:t}/${f:t}"
done
swiftc -target arm64-apple-macos13.0 -O *.swift -o "$APP/Contents/MacOS/CuteMacMonitoring"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>id</string></array>
<key>CFBundleExecutable</key><string>CuteMacMonitoring</string>
<key>CFBundleIdentifier</key><string>local.monitor-mac</string>
<key>CFBundleName</key><string>Cute Mac Monitoring</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP"

#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP=NotchRobot.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources

# من غير target الـ compiler ممكن يطلب macOS أحدث من اللي عندك، والتطبيق ميفتحش
swiftc -O -target "$(uname -m)-apple-macosx13.0" -swift-version 5 Sources/*.swift -o $APP/Contents/MacOS/NotchRobot \
  -framework SwiftUI -framework IOKit -framework ServiceManagement -framework Carbon -framework AVFoundation -framework Security -framework EventKit -framework Speech -framework PDFKit -framework Vision
cp icon/AppIcon.icns $APP/Contents/Resources/AppIcon.icns
cp -R runtime $APP/Contents/Resources/runtime
cp -R sounds $APP/Contents/Resources/sounds
clang -mmacosx-version-min=13.0 -dynamiclib -fobjc-arc -O2 -framework Foundation mr/nowplaying.m -o $APP/Contents/Resources/libnowplaying.dylib

cat > $APP/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>NotchRobot</string>
  <key>CFBundleIdentifier</key><string>com.gendy.notchrobot</string>
  <key>CFBundleExecutable</key><string>NotchRobot</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleDisplayName</key><string>NotchRobot</string>
  <key>CFBundleShortVersionString</key><string>2.6</string>
  <key>CFBundleVersion</key><string>$(date +%Y%m%d%H%M)</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSMicrophoneUsageDescription</key><string>دوت بيسمعك وإنت بتكلمه بس: في المحادثة الصوتية مع Gemini Live، أو لما تشغّل فتحي</string>
  <key>NSRemindersUsageDescription</key><string>دوت بيضيف التذكيرات اللي بتطلبها بصوتك ويقولك اللي عليك</string>
  <key>NSRemindersFullAccessUsageDescription</key><string>دوت بيضيف التذكيرات اللي بتطلبها بصوتك ويقولك اللي عليك</string>
  <key>NSCalendarsUsageDescription</key><string>دوت بيقولك مواعيدك ويضيف المواعيد اللي بتطلبها بصوتك</string>
  <key>NSCalendarsFullAccessUsageDescription</key><string>دوت بيقولك مواعيدك ويضيف المواعيد اللي بتطلبها بصوتك</string>
  <key>NSSpeechRecognitionUsageDescription</key><string>بيسمع كلمة النداء (Jarvis أو Dot) على الجهاز نفسه، من غير ما حاجة تتبعت</string>
  <key>NSAppleEventsUsageDescription</key><string>دوت محتاج يشوف تاب يوتيوب الشغال عشان يجيب صورة الأغنية</string>
</dict></plist>
PLIST
codesign --force -s - $APP/Contents/Resources/libnowplaying.dylib
# requirement ثابت بالـ identifier: إذن Accessibility وScreen Recording ميضيعش مع كل build
codesign --force -s - -r='designated => identifier "com.gendy.notchrobot"' $APP

# scripts الـ hooks في مكان ثابت
mkdir -p ~/.notchrobot
cp hook.sh statusline.sh codex-hook.sh ~/.notchrobot/
chmod +x ~/.notchrobot/hook.sh ~/.notchrobot/statusline.sh ~/.notchrobot/codex-hook.sh
echo "✅ Built $APP"

# ./build.sh install → يتسطّب في /Applications ويشتغل من هناك
if [[ "$1" == "install" ]]; then
  pkill -x NotchRobot 2>/dev/null && sleep 1 || true
  rm -rf /Applications/$APP
  ditto $APP /Applications/$APP
  # النسخة اللي في فولدر المشروع متبانش في Spotlight/Launchpad جنب المتسطّبة
  rm -rf $APP
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/$APP
  open /Applications/$APP
  echo "✅ Installed /Applications/$APP"
fi

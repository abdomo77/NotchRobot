#!/bin/sh
# Exercise ./build.sh without the macOS toolchain or the user's home directory.
set -eu

repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

project="$tmp/project"
export HOME="$tmp/test home"
export PATH="$tmp/bin:$PATH"
mkdir -p "$project/Sources" "$project/icon" "$project/mr" "$HOME" "$tmp/bin"
cp "$repo/build.sh" "$repo/hook.sh" "$repo/statusline.sh" "$repo/codex-hook.sh" "$project/"
touch "$project/Sources/main.swift" "$project/mr/nowplaying.m" "$project/icon/AppIcon.icns"

cat > "$tmp/bin/compiler" <<'STUB'
#!/bin/sh
set -eu
while [ "$#" -gt 1 ]; do
    if [ "$1" = "-o" ]; then
        touch "$2"
        exit 0
    fi
    shift
done
exit 1
STUB
cp "$tmp/bin/compiler" "$tmp/bin/swiftc"
cp "$tmp/bin/compiler" "$tmp/bin/clang"
cat > "$tmp/bin/codesign" <<'STUB'
#!/bin/sh
set -eu
for arg do target=$arg; done
test -e "$target"
STUB
for command in ditto pkill open; do
    printf '%s\n' '#!/bin/sh' 'echo "Unexpected install command" >&2' 'exit 1' > "$tmp/bin/$command"
done
chmod +x "$tmp/bin/"*

cd "$project"
./build.sh
test -f NotchRobot.app/Contents/MacOS/NotchRobot
test -f NotchRobot.app/Contents/Resources/libnowplaying.dylib
test -f NotchRobot.app/Contents/Info.plist
test ! -e "$HOME/.notchrobot"

mkdir "$HOME/.notchrobot"
for file in hook.sh statusline.sh codex-hook.sh; do
    printf 'existing %s\n' "$file" > "$tmp/$file"
    cp "$tmp/$file" "$HOME/.notchrobot/$file"
    chmod 600 "$HOME/.notchrobot/$file"
done
./build.sh
for file in hook.sh statusline.sh codex-hook.sh; do
    cmp "$tmp/$file" "$HOME/.notchrobot/$file"
    test ! -x "$HOME/.notchrobot/$file"
done
printf '%s\n' 'Build-only isolation checks passed.'

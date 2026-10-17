#!/bin/sh
# Connects NotchRobot to Codex CLI by merging hooks into ~/.codex/hooks.json.
set -e
cd "$(dirname "$0")"

mkdir -p "$HOME/.notchrobot" "$HOME/.codex"
cp codex-hook.sh "$HOME/.notchrobot/codex-hook.sh"
chmod +x "$HOME/.notchrobot/codex-hook.sh"

hooks="$HOME/.codex/hooks.json"
if [ -f "$hooks" ] && [ ! -f "$hooks.bak-notchrobot" ] && ! grep -q ".notchrobot/codex-hook.sh" "$hooks"; then
  cp "$hooks" "$hooks.bak-notchrobot"
fi

osascript -l JavaScript - "$hooks" "$HOME/.notchrobot/codex-hook.sh" <<'JS'
function run(argv) {
  const path = argv[0], script = argv[1];
  const fm = $.NSFileManager.defaultManager;
  let config = {};
  if (fm.fileExistsAtPath(path)) {
    const text = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null).js;
    if (text && text.trim()) config = JSON.parse(text);
  }
  config.hooks = config.hooks || {};
  const quote = value => "'" + value.replace(/'/g, "'\"'\"'") + "'";
  const events = ["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse",
                  "PostToolUse", "PermissionRequest", "Stop", "Interrupt"];
  for (const name of events) {
    const list = config.hooks[name] = config.hooks[name] || [];
    const timeout = name === "PermissionRequest" ? 310
      : (name === "SessionEnd" || name === "Interrupt") ? 3 : 5;
    const existing = list.find(entry => JSON.stringify(entry).includes(".notchrobot/codex-hook.sh"));
    if (existing) {
      for (const hook of existing.hooks || []) {
        if (hook.command && hook.command.includes(".notchrobot/codex-hook.sh")) hook.timeout = timeout;
      }
      continue;
    }
    list.push({ hooks: [{ type: "command", command: quote(script), timeout }] });
  }
  $.NSString.alloc.initWithUTF8String(JSON.stringify(config, null, 2) + "\n")
    .writeToFileAtomicallyEncodingError(path, true, $.NSUTF8StringEncoding, null);
  return "ok";
}
JS

echo "✅ NotchRobot Codex hooks installed in $hooks"
echo "   Restart Codex CLI sessions, run /hooks, and trust the NotchRobot hooks."

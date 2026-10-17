#!/bin/sh
# NotchRobot <- Codex CLI hook
# Writes the event to the shared inbox. PermissionRequest waits for a notch answer;
# an empty reply leaves Codex's normal approval prompt in place.
[ -f "$HOME/.notchrobot/codex.disabled" ] && exit 0
pgrep -qx NotchRobot 2>/dev/null || exit 0
d="$HOME/.notchrobot/inbox"
r="$HOME/.notchrobot/replies"
mkdir -p "$d" "$r" 2>/dev/null

pid=$PPID
case "$(ps -o comm= -p "$pid" 2>/dev/null)" in
  *sh) pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ') ;;
esac
id="codex-$(date +%s)-$$"
# Header fields: Codex process pid, terminal bundle id, hook pid, provider.
{ printf '%s %s %s codex\n' "${pid:-0}" "${__CFBundleIdentifier:--}" "$$"; cat; } > "$d/$id.tmp" 2>/dev/null || exit 0
mv "$d/$id.tmp" "$d/$id.json" 2>/dev/null || exit 0

# PermissionRequest hooks are synchronous. No answer means Codex continues with
# its own approval UI, including when NotchRobot closes or the wait expires.
if grep -q '"hook_event_name" *: *"PermissionRequest"' "$d/$id.json" 2>/dev/null; then
  i=0
  while [ "$i" -lt 1200 ]; do
    if [ -f "$r/$id.json" ]; then
      cat "$r/$id.json"
      rm -f "$r/$id.json"
      exit 0
    fi
    [ -f "$HOME/.notchrobot/codex.disabled" ] && exit 0
    pgrep -qx NotchRobot 2>/dev/null || exit 0
    sleep 0.25
    i=$((i + 1))
  done
fi
rm -f "$r/$id.json"
exit 0

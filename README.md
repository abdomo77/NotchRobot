<div align="center">

<img src="docs/hero.png" width="560" alt="NotchRobot: your AI companion, right in the notch">

# NotchRobot

<p>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/abdomo77/NotchRobot?style=flat-square&labelColor=161b22&color=39d0d8" alt="MIT license"></a>
  <a href="https://github.com/abdomo77/NotchRobot/releases/latest"><img src="https://img.shields.io/github/v/release/abdomo77/NotchRobot?style=flat-square&labelColor=161b22&color=39d0d8" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-39d0d8?style=flat-square&labelColor=161b22" alt="macOS 13 or later">
  <a href="https://github.com/abdomo77/NotchRobot/stargazers"><img src="https://img.shields.io/github/stars/abdomo77/NotchRobot?style=flat-square&labelColor=161b22&color=39d0d8" alt="GitHub stars"></a>
</p>

**A little robot that lives in your MacBook's notch — and keeps an eye on Claude Code and Codex CLI for you.**

[Download](https://github.com/abdomo77/NotchRobot/releases/latest) · [Build from source](#build-from-source) · [Changelog](CHANGELOG.md) · [العربي](#بالعربي)

<img src="docs/1-demo-en.gif" width="800" alt="A Claude Code permission card opens in the notch, is approved, and the session continues">

</div>

---

## Why NotchRobot?

[Vibe Notch](https://github.com/farouqaldori/vibe-notch) also offers notch permission approvals and session monitoring. Choose NotchRobot for multi-step question cards answered in the notch, 5-hour and weekly plan usage with 90% and reset alerts, task progress, and Arabic RTL support alongside an English UI.

## Features

- **Looks like the Dynamic Island.** A pill that springs open into a rounded island, with SF Pro, iOS colors, and blur transitions.
- **Claude Code and Codex CLI in the notch.** See their running sessions (working, waiting, or done), and click one to jump to its terminal tab (Terminal and iTerm2).
- **Approve or deny from the notch.** When Claude or Codex asks for permission to use a tool, you can **Allow**, **Deny**, or send the request back to its normal terminal prompt without leaving what you're doing.
- **Pause either integration.** Turn Claude Code or Codex monitoring off and back on from Settings without removing its hook setup.
- **Answer Claude's questions.** Single-choice questions, multi-select questions, and several questions in a row (with Next / Back) all work from the notch.
- **Account usage.** Your Claude plan's 5-hour and weekly usage, with when each one resets (Pro and Max plans). The notch warns you once when either limit reaches 90%, and tells you once when it's back.
- **Task progress.** When Claude works through a task list, each session shows `2/4` and a progress bar, plus the task it's on now.
- **Alerts.** A banner and a sound when Claude or Codex finishes or needs you; Claude errors also show an alert, even over fullscreen apps.
- **Live Activities.** When a new song starts or Claude moves on to its next task, the island stretches for a few seconds to show it. The timer and Claude's task list show a progress ring next to the notch.
- **Now playing.** Shows the current song and artwork from Spotify, Apple Music, or YouTube, with the accent color taken from the artwork. Drag the progress bar to seek.
- **Smart clipboard.** Keeps your last 20 copies and recognizes links, emails, colors, JSON, and file paths, with a one-click action for each (open, mail, `rgb()`, format, Finder). Pin up to 5 items you paste often.
- **Shelf and screenshots.** Drag files onto the notch to keep them handy, or press **⌃⌥S** to grab part of the screen straight onto the shelf and your clipboard.
- **Battery.** A filling battery when you plug in, warnings at 20% and 10%, and a red battery next to the notch when it's low.
- **Timer, clock, and date.**
- **Your buddy, your style.** Pick a Robot, Fathy, Cat, Ghost, or Pixel character, a Dark, Glass, Neon, or Minimal notch, and one of six accent colors. Fathy has a teal-and-gold shell and a little fez; every character follows your mouse, blinks, sleeps, dances to music, and reacts to your coding sessions.
- **Swipe between tabs.** Swipe left or right with two fingers on the trackpad while the notch is open.
- **English and Arabic.** It follows your Mac's language, and you can switch in Settings.
- **Welcome tour.** A short tour the first time you open it.
- **Automatic updates.** It downloads new releases from GitHub, replaces itself, and reopens. You can turn this off in Settings.

See the [changelog](CHANGELOG.md) for what's new in each version.

<p align="center">
  <img src="docs/4-sessions-en.png" width="49%" alt="Claude sessions with account usage and task progress">
  <img src="docs/3-question-en.png" width="49%" alt="Answering Claude's question from the notch">
</p>
<p align="center">
  <img src="docs/2-permission-en.png" width="60%" alt="Approving a tool from the notch">
</p>

## Feature showcase

<p align="center">
  <img src="docs/6-1-showcase-rtl.png" width="100%" alt="NotchRobot feature showcase with Arabic captions, read right to left: collapsed notch, home, Claude sessions, permission approval, usage warning, music, clipboard history and file shelf">
</p>

## Requirements

- An Apple Silicon Mac for the downloadable release. A built-in notch is optional. Intel builds from source have not been verified.
- macOS 13 Ventura or later.
- [Claude Code](https://claude.com/claude-code), for the Claude features.
- [Codex CLI](https://developers.openai.com/codex/cli), for Codex sessions and approval cards.

## Install

1. Download `NotchRobot.zip` from the [latest release](https://github.com/abdomo77/NotchRobot/releases/latest) and unzip it.
2. Move `NotchRobot.app` to `/Applications`.
3. The app isn't notarized, so macOS will block it the first time. Allow it with:
   ```sh
   xattr -dr com.apple.quarantine /Applications/NotchRobot.app
   ```
   Or open it once, then go to **System Settings → Privacy & Security → Open Anyway**.
4. Connect it to Claude Code and Codex CLI from the unzipped folder:
   ```sh
   ./install-hooks.sh
   ./install-codex-hooks.sh
   ```
5. Open NotchRobot.
6. In Codex CLI, run `/hooks` and trust the NotchRobot hooks, then restart any running `claude` or `codex` sessions.

To start NotchRobot with your Mac, turn on **Open at login** in the settings tab (or on the last page of the welcome tour).

From then on, NotchRobot updates itself when a new release is out. To update by hand instead, turn off **Update automatically** in Settings and use the **Update to vX** button.

## Build from source

You need the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/abdomo77/NotchRobot.git
cd NotchRobot
./build.sh install     # builds, copies to /Applications, and launches it
./install-hooks.sh     # connects it to Claude Code
./install-codex-hooks.sh # connects it to Codex CLI
```

`./build.sh` without `install` only builds `NotchRobot.app` in the project folder. It leaves any installed copy and
your existing `~/.notchrobot/` hook scripts unchanged.

## How the Claude Code integration works

`install-hooks.sh` copies [`hook.sh`](hook.sh) and [`statusline.sh`](statusline.sh) to `~/.notchrobot/` and registers it for these Claude Code [hooks](https://docs.claude.com/en/docs/claude-code/hooks) in `~/.claude/settings.json`: `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `Notification`, `Stop`, `StopFailure`, and `PermissionRequest`. Before changing anything, it backs up your settings to `settings.json.bak-notchrobot`.

- Each hook event is written to `~/.notchrobot/inbox/`, and the app picks it up from there.
- For `PermissionRequest`, the hook waits up to 5 minutes for your answer from the notch. If you don't answer, or you press **التيرمنال**, Claude asks in the terminal as usual.
- If NotchRobot isn't running, the hook exits immediately and Claude Code behaves exactly as before.

### Account usage

Claude Code only shares your plan's usage with its [status line](https://code.claude.com/docs/en/statusline), so `install-hooks.sh` also sets `statusline.sh` as your status line. It saves the numbers to `~/.notchrobot/usage.json` for the notch and prints a short `5h 23% · 7d 41%` line in Claude Code.

- It only works on **Pro and Max** plans, and the numbers update while a `claude` session is running.
- If you already have a status line, the installer leaves it alone. To keep yours and still get usage in the notch, add this to your status line script:
  ```sh
  input=$(cat); printf '%s' "$input" | ~/.notchrobot/statusline.sh >/dev/null
  ```

If you prefer to set it up by hand, add `~/.notchrobot/hook.sh` as a `command` hook for each event above. Use `"matcher": "*"` for the tool events, and set a `timeout` of `310` for `PermissionRequest`.

### Codex CLI integration

`install-codex-hooks.sh` copies [`codex-hook.sh`](codex-hook.sh) to `~/.notchrobot/` and merges hooks into `~/.codex/hooks.json`. It backs up an existing file to `hooks.json.bak-notchrobot` before the first change. The hooks report session start/end, prompts, tool activity, permission requests, turn completion, and interruption.

Codex requires new local hooks to be reviewed and trusted before they run. After installation, run `/hooks` in Codex CLI and trust the NotchRobot entries, then restart running Codex sessions. For `PermissionRequest`, the hook waits up to 5 minutes for an answer in the notch. **Allow** and **Deny** return a decision to Codex; **Answer in the terminal** leaves Codex's normal approval prompt in place. If NotchRobot is closed or no answer arrives, Codex falls back to that normal prompt. See the [Codex hooks documentation](https://developers.openai.com/codex/hooks) for the hook format and trust requirements.

Use the Claude and Codex switches in Settings to pause either integration. This leaves its hook configuration in place and stops NotchRobot from receiving its events until re-enabled.

Codex account usage and task lists are not included; the existing usage and task-progress displays come from Claude Code.

## Permissions

- **Automation**: used to find the right Terminal or iTerm2 tab, and to read the YouTube tab in your browser for song artwork. macOS asks the first time.
- **Screen Recording**: used only for **⌃⌥S** screenshots. macOS asks the first time you take one.

NotchRobot isn't notarized, so macOS may forget these permissions after an update. If screenshots or jumping to the terminal stop working, grant them again in **System Settings → Privacy & Security**.

## Keyboard shortcuts

| Shortcut | What it does |
|---|---|
| **⌃⌥S** | Screenshot part of the screen to the shelf and clipboard (press Space while selecting for a whole window) |

## Uninstall

```sh
pkill -x NotchRobot; rm -rf /Applications/NotchRobot.app ~/.notchrobot
```

Screenshots you took are kept in `~/Pictures/NotchRobot`.

Then remove the `.notchrobot/hook.sh` entries and the `statusLine` from `~/.claude/settings.json`, or restore `settings.json.bak-notchrobot`. For Codex, remove the `.notchrobot/codex-hook.sh` entries from `~/.codex/hooks.json`, or restore `~/.codex/hooks.json.bak-notchrobot`.

---

## بالعربي

روبوت صغير بيعيش في النوتش بتاع الماك وبيتابعلك جلسات Claude Code وCodex CLI. بيوريك الجلسات الشغالة، وينبهك لما المساعد يخلص أو يحتاجك، وتقدر توافق أو ترفض طلبات الأدوات من النوتش. وفي Claude تقدر كمان تجاوب على الأسئلة وتشوف استهلاك الحساب وتقدم المهام. وكمان فيه الأغنية الشغالة، وكليب بورد ذكي بيعرف اللينكات والألوان والـ JSON وتقدر تثبّت فيه، ورف للملفات وسكرين شوت بـ **⌃⌥S**، وتايمر، وتنبيهات البطارية. تقدر تختار شخصيتك (روبوت، فتحي، قطة، شبح، بكسل) وشكل النوتش (غامق، زجاج، نيون، هادي) واللون. فتحي روبوت أخضر ودهبي بطربوش صغير، وبيتفاعل مع حالة جلساتك. الواجهة بالعربي والإنجليزي، وبيحدّث نفسه لوحده لما ينزل إصدار جديد. شوف كل الجديد في [الـ Changelog](CHANGELOG.md#بالعربي).

**التسطيب:**
1. نزّل `NotchRobot.zip` من [آخر إصدار](https://github.com/abdomo77/NotchRobot/releases/latest) وفكّه.
2. انقل `NotchRobot.app` لفولدر `/Applications`.
3. شغّل الأمر ده عشان الماك يسمح بفتح التطبيق:
   `xattr -dr com.apple.quarantine /Applications/NotchRobot.app`
4. شغّل `./install-hooks.sh` و`./install-codex-hooks.sh` من نفس الفولدر.
5. افتح NotchRobot.
6. افتح Codex CLI واكتب `/hooks` ووافق على hooks بتاعة NotchRobot، وبعدها اقفل جلسات `claude` و`codex` الشغالة وافتحها تاني.

السكرين شوت محتاج إذن **Screen Recording**، والماك هيطلبه أول مرة. ولأن التطبيق مش notarized، الماك ممكن ينسى الإذن بعد التحديث، فلو السكرين شوت وقف ادّيله الإذن تاني من **System Settings → Privacy & Security**.

## License

[MIT](LICENSE) © Abdelrhman Moahmed

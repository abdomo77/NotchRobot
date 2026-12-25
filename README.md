<div align="center">

<img src="docs/hero.png" width="560" alt="NotchRobot: your AI companion, right in the notch">

# NotchRobot

<p>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/abdomo77/NotchRobot?style=flat-square&labelColor=161b22&color=39d0d8" alt="MIT license"></a>
  <a href="https://github.com/abdomo77/NotchRobot/releases/latest"><img src="https://img.shields.io/github/v/release/abdomo77/NotchRobot?style=flat-square&labelColor=161b22&color=39d0d8" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-39d0d8?style=flat-square&labelColor=161b22" alt="macOS 13 or later">
  <a href="https://github.com/abdomo77/NotchRobot/stargazers"><img src="https://img.shields.io/github/stars/abdomo77/NotchRobot?style=flat-square&labelColor=161b22&color=39d0d8" alt="GitHub stars"></a>
</p>

**A small character that lives in your MacBook's notch and keeps an eye on Claude Code and Codex CLI for you.**

[Download](https://github.com/abdomo77/NotchRobot/releases/latest) · [Build from source](#build-from-source) · [Changelog](CHANGELOG.md) · [العربي](#بالعربي)

</div>

<p align="center">
  <img src="docs/home-en.png" width="70%" alt="The open notch: clock, battery, current song, and Dot">
</p>

> [!NOTE]
> This page describes the code on `main`. Items under **Unreleased** in the [changelog](CHANGELOG.md), such as Dot, voice chat, and Codex accounts, are not in the v2.6 download yet. [Build from source](#build-from-source) to try them.

## What it does

### Follows your coding sessions

- **Claude Code and Codex CLI together.** See which sessions are working, waiting, or done. Click one to jump to its Terminal or iTerm2 tab.
- **Approve from the notch.** Allow or deny a tool request, or send it back to the terminal.
- **Answer Claude's questions.** Single choice, multiple choice, and several questions in a row.
- **Plan usage.** Claude's 5-hour and weekly usage with reset times, an alert at 90%, and another when the limit resets.
- **Task progress.** Each Claude session shows its current task and a progress bar.
- **Codex accounts.** Save several accounts, switch between them, and see each one's usage. [Details](#switch-codex-accounts-from-the-notch)
- **Keep the Mac awake.** Optional: no idle sleep, display sleep, or automatic lock while a session is working. Closing the lid or choosing Sleep still works as usual.

<p align="center">
  <img src="docs/sessions-en.png" width="49%" alt="Sessions page with plan usage and task progress">
  <img src="docs/question-en.png" width="49%" alt="Answering Claude's question from the notch">
</p>
<p align="center">
  <img src="docs/permission-en.png" width="60%" alt="Approving a Bash command from the notch">
</p>

### Handles everyday things

- **Now playing.** Song, artwork, and a seek bar for Spotify, Apple Music, and YouTube.
- **Smart clipboard.** Your last 20 copies, with quick actions for links, emails, colors, JSON, and file paths. Pin up to 5.
- **Shelf and screenshots.** Drop files on the notch to keep them handy, or press **⌃⌥S** to capture part of the screen.
- **Timer, clock, and battery alerts.**

<p align="center">
  <img src="docs/clipboard-en.png" width="60%" alt="Clipboard page with a pinned item and quick actions">
</p>

### Has a character

**Dot** follows your mouse, blinks, naps, dances to music, and reacts to your sessions. Choose one of six colors, a Dark, Glass, Neon, or Minimal notch, and whether Dot makes sounds.

The interface is in English and Arabic, with full right-to-left layout. Swipe with two fingers to move between pages.

## Talk to Dot (experimental)

Press **⌃⌥L** for a live voice conversation through Gemini Live. Dot speaks Egyptian Arabic by default; a more formal Jarvis style is also available.

**Setup:** copy your own Gemini API key, then choose **Paste key** in **Settings › Voice**. The key is stored in macOS Keychain.

Dot can open apps, control media and volume, type and click for you, read the page or file you're asking about, add reminders and events, and search the web. You can turn on a wake word ("Jarvis" or "Dot"), which is recognized on your Mac.

Before you turn it on:

- **Your voice and what Dot reads are sent to Google.** That includes pages, files, screenshots, and copied text you ask about. Hidden files and files that look like passwords or keys are refused.
- **Each session also starts with context about your Mac:** the names of your installed apps, the app in front, your saved modes, and your local time and time zone.
- **Messages you ask Dot to send go out without an approval card.**
- **Approval cards are a safety net, not a guarantee.** Shell commands always ask. AppleScript asks when it looks destructive or sensitive, but simple changes in apps such as Notes, Finder, or your browser can run without asking.
- **Dot remembers.** Recent conversation is kept on your Mac for 12 hours. Dot also saves facts about you that you ask it to remember or that seem important. Both are sent to Gemini when a session starts; clear them in **Settings › Voice**.
- **The last session is logged** on your Mac in `~/Library/Logs/NotchRobot/live.log`, until the next session replaces it. **Clear memory** doesn't delete this file.
- A session closes after 60 seconds of silence.

**Settings › Voice** also has a **Fathy (Instinct)** switch. It controls a separate companion project that isn't part of this repository, so leave it off unless you have that project.

## Requirements

- macOS 13 Ventura or later. A notch is optional.
- An Apple Silicon Mac for the download. Building on Intel has not been verified.
- [Claude Code](https://claude.com/claude-code), [Codex CLI](https://developers.openai.com/codex/cli), or both.
- [Node.js](https://nodejs.org), only to show usage for Codex accounts.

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

To start NotchRobot with your Mac, turn on **Open at login** in Settings › General (or on the last page of the welcome tour).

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

`./build.sh` without `install` only builds `NotchRobot.app` in the project folder.

## How the Claude Code integration works

`install-hooks.sh` copies [`hook.sh`](hook.sh) and [`statusline.sh`](statusline.sh) to `~/.notchrobot/` and registers it for these Claude Code [hooks](https://docs.claude.com/en/docs/claude-code/hooks) in `~/.claude/settings.json`: `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `Notification`, `Stop`, `StopFailure`, and `PermissionRequest`. Before changing anything, it backs up your settings to `settings.json.bak-notchrobot`.

- Each hook event is written to `~/.notchrobot/inbox/`, and the app picks it up from there.
- For `PermissionRequest`, the hook waits up to 5 minutes for your answer from the notch. If you don't answer, or you choose **Answer in Terminal**, Claude asks in the terminal as usual.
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

### Switch Codex accounts from the notch

<p align="center">
  <img src="docs/accounts-en.png" width="60%" alt="Codex accounts page with 5-hour and weekly usage">
</p>

Open **Assistants › Accounts**.

- **Save current** stores the Codex account you're signed in to.
- **Add account** opens Codex sign-in in your browser. Your current login doesn't change.
- **Select an account** to switch to it. Finish running Codex tasks first, then reopen any open CLI, IDE, or Codex app sessions.
- **The minus button** forgets the saved copy without signing you out.

Each account shows its plan, 5-hour and weekly usage, reset times, and **Reset bank** (earned resets and when they expire). Usage refreshes every two minutes while the page is open. Reading it doesn't start a model turn or spend a reset.

Saved accounts are kept in macOS Keychain. Switching replaces only `auth.json` in `CODEX_HOME` (normally `~/.codex`), so Codex must use file credential storage; the `keyring`, `auto`, and `ephemeral` settings aren't supported. Your browser's ChatGPT login is separate.

## Permissions

macOS asks for each of these the first time a feature needs it.

| Permission | Used for |
|---|---|
| **Automation** | Finding the right Terminal or iTerm2 tab, YouTube artwork, and Mac actions you ask Dot for |
| **Screen Recording** | **⌃⌥S** screenshots, and letting Dot look at your screen |
| **Microphone** | Voice conversations and the wake word |
| **Speech Recognition** | Recognizing the wake word on your Mac |
| **Accessibility** | Letting Dot read windows, type, and click |
| **Reminders and Calendars** | Adding and reading them when you ask Dot |

NotchRobot isn't notarized, so macOS may forget a permission after an update. If something stops working, grant it again in **System Settings → Privacy & Security**.

## Keyboard shortcuts

| Shortcut | What it does |
|---|---|
| **⌃⌥L** | Start or end a voice conversation with Dot |
| **⌃⌥K** | Cut Dot off mid-sentence without ending the conversation |
| **⌃⌥S** | Screenshot part of the screen to the shelf and clipboard (press Space while selecting for a whole window) |

## Uninstall

1. If you saved Codex accounts or a Gemini key, remove them in the app first. They're stored in Keychain.
2. Quit and delete the app and its data:
   ```sh
   pkill -x NotchRobot; rm -rf /Applications/NotchRobot.app ~/.notchrobot ~/Library/Logs/NotchRobot
   defaults delete com.gendy.notchrobot
   ```
   The second command removes your settings, pinned clipboard items, and Dot's memory.
3. Remove the `.notchrobot/hook.sh` entries and the `statusLine` from `~/.claude/settings.json`, or restore `settings.json.bak-notchrobot`.
4. For Codex, remove the `.notchrobot/codex-hook.sh` entries from `~/.codex/hooks.json`, or restore `hooks.json.bak-notchrobot`.

Screenshots you took stay in `~/Pictures/NotchRobot`.

## Similar projects

[Vibe Notch](https://github.com/farouqaldori/vibe-notch) also offers permission approvals and session monitoring in the notch. NotchRobot adds multi-step question cards, plan usage alerts, task progress, and an Arabic interface.

---

## بالعربي

شخصية صغيرة ساكنة في نوتش الماك، بتتابعلك جلسات Claude Code وCodex CLI وإنت شغال.

> الصفحة دي بتوصف الكود اللي على `main`. اللي مكتوب تحت «قريبًا» في [الـ Changelog](CHANGELOG.md#بالعربي)، زي دوت والمحادثة الصوتية وحسابات Codex، لسه مش في نسخة v2.6 اللي بتتحمّل. لو عايز تجربه دلوقتي ابنيه من الكود.

<p align="center">
  <img src="docs/sessions-ar.png" width="49%" alt="صفحة الجلسات بالعربي">
  <img src="docs/accounts-ar.png" width="49%" alt="صفحة حسابات Codex بالعربي">
</p>

**بيعمل إيه؟**
- **الجلسات:** تعرف مين شغال ومين مستنيك ومين خلص، وتدوس على الجلسة تروح للتاب بتاعها.
- **الموافقات والأسئلة:** توافق أو ترفض طلبات الأدوات، وتجاوب على أسئلة Claude من النوتش.
- **الاستهلاك:** نسبة الـ 5 ساعات والأسبوع في Claude، وتنبيه عند 90% ولما الحد يتجدد.
- **حسابات Codex:** تحفظ أكتر من حساب وتبدّل بينهم وتشوف استهلاك كل واحد، من **المساعدين › الحسابات**. الاستهلاك محتاج Node.js.
- **الماك يفضل صاحي:** اختيار بيمنع النوم والقفل التلقائي طول ما فيه جلسة شغالة.
- **كل يوم:** الأغنية الشغالة، وكليب بورد ذكي، ورف للملفات، وسكرين شوت بـ **⌃⌥S**، وتايمر، وتنبيهات البطارية.
- **دوت:** بيتفاعل مع الماوس والموسيقى وجلساتك، وتختار لونه وشكل النوتش وأصواته.

**كلّم دوت (تجريبي):** الصق مفتاح Gemini بتاعك من صفحة الصوت في الإعدادات، ودوس **⌃⌥L** واتكلم. **⌃⌥K** بيسكّته. خد بالك قبل ما تشغّله:
- صوتك واللي دوت بيقراه (صفحات وملفات وصور شاشة) بيتبعت لـ Google.
- أول كل جلسة بيتبعت كمان أسامي البرامج المتسطّبة، والبرنامج اللي قدامك، والأوضاع اللي حفظتها، والوقت والمنطقة الزمنية.
- الرسايل اللي بتطلب يبعتها بتتبعت على طول من غير كارت موافقة.
- كروت الموافقة بتقلل الغلط بس مش ضمان: أوامر الـ shell دايمًا بتستنى موافقتك، وAppleScript بيستنى لو شكله بيمسح أو حساس، لكن التغييرات البسيطة في برامج زي Notes وFinder والمتصفح ممكن تتنفذ على طول.
- آخر كلام بينكم بيتحفظ على جهازك 12 ساعة، ودوت ممكن يحفظ معلومات عنك لو طلبت أو لو شافها مهمة. الاتنين بيتبعتوا لـ Gemini أول الجلسة، وتقدر تمسحهم من نفس الصفحة.
- سجل آخر جلسة بيفضل في `~/Library/Logs/NotchRobot/live.log` لحد الجلسة اللي بعدها، ومسح الذاكرة مش بيمسحه.

**التسطيب:**
1. نزّل `NotchRobot.zip` من [آخر إصدار](https://github.com/abdomo77/NotchRobot/releases/latest) وفكّه.
2. انقل `NotchRobot.app` لفولدر `/Applications`.
3. شغّل الأمر ده عشان الماك يسمح بفتح التطبيق:
   `xattr -dr com.apple.quarantine /Applications/NotchRobot.app`
4. شغّل `./install-hooks.sh` و`./install-codex-hooks.sh` من نفس الفولدر.
5. افتح NotchRobot.
6. افتح Codex CLI واكتب `/hooks` ووافق على hooks بتاعة NotchRobot، وبعدها اقفل جلسات `claude` و`codex` الشغالة وافتحها تاني.

الماك هيطلب الأذونات أول ما كل ميزة تحتاجها. ولأن التطبيق مش notarized، ممكن ينسى إذن بعد التحديث، فادّيهوله تاني من **System Settings → Privacy & Security**.

## License

[MIT](LICENSE) © Abdelrhman Moahmed

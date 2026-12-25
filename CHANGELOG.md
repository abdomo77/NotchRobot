# Changelog

All notable changes to NotchRobot. [العربي](#بالعربي)

## Unreleased

### New
- **Talk to Dot (experimental).** Press **⌃⌥L** for a live voice chat in Egyptian Arabic through Gemini Live, using your own API key (stored in Keychain). Dot can open apps, change the volume, start a timer, and look at your screen. It can also read the full page or window in front of you, your files (text, PDF, Word, pictures), web links, and what you copied. What it reads is sent to Gemini; hidden files and files that look like passwords or keys are refused. It remembers your recent conversation between sessions for 12 hours (kept on your Mac, sent to Gemini when a session starts). Messages you ask it to send go out right away without an approval card; shell commands, scripts that look destructive, and pressing Return in terminals or code editors still ask, but simple app changes can run without asking. Sessions close after 60 seconds of silence.
- **Easier to interrupt.** Media pauses while you talk to Dot and resumes afterwards (can be turned off). Dot lowers its voice when you start speaking, and **⌃⌥K** cuts it off. An experimental setting uses echo cancellation while waiting for the wake word.
- **Codex accounts.** Save several Codex accounts and switch between them from Assistants › Accounts. Each one shows its plan, 5-hour and weekly usage, reset times, and Reset bank. Usage needs Node.js.
- **Keep awake during active sessions.** An option in Settings › General prevents idle sleep, display sleep, and automatic locking while a Claude or Codex session is working.
- **Mascot sounds.** Added micro-interaction sound effects for Dot: light giggles and chuckles when poked, bouncy pops, subtle fidgets and curious glances while thinking or idle, waking up stretches, sleepy sighs, and celebration chimes. Includes full settings toggle and preview controls.
- **One character: Dot.** Dot replaces the character picker. The motion is rebuilt on springs, so moods blend into each other, and Dot walks between the closed and open notch. Drawing stops when Dot is at rest. Dot takes the accent color you picked, and the app icon now shows Dot too.
- **Four sections.** Home, Assistants, Files, and Settings replace the row of nine icons, each with named pages. Settings is split into Look, Voice, Sounds, and General.
- **Real-notch layout.** On Macs with a camera notch, Dot and the badges stay beside the camera instead of behind it.

## v2.6

### New
- **Codex CLI support.** Track Codex sessions beside Claude Code, get completion and approval alerts, and allow or deny `PermissionRequest` prompts from the notch.
- **Integration switches.** Pause Claude Code or Codex monitoring from Settings without removing their hook configuration.

### Notes
- Codex hooks must be reviewed and trusted in Codex CLI with `/hooks` after installation.
- Codex usage limits and task-list progress are not currently available in the notch.

## v2.5

### New
- **Smart clipboard.** Copied text is recognized as a link, email, color (`#FF6B35`), JSON, or file path, and each gets a one-click action: open the link, write an email, copy the color as `rgb()`, pretty-print the JSON, or show the file in Finder.
- **Pinned clipboard items.** Right-click → **Pin** to keep up to 5 things you paste often at the top. Pinned items survive **Clear all** and restarts.
- **Screenshots to the shelf.** Press **⌃⌥S** (or the button in the shelf tab), select part of the screen, and the image lands on the shelf and on your clipboard. Files are saved in `~/Pictures/NotchRobot`.
- **Live Activities.** When a new song starts or Claude moves on to its next task, the island stretches for a few seconds to show it. The timer and Claude's task list now show a small progress ring next to the notch.
- **Themes.** A new style tab (🖌) with four notch looks (Dark, Glass, Neon, Minimal) and six accent colors.
- **Characters.** Pick a Robot, Cat, Ghost, or Pixel buddy. Each one reacts to everything the robot did: thinking, listening, sleeping, dancing to music.
- **Battery.** Plugging in shows a battery that fills up in front of you. You get a warning at 20% and 10%, a red battery next to the notch below 10%, and a note when it's fully charged. The notch now hears about the charger from macOS right away, instead of checking every 30 seconds.
- **Welcome tour.** A short four-page tour the first time you open NotchRobot: what it does, picking a look, and the permissions it may ask for. Replay it from the style tab.
- **Automatic updates.** NotchRobot downloads the new release from GitHub, checks it's a newer, correctly signed NotchRobot, replaces itself, and reopens. It waits if a Claude card is open. Turn it off in Settings with **Update automatically**, or update by hand with the **Update to vX** button.

### Notes
- Pinned clipboard items are saved in the app's preferences. The rest of the clipboard history is still kept in memory only.
- Screenshots need the **Screen Recording** permission. macOS asks the first time.
- NotchRobot isn't notarized, so macOS may forget granted permissions (Screen Recording, Automation) after an update. Grant them again if screenshots or terminal focus stop working.

## v2.4

### New
- **Swipe between tabs** with two fingers on the trackpad while the notch is open.
- **Usage alerts.** A warning when your 5-hour or weekly limit reaches 90%, and a note once when it resets.
- **Seek.** Drag the song progress bar to jump through the track.

### Changed
- Calmer tab switch animation.
- Softer artwork glow around the notch.

## v2.3

### New look
- **Dynamic Island style:** a pill that springs open into a rounded island, with blur transitions.
- **Apple design:** SF Pro, iOS dark colors, a segmented tab bar, and iPhone-style switches.
- **Permission card:** round Allow / Deny / Terminal buttons, like an incoming call.
- **Question card:** iOS-style list with blue checkmarks.

### Fixed
- The permission card no longer disappears while Claude runs other tools or subagents in the same session.

## v2.2

### New
- **Account usage:** your plan's 5-hour and weekly usage, with reset times (Pro and Max plans).
- **Task progress:** sessions show `2/4`, a progress bar, and the task Claude is on now.
- **English UI:** follows your Mac's language; switch in Settings.
- **Update check:** NotchRobot tells you when a new version is out.

### Changed
- The status line shows the model name even without usage data.
- `install-hooks.sh` backs up your settings only the first time.

## v2.1

First public release.

- Claude Code sessions in the notch (working, waiting, done), with click-to-focus for Terminal and iTerm2.
- Allow or deny tool permissions from the notch.
- Answer Claude's questions from the notch: single choice, multi-select, and multiple questions.
- Now playing, clipboard history, file shelf, and timer.

---

## بالعربي

### قريبًا
- **كلّم دوت (تجريبي).** دوس **⌃⌥L** واتكلم بالمصري مع Gemini Live بالمفتاح بتاعك (بيتحفظ في Keychain). بيفتح برامج، ويغيّر الصوت، ويشغّل تايمر، ويبص على شاشتك. وبيقرا كمان الصفحة أو الشباك اللي قدامك كله، وملفاتك (نص وPDF وWord وصور)، واللينكات، واللي نسخته. اللي بيقراه بيتبعت لـ Gemini، والملفات المخفية أو اللي شكلها باسوردات أو مفاتيح بيرفضها. وبيفتكر آخر كلام بينكم بين الجلسات لمدة 12 ساعة (على جهازك، وبيتبعت لـ Gemini أول كل جلسة). الرسايل اللي بتطلب يبعتها بتتبعت على طول من غير كارت موافقة؛ أوامر الـ shell، والسكريبتات اللي شكلها بتمسح، وEnter في التيرمنال وبرامج الكود لسه بيستنوا موافقتك، لكن التغييرات البسيطة في البرامج ممكن تتنفذ على طول. الجلسة بتقفل بعد 60 ثانية سكوت.
- **مقاطعة أسهل.** الفيديو والأغاني بتقف وإنت بتكلّم دوت وبترجع بعدها (وتقدر تقفل ده). دوت بيوطّي صوته لما تبدأ تتكلم، و**⌃⌥K** بيسكّته فورًا. وفيه اختيار تجريبي لعزل الصدى وقت انتظار النداء.
- **حسابات Codex:** احفظ أكتر من حساب Codex وبدّل بينهم من المساعدين ثم الحسابات. كل حساب بيظهر معاه خطته، واستهلاك الـ 5 ساعات والأسبوع، ومواعيد التجديد، ورصيد الـ Reset. الاستهلاك محتاج Node.js.
- **الماك يفضل صاحي:** اختيار في الإعدادات › عام بيمنع النوم وقفل الشاشة التلقائي طول ما فيه جلسة Claude أو Codex شغالة.
- **أصوات دوت:** ضحكة خفيفة وكركرة لطيفة لما تدوس عليه، أصوات حركات ميكرو ولفتات نظرة فضولية، صحيان ونشاط وتثاؤب نوم هادي، ونغمات احتفال وفرحة مع إمكانية التجربة والتحكم من الإعدادات.
- **شخصية واحدة: دوت.** بدل قايمة الشخصيات. الحركة اتعملت من جديد بـ springs، فكل مود بيدخل في اللي بعده من غير قطع، ودوت بيمشي من النوتش المقفول لمكانه جوه. الرسم بيقف لما دوت يستقر. لونه هو اللون اللي انت مختاره، وأيقونة التطبيق بقت دوت كمان.
- **أربع أقسام:** الرئيسية، المساعدين، الملفات، والإعدادات بدل صف التسع أيقونات، وكل قسم صفحاته بأساميها. والإعدادات اتقسمت: الشكل، الصوت والنداء، التنبيهات، وعام.
- **الشاشات اللي فيها كاميرا:** دوت والعلامات بيقفوا جنب الكاميرا مش وراها.

### v2.6
- **دعم Codex CLI:** متابعة جلساته جنب Claude Code، وتنبيهات الانتهاء وطلبات الموافقة، والسماح أو الرفض من النوتش.
- **إيقاف مؤقت للتكامل:** تقدر توقف أو تشغّل متابعة Claude Code وCodex من الإعدادات من غير ما تمسح إعدادات الـ hooks.
- بعد التسطيب، لازم تراجع وتثق في hooks بتاعة NotchRobot من أمر `/hooks` في Codex CLI.
- استهلاك Codex وتقدم قوائم مهامه مش ظاهرين حاليًا.

### v2.5
- **كليب بورد ذكي:** بيعرف اللينك والإيميل واللون والـ JSON ومسار الملف، وجنب كل واحد زرار: يفتح اللينك، يكتب إيميل، ينسخ اللون `rgb()`، يرتّب الـ JSON، أو يوريك الملف في Finder.
- **تثبيت في الكليب بورد:** كليك يمين ← ثبّت، لحد 5 حاجات بتفضل فوق حتى لو مسحت الكل أو قفلت التطبيق.
- **سكرين شوت على الرف:** دوس **⌃⌥S** وحدد حتة من الشاشة، الصورة هتتحط على الرف وتتنسخ. بتتحفظ في `~/Pictures/NotchRobot`.
- **Live Activities:** لما أغنية جديدة تشتغل أو كلود يبدأ المهمة اللي بعدها، الجزيرة بتتمد ثواني وتعرضها. والتايمر ومهام كلود بقى ليهم دايرة تقدم جنب النوتش.
- **ثيمات:** تبويب جديد للشكل (🖌) فيه غامق وزجاج ونيون وهادي، و6 ألوان.
- **شخصيات:** روبوت أو قطة أو شبح أو بكسل، وكلهم بيتفاعلوا زي الروبوت بالظبط.
- **البطارية:** أنيميشن شحن أول ما توصّل الشاحن، وتنبيه عند 20% و10%، وبطارية حمرا جنب النوتش تحت 10%.
- **ترحيب:** أربع صفحات أول مرة تفتح التطبيق، وتقدر تشوفها تاني من تبويب الشكل.
- **تحديث تلقائي:** بينزّل الإصدار الجديد من GitHub ويتأكد منه ويركّبه ويفتح تاني. تقدر تقفله من الإعدادات.

التفاصيل الكاملة للإصدارات القديمة فوق بالإنجليزي.

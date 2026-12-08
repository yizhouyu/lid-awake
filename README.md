# ShutAwake

## [⬇️ Download ShutAwake (DMG)](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)
## [⬇️ 下载 ShutAwake（DMG）](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)

Free · Apple Silicon & Intel · macOS 13+ · [release notes](https://github.com/yizhouyu/shut-awake/releases/latest) · first open: [see Install](#install) · 首次打开：[看「安装」](#安装)

**The first time you turn it on, ShutAwake offers a one-time password setup. Choose Set up (recommended): one password, and it never asks again.** Asks every time? [See here](#asks-for-my-password-every-time).
**第一次开启时，ShutAwake 会提示一次性免密设置。选「设置（推荐）」：输一次密码，以后不再问。** 每次都要密码？[看这里](#每次开关都要输密码)。

A tiny native macOS menu bar app that keeps a MacBook running **with the lid closed** — a Caffeine-style toggle for `pmset -a disablesleep 1` — and always shows the **real** system state.

Why not `caffeinate` or a keep-awake app? They can't stop a MacBook from sleeping when you close the lid on battery. ShutAwake flips the one switch that does (`pmset disablesleep`) and always shows its real state, so you don't leave it on by accident.

一个很小的 macOS 菜单栏 App：一键切换「合盖不睡」（`pmset -a disablesleep 1`），让 MacBook 合上盖子也继续跑；菜单栏永远显示系统里**真实**的开 / 关状态。

为什么不用 `caffeinate` 或防休眠 App？用电池时它们拦不住合盖睡眠。ShutAwake 切换的是真正管用的那个开关（`pmset disablesleep`），并且永远显示真实状态，不会忘了关。

[English](#english) · [中文说明](#中文说明)

| Menu bar: OFF / ON, light & dark | Menu (ON) |
|---|---|
| ![menu bar item](docs/menubar-on-off-en.png) | ![menu](docs/menu-on-en.png) |
| ![菜单栏图标](docs/menubar-on-off-zh.png) | ![菜单](docs/menu-on-zh.png) |

<sub>The menu is a capture of the running app. The menu bar strips are drawn by the app's own icon code (`ShutAwake --render-preview <dir>`); the clock is a placeholder.</sub>

---

## English

### What it does

- **ON**: a **solid orange pill** "☀ ShutAwake ON" in the menu bar. The Mac keeps running with the lid closed.
- **OFF**: just an **outline moon 💤**, no text. Closing the lid sleeps normally.
- **Can't read state**: ⚠ plus "State?" — it never guesses.
- It shows the **real system state**: it re-reads the `SleepDisabled` line of `pmset -g` every 3 s, on wake, and whenever the menu opens (no line = OFF). Changes made in Terminal show up right away.
- Menu: current state, Turn On / Turn Off, **⚠️ "Asks for your password each time — Set up once…" while the password-free rule is missing**, power source and battery % (`pmset -g batt`), a **red "On battery — don't put it in a bag" warning while ON on battery**, auto turn-off below 20% (on by default), the lock / screen-off warning (on by default), Open at Login, whether the password-free rule is installed (with **Set up password-free toggle…** / **Remove password-free toggle…**), Quit.
- **Low-battery safety** (on by default): when ON, on battery and below 20%, it turns itself OFF and posts a notification; the menu remembers "Last auto turn-off: time (battery %)". Unattended, it only uses the password-free rule and **never shows a password prompt**.
- **"Still ON" warning** (on by default, menu: "Warn me if I lock or the screen turns off while ON"): when the screen locks (⌃⌘Q, Apple menu › Lock Screen, Touch ID / power key) or the display goes dark (closing the lid, Apple menu › Sleep, the sleep key, idle display sleep) **while it is ON**, a voice says **"The laptop will stay awake. ShutAwake is still on."** and it posts a notification "ShutAwake is still ON — don't put it in a bag. Turn it off?" with a **Turn Off** button. One warning per lock; a new one replaces the old one. The voice is the part you notice when the lid is already closing; it plays on the lock screen and with the display off, and it works even if notifications are turned off.
- **Which voice**: the sentence is spoken by macOS at that moment (no recording ships with the app). It uses the best US English voice installed: Premium, then Enhanced, then the standard one (Samantha on a fresh Mac), skipping novelty voices. For a more natural voice, download e.g. **Ava (Premium)** or **Zoe (Premium)** in System Settings › Accessibility › Spoken Content › System Voice › Manage Voices; the app picks it up the next time it speaks, no restart needed. The volume is the Mac's output volume.
- **Quitting the app does not change the setting** — if it was ON it stays ON, so the menu bar and the system never disagree. Turn it off first if you want it off.
- Language follows the system (Chinese if your first preferred language is Chinese, otherwise English).

### Install

1. **[Download ShutAwake.dmg](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)**, open it and **drag ShutAwake onto Applications**.
2. **Open ShutAwake** from Applications (or Launchpad / Spotlight). macOS blocks it the first time:

   <img src="docs/gatekeeper-not-opened.png" width="260" alt="“ShutAwake” Not Opened — Apple could not verify “ShutAwake” is free of malware that may harm your Mac or compromise your privacy. [Move to Trash] [Done]">

   Click **Done** (not Move to Trash). This is expected: ShutAwake is free and open source but isn't notarized by Apple (that needs a paid developer account), so macOS can't vouch for it.
3. Open **System Settings › Privacy & Security**, scroll down to **Security**, find the line saying ShutAwake was blocked and click **Open Anyway**. Confirm with your password or Touch ID, and click **Open Anyway** once more if macOS asks. The button appears for about an hour after step 2; if it's gone, repeat step 2. You only do this once.
   - On current macOS (15 Sequoia and later), **right-click › Open no longer gets around the block** — use Privacy & Security.
   - Terminal alternative: `xattr -dr com.apple.quarantine /Applications/ShutAwake.app`, then open it normally.
4. A moon appears in the menu bar. Click it and choose **Turn On**. The first time, ShutAwake asks: *"Enter your password once so ShutAwake can turn on and off without asking again. It only allows these two pmset commands."* Choose **Set up (recommended)** and enter your administrator password **once**: it turns on and installs the password-free rule in the same step. After that, turning it on or off never asks again, and the low-battery auto turn-off works. (Clicked past it? Choose **Set up password-free toggle…** in the menu any time.) Tick **Open at Login** too if you want it to start automatically.

**What the password-free setup installs:** only `/etc/sudoers.d/shut-awake`, which lets **your user** run exactly these two fixed commands without a password, and nothing else:
```
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```
It is written by root through the standard macOS administrator prompt, syntax-checked with `visudo -cf` before it is put in place, and the whole configuration is checked with `visudo -c` afterwards; on failure it is removed again. No password is stored. The cost: any program running as your user can also run these two commands without a password. The worst it can do is turn lid-closed sleep on or off; it gets no other root access. **To remove it**, choose **Remove password-free toggle…** in the menu (asks for your password once).

You can skip the setup: choose **Just this once**. Then each toggle shows the macOS administrator password dialog, the **automatic low-battery turn-off** can't work (it never shows a prompt while unattended), and the menu shows **⚠️ Asks for your password each time — Set up once…** at the top. ShutAwake offers the setup once more after five more password toggles, then stops asking.

**Uninstall:** turn it OFF, quit it, choose Remove password-free toggle… first if you set it up, and drag `/Applications/ShutAwake.app` to the Trash.

### Build from source (developers)

Needs macOS 14.5 or later with the Swift 6 Command Line Tools (Xcode 16+ CLT; install with `xcode-select --install`). No full Xcode needed. The app it builds runs on macOS 13 or later.
```sh
git clone https://github.com/yizhouyu/shut-awake.git
cd shut-awake
sh scripts/build.sh            # universal build/ShutAwake.app (ARCHS=arm64 for a faster one-arch build)
cp -R build/ShutAwake.app /Applications/
open /Applications/ShutAwake.app
```
A local build has no quarantine flag, so macOS doesn't block it. The password-free rule can also be installed from Terminal: `sh /Applications/ShutAwake.app/Contents/Resources/install-sudoers.sh` (remove: `… --uninstall`).

### What macOS doesn't allow (and why the warning comes *after* the lock)

- **No app can stop or delay a lock.** ⌃⌘Q, the Lock Screen menu item, the Touch ID / power key and hot corners lock the screen first; apps only hear "the screen is locked" afterwards. The only way to catch ⌃⌘Q earlier would be a system-wide keyboard tap with Accessibility permission, and it would still miss every other way to lock. Not worth it.
- **No app can ask "are you sure?" before you sleep the Mac.** While ON (`disablesleep 1`) the Mac doesn't sleep at all: closing the lid, the sleep key and Apple menu › Sleep only turn the display off, and macOS just reports "screens did sleep". Even with sleep allowed, apps can only delay a *user* sleep briefly, never cancel or prompt.
- So the warning is a **spoken sentence + notification at the moment of lock / display off**. To get the most out of it, in System Settings › Notifications › ShutAwake: turn on **Allow notifications**, set the style to **Alerts** (called **Persistent** on macOS 26; stays on screen until you click it, also after unlocking) and **Show previews: Always** (otherwise the lock screen shows only "ShutAwake" without the text). The Turn Off button may ask you to unlock first.

### Tips

- On MacBooks with a notch, menu bar items can hide behind it when the bar is crowded. ⌘-drag ShutAwake further right.
- A closed MacBook that keeps running gets warm — **don't put it in a bag while ON**.
- Trust the menu bar: orange pill = ON, outline moon = OFF.
- <a id="asks-for-my-password-every-time"></a>**Asks for my password every time?** The one-time password-free setup isn't done (people miss it, or chose *Just this once*). Click the moon and choose **Set up password-free toggle…** (or the ⚠️ line at the top of the menu), enter your password once, and it won't ask again. This works in every version.
- **"Login Item Added" shows up every time you open the lid or log in?** It is the same notification, not a new registration. macOS posts "Login Item Added — 'ShutAwake' will open automatically when you log in" once, when you first tick Open at Login. It uses the **Alert style, so it stays until you dismiss it**, and macOS shows it again after every unlock. Hover over it and click **✕ (Close)**, or clear it in Notification Center. It won't come back, and Open at Login keeps working. After you rebuild and replace the app, macOS may post it once more; dismiss it the same way.

### Upgrading from LidAwake

ShutAwake is the new name of LidAwake. macOS sees it as a new app (new bundle id `io.github.yizhouyu.shut-awake`), so use the upgrade script instead of just copying it over:

```sh
git clone https://github.com/yizhouyu/shut-awake.git   # or: git pull in your old lid-awake clone
cd shut-awake
sh scripts/build.sh
sh scripts/upgrade-from-lidawake.sh
```

No password needed. It:
- **keeps ON/OFF as it is** (the state lives in `pmset`; quitting the app never changes it);
- quits LidAwake, removes its **Open at Login** entry and `/Applications/LidAwake.app`, installs `/Applications/ShutAwake.app`, turns Open at Login on for it if it was on before, and opens it;
- leaves the **password-free rule** alone: `/etc/sudoers.d/lid-awake` grants the same two `pmset` commands and keeps working, and ShutAwake shows it as installed. Re-running `install-sudoers.sh` later renames it to `/etc/sudoers.d/shut-awake` (asks for your password once; optional).

ShutAwake copies your menu settings from LidAwake on its first launch. Then:
- **Allow notifications again**: click **Allow** on the "ShutAwake Notifications" prompt, or turn on Allow notifications in System Settings › Notifications › ShutAwake (and set Alerts / Show previews: Always as described above). The LidAwake entry there can be ignored.
- macOS posts "Login Item Added — ShutAwake"; dismiss it with ✕.

---

## 中文说明

### 它做什么

- **开**：菜单栏是一个**橙色实心胶囊**「☀ 合盖不睡 开」。合上盖子 Mac 也不睡，后台任务继续跑。
- **关**：菜单栏只有一个**空心月亮 💤**，没有文字。合盖会正常睡眠。
- **读不到状态**：显示 ⚠ 加「状态未知」，绝不瞎猜。
- 显示的是**系统真实状态**：每 3 秒、唤醒时、每次打开菜单时都重新读 `pmset -g` 里的 `SleepDisabled` 行（没有这一行 = 关）。在终端里改了也会立刻反映出来。
- 菜单里有：当前状态、开启 / 关闭、**没装免密规则时的「⚠️ 每次开关都要输密码 — 设置一次就好…」**、电源和电量（`pmset -g batt`）、**开着且在用电池时的红字警告「别把它放进包里」**、电量低于 20% 自动关闭（默认开）、锁屏 / 熄屏提醒（默认开）、登录时打开、免密规则是否已安装（以及「设置免密切换…」/「移除免密切换…」）、退出。
- **低电量保护**（默认开）：开着、用电池、电量低于 20% 时自动关掉，并发系统通知；菜单里会记下「上次自动关闭：时间（电量）」。无人值守时它只用免密规则，**绝不弹密码框**。
- **「还开着」提醒**（默认开，菜单：「开着时锁屏或熄屏就提醒我」）：**开着的时候**锁屏（⌃⌘Q、苹果菜单 › 锁定屏幕、Touch ID / 电源键）或屏幕熄灭（合盖、苹果菜单 › 睡眠、睡眠键、闲置熄屏），会有语音说 **"The laptop will stay awake. ShutAwake is still on."**，并发一条通知「合盖不睡还开着——别放进包里。要关掉吗？」，带一个**「关闭合盖不睡」**按钮。每次锁屏只提醒一次，新的会替换旧的。合盖那一下能注意到的是这句语音；锁屏和熄屏时都会播，就算关了通知也会播。
- **用哪个声音**：这句话是 macOS 当场念的（App 里不带录音文件）。它挑本机装好的最好的美式英语声音：先 Premium，再 Enhanced，再标准声音（新 Mac 上是 Samantha），不用搞怪声音。想要更自然的声音，到「系统设置 › 辅助功能 › 朗读内容 › 系统声音 › 管理声音」下载比如 **Ava（Premium）** 或 **Zoe（Premium）**，下次播报就会自动用上，不用重启 App。音量就是 Mac 的输出音量。
- **退出 App 不会改变设置**——开着就还是开着。这样菜单栏和系统状态永远一致；想关就先点「关闭合盖不睡」再退出。
- 语言跟随系统（系统首选语言是中文就显示中文，否则英文）。

### 安装

1. **[下载 ShutAwake.dmg](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)**，打开它，把 **ShutAwake 拖到「应用程序」**上。
2. 从「应用程序」（或启动台 / 聚焦搜索）**打开 ShutAwake**。第一次 macOS 会拦下来，弹出上面英文部分那张图里的提示（Apple 无法验证“ShutAwake”不含恶意软件……）。

   点 **「完成」**（别点「移到废纸篓」）。这是正常的：ShutAwake 免费开源，但没有经过 Apple 公证（那需要付费开发者账号），所以 macOS 没法替它担保。
3. 打开 **「系统设置 › 隐私与安全性」**，往下拉到 **「安全性」**，找到说 ShutAwake 已被阻止的那一行，点 **「仍要打开」**。用密码或触控 ID 确认，如果再弹一次就再点「仍要打开」。这个按钮在第 2 步之后大约一小时内才有；不见了就再做一次第 2 步。只需要做一次。
   - 在新版 macOS（15 Sequoia 及以后）上，**右键 › 打开 已经绕不过去了**，要走「隐私与安全性」。
   - 也可以用终端：`xattr -dr com.apple.quarantine /Applications/ShutAwake.app`，然后正常打开。
4. 菜单栏出现一个月亮。点它，选 **「开启合盖不睡」**。第一次会弹出提示：*「输一次密码，以后 ShutAwake 开 / 关都不用再输。它只允许这两条 pmset 命令。」* 选 **「设置（推荐）」**，输**一次**管理员密码：开启和安装免密规则一步完成。之后开 / 关都不会再要密码，低电量自动关闭也能用了。（不小心跳过了？随时在菜单里点「设置免密切换…」。）想开机自启就再勾「登录时打开」。

**免密设置装了什么：** 只有 `/etc/sudoers.d/shut-awake`，只允许**你这个用户**免密执行下面两条**完全固定**的命令，别的都不行：
```
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```
它通过 macOS 标准的管理员密码框以 root 身份写入，放进去之前用 `visudo -cf` 检查语法，放好后再用 `visudo -c` 检查整体配置，失败就自动删掉回滚。不保存任何密码。代价：你这个账号下运行的任何程序也能免密执行这两条命令；最多只能开关合盖不睡，拿不到别的 root 权限。**想移除**，在菜单里点 **「移除免密切换…」**（要输一次密码）。

也可以不设置：选 **「只这一次」**。那样每次切换都会弹 macOS 管理员密码框，**低电量自动关闭**用不了（无人值守时它不会弹框），菜单顶上会一直显示 **「⚠️ 每次开关都要输密码 — 设置一次就好…」**。再用密码切换五次后它会再提示一次，之后就不再问了。

**卸载：** 先关掉合盖不睡并退出；设置过免密的话先点「移除免密切换…」；然后把 `/Applications/ShutAwake.app` 拖到废纸篓。

### 从源码构建（开发者）

需要 macOS 14.5 以上和 Swift 6 的 Command Line Tools（Xcode 16 及以上版本的 CLT，用 `xcode-select --install` 安装），不需要完整的 Xcode。编出来的 App 在 macOS 13 及以上都能运行。
```sh
git clone https://github.com/yizhouyu/shut-awake.git
cd shut-awake
sh scripts/build.sh            # 通用版 build/ShutAwake.app（ARCHS=arm64 只编一个架构，更快）
cp -R build/ShutAwake.app /Applications/
open /Applications/ShutAwake.app
```
自己编译的没有隔离标记（quarantine），macOS 不会拦。免密规则也可以在终端装：`sh /Applications/ShutAwake.app/Contents/Resources/install-sudoers.sh`（移除：`… --uninstall`）。

### macOS 不允许做的事（所以提醒是在锁屏*之后*）

- **任何 App 都拦不住锁屏，也不能让它晚一点。** ⌃⌘Q、「锁定屏幕」菜单、Touch ID / 电源键、触发角都是先锁屏，App 事后才收到「屏幕已锁定」。想提前截住 ⌃⌘Q 只能装一个需要「辅助功能」权限的全局键盘监听，而且其它锁屏方式还是拦不住，不值得。
- **任何 App 都不能在你让 Mac 睡眠之前弹「确定吗？」。** 开着时（`disablesleep 1`）Mac 根本不睡：合盖、睡眠键、苹果菜单 › 睡眠都只是关掉屏幕，系统只通知「屏幕已熄灭」。即使允许睡眠，App 对用户主动的睡眠也只能拖延几秒，不能取消、不能弹框。
- 所以提醒是**锁屏 / 熄屏那一刻的一句语音 + 通知**。想效果最好，去「系统设置 › 通知 › ShutAwake」：打开**允许通知**，样式选**提醒（Alerts，macOS 26 上叫 Persistent）**（不点掉就一直在，解锁后也还在），**显示预览选「始终」**（否则锁屏上只显示「ShutAwake」，看不到内容）。点「关闭合盖不睡」按钮时可能要先解锁。

### 小提示

- 有刘海的 MacBook 上，菜单栏图标太多时会被刘海挡住。按住 ⌘ 把 ShutAwake 拖到靠右的位置。
- 合盖运行时机器会比较热，**开着时不要放进包里**——这正是菜单里那行红字的意思。
- 状态以菜单栏为准：橙色胶囊 = 开，空心月亮 = 关。
- <a id="每次开关都要输密码"></a>**每次开关都要输密码？** 说明还没做一次性免密设置（很多人漏掉了，或者选了「只这一次」）。点菜单栏的月亮，选 **「设置免密切换…」**（或菜单顶上那行 ⚠️），输一次密码，以后就不会再问了。所有版本都适用。
- **「已添加登录项」通知每次开盖 / 登录都出现？** 那是同一条通知，不是重新添加。第一次勾「登录时打开」时 macOS 发一条「已添加登录项 /“ShutAwake”将在你登录时自动打开」。它是**提醒（Alert）样式，不点掉就不会消失**，每次解锁都会重新弹在屏幕右上角。把鼠标移到通知上点 **✕（关闭）**，或在通知中心里清掉，之后就不会再出现，「登录时打开」照常有效。重新构建并替换 App 后，macOS 可能会再发一次，同样关掉即可。

### 从 LidAwake 升级

ShutAwake 就是 LidAwake 改名后的版本。macOS 会把它当成一个新 App（新 bundle id `io.github.yizhouyu.shut-awake`），所以别直接拷过去，用升级脚本：

```sh
git clone https://github.com/yizhouyu/shut-awake.git   # 或者在旧的 lid-awake 目录里 git pull
cd shut-awake
sh scripts/build.sh
sh scripts/upgrade-from-lidawake.sh
```

不需要密码。它会：
- **保持现在的开 / 关不变**（状态存在 `pmset` 里，退出 App 不会改它）；
- 退出 LidAwake，删掉它的**登录时打开**和 `/Applications/LidAwake.app`，装好 `/Applications/ShutAwake.app`；原来开着登录时打开的，就给新 App 也打开，然后启动它；
- **免密规则不动**：`/etc/sudoers.d/lid-awake` 允许的还是那两条 `pmset` 命令，照常能用，ShutAwake 也会显示「已安装」。以后再运行一次 `install-sudoers.sh` 会把它改名成 `/etc/sudoers.d/shut-awake`（要输一次密码，可选）。

ShutAwake 第一次启动时会把 LidAwake 的菜单设置搬过来。之后：
- **重新允许通知**：在「“ShutAwake”通知」弹窗上点**允许**，或去「系统设置 › 通知 › ShutAwake」打开**允许通知**（样式和预览按上面说的设）。那里旧的 LidAwake 不用管。
- macOS 会发一条「已添加登录项 — ShutAwake」，点 ✕ 关掉即可。

---

## Development

```sh
sh scripts/build.sh     # -> build/ShutAwake.app (universal arm64 + x86_64, ad-hoc signed)
sh scripts/make-dmg.sh  # -> build/ShutAwake.dmg (the app + an Applications shortcut + a first-open note)
sh scripts/test.sh      # unit tests: pmset parsing, low-battery rule, lock-warning rule, voice choice, setup offer, sudoers rule/scripts (dry run)
```

Releases: push a tag like `v1.2.0` and `.github/workflows/build.yml` builds the DMG on a macOS runner (version taken from the tag) and attaches it to the GitHub Release as `ShutAwake.dmg`, so the download link above always points at the newest one. Every PR and push to `main` runs the same tests and build and keeps the DMG as a workflow artifact. Release notes start from `packaging/release-notes.md`.

The DMG is only ad-hoc signed (`codesign -s -`), not Developer ID signed or notarized, which is why macOS blocks the first open. A universal build uses two `swift build --triple …` runs joined with `lipo`, because `swift build --arch arm64 --arch x86_64` needs Xcode.

- `Sources/ShutAwakeCore` — pure parsing of `pmset -g` / `pmset -g batt`, the low-battery rule and the once-per-lock warning rule (unit-tested, no AppKit).
- `Sources/ShutAwake` — the AppKit menu bar app.
- `Sources/ShutAwakeCore/Sudoers.swift` — the sudoers rule and the root script the menu's **Set up password-free toggle…** runs through `do shell script … with administrator privileges` (unit-tested, including a `visudo -cf` check of the rule).
- `scripts/install-sudoers.sh` — the same setup from Terminal (also bundled into the app's `Resources`).
- `scripts/upgrade-from-lidawake.sh` — moves an existing LidAwake install over to ShutAwake (see above).

The lock warning listens for the `com.apple.screenIsLocked` / `screenIsUnlocked` distributed notifications and `NSWorkspace` `screensDidSleep` / `screensDidWake` / session switches. To try it without locking: `pmset displaysleepnow` (with a screen-lock delay set, this only turns the display off; move the mouse to wake it).

How toggling works: the app first runs `sudo -n /usr/bin/pmset -a disablesleep 0|1` (succeeds only with the sudoers rule, never prompts). If that fails and you clicked the menu yourself, it falls back to the macOS admin password dialog. While the rule is missing, it first offers the one-time setup (`SetupOffer`: the first password toggle, once more five password toggles after a "Just this once", then never); "Set up" runs the toggle and the checked install as one root script (`Sudoers.setAndInstallScript`), so there is one password prompt. `scripts/test.sh` runs that script for real against a temp directory with a fake `pmset`. After every change it re-reads `pmset -g`, so the menu bar only ever shows what the system reports.

Debug flags (none of them change power settings): `--render-preview <dir>`, `--write-iconset <dir>`, `--open-menu-after <sec>`, `--lang zh|en`, `--appearance dark|light`.

Runs on macOS 13 or later. Building needs macOS 14.5+ with Swift 6 (`xcode-select --install`).

## License

MIT

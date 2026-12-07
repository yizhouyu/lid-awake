# LidAwake

A tiny native macOS menu bar app that keeps a MacBook running **with the lid closed** — a Caffeine-style toggle for `pmset -a disablesleep 1` — and always shows the **real** system state.

一个很小的 macOS 菜单栏 App：一键切换「合盖不睡」（`pmset -a disablesleep 1`），让 MacBook 合上盖子也继续跑；菜单栏永远显示系统里**真实**的开 / 关状态。

[English](#english) · [中文说明](#中文说明)

| Menu bar: OFF / ON, light & dark | Menu (OFF) |
|---|---|
| ![menu bar item](docs/menubar-on-off-en.png) | ![menu](docs/menu-off-en.png) |
| ![菜单栏图标](docs/menubar-on-off-zh.png) | ![菜单](docs/menu-off-zh.png) |

<sub>The menu is a capture of the running app. The menu bar strips are drawn by the app's own icon code (`LidAwake --render-preview <dir>`); the clock is a placeholder.</sub>

---

## English

### What it does

- **ON**: a **solid orange pill** "☀ Lid awake ON" in the menu bar. The Mac keeps running with the lid closed.
- **OFF**: just an **outline moon 💤**, no text. Closing the lid sleeps normally.
- **Can't read state**: ⚠ plus "State?" — it never guesses.
- It shows the **real system state**: it re-reads the `SleepDisabled` line of `pmset -g` every 3 s, on wake, and whenever the menu opens (no line = OFF). Changes made in Terminal show up right away.
- Menu: current state, Turn On / Turn Off, power source and battery % (`pmset -g batt`), a **red "On battery — don't put it in a bag" warning while ON on battery**, auto turn-off below 20% (on by default), Open at Login, whether the password-free rule is installed, Quit.
- **Low-battery safety** (on by default): when ON, on battery and below 20%, it turns itself OFF and posts a notification; the menu remembers "Last auto turn-off: time (battery %)". Unattended, it only uses the password-free rule and **never shows a password prompt**.
- **Quitting the app does not change the setting** — if it was ON it stays ON, so the menu bar and the system never disagree. Turn it off first if you want it off.
- Language follows the system (Chinese if your first preferred language is Chinese, otherwise English).

### Install (3 steps)

1. **Build and copy to Applications** (Command Line Tools only, no Xcode needed):
   ```sh
   git clone https://github.com/yizhouyu/lid-awake.git
   cd lid-awake
   sh scripts/build.sh
   cp -R build/LidAwake.app /Applications/
   ```
2. **Run the one-time install command** (asks for your login password once; toggling never asks again):
   ```sh
   sh /Applications/LidAwake.app/Contents/Resources/install-sudoers.sh
   ```
   It installs only `/etc/sudoers.d/lid-awake`, which lets **your user** run exactly these two fixed commands without a password, and nothing else:
   ```
   /usr/bin/pmset -a disablesleep 0
   /usr/bin/pmset -a disablesleep 1
   ```
   The rule is syntax-checked with `visudo -cf` before it is installed and the whole configuration with `visudo -c` afterwards; on failure it is removed again. No password is stored.
3. **Open the app**: `open /Applications/LidAwake.app` — a moon appears in the menu bar. Tick "Open at Login" in its menu to start it automatically.

Without step 2 it still works: each toggle shows the standard macOS administrator password dialog (AppleScript `with administrator privileges`). The **automatic low-battery turn-off** needs step 2, because it never prompts while unattended.

Remove the rule: `sh /Applications/LidAwake.app/Contents/Resources/install-sudoers.sh --uninstall`

### Tips

- On MacBooks with a notch, menu bar items can hide behind it when the bar is crowded. ⌘-drag LidAwake further right.
- A closed MacBook that keeps running gets warm — **don't put it in a bag while ON**.
- Trust the menu bar: orange pill = ON, outline moon = OFF.
- **"Login Item Added" shows up every time you open the lid or log in?** It is the same notification, not a new registration. macOS posts "Login Item Added — 'LidAwake' will open automatically when you log in" once, when you first tick Open at Login. It uses the **Alert style, so it stays until you dismiss it**, and macOS shows it again after every unlock. Hover over it and click **✕ (Close)**, or clear it in Notification Center. It won't come back, and Open at Login keeps working. After you rebuild and replace the app, macOS may post it once more; dismiss it the same way.

---

## 中文说明

### 它做什么

- **开**：菜单栏是一个**橙色实心胶囊**「☀ 合盖不睡 开」。合上盖子 Mac 也不睡，后台任务继续跑。
- **关**：菜单栏只有一个**空心月亮 💤**，没有文字。合盖会正常睡眠。
- **读不到状态**：显示 ⚠ 加「状态未知」，绝不瞎猜。
- 显示的是**系统真实状态**：每 3 秒、唤醒时、每次打开菜单时都重新读 `pmset -g` 里的 `SleepDisabled` 行（没有这一行 = 关）。在终端里改了也会立刻反映出来。
- 菜单里有：当前状态、开启 / 关闭、电源和电量（`pmset -g batt`）、**开着且在用电池时的红字警告「别把它放进包里」**、电量低于 20% 自动关闭（默认开）、登录时打开、免密规则是否已安装、退出。
- **低电量保护**（默认开）：开着、用电池、电量低于 20% 时自动关掉，并发系统通知；菜单里会记下「上次自动关闭：时间（电量）」。无人值守时它只用免密规则，**绝不弹密码框**。
- **退出 App 不会改变设置**——开着就还是开着。这样菜单栏和系统状态永远一致；想关就先点「关闭合盖不睡」再退出。
- 语言跟随系统（系统首选语言是中文就显示中文，否则英文）。

### 安装（3 步）

1. **构建并拷到「应用程序」**（只需要 Command Line Tools，不需要 Xcode）：
   ```sh
   git clone https://github.com/yizhouyu/lid-awake.git
   cd lid-awake
   sh scripts/build.sh
   cp -R build/LidAwake.app /Applications/
   ```
2. **运行一次性安装命令**（会要一次登录密码，之后切换都不用再输）：
   ```sh
   sh /Applications/LidAwake.app/Contents/Resources/install-sudoers.sh
   ```
   它只安装 `/etc/sudoers.d/lid-awake`，只允许**你这个用户**免密执行下面两条**完全固定**的命令，别的都不行：
   ```
   /usr/bin/pmset -a disablesleep 0
   /usr/bin/pmset -a disablesleep 1
   ```
   安装前用 `visudo -cf` 检查语法，装好后再 `visudo -c` 检查整体配置，失败就自动删掉回滚。不保存任何密码。
3. **打开 App**：`open /Applications/LidAwake.app`，菜单栏出现月亮图标。想开机自启就在菜单里勾「登录时打开」。

不装第 2 步也能用：每次切换时会弹 macOS 自带的管理员密码框（AppleScript `with administrator privileges`）。但**自动低电量关闭**需要第 2 步（无人值守时不会弹框）。

卸载免密规则：`sh /Applications/LidAwake.app/Contents/Resources/install-sudoers.sh --uninstall`

### 小提示

- 有刘海的 MacBook 上，菜单栏图标太多时会被刘海挡住。按住 ⌘ 把 LidAwake 拖到靠右的位置。
- 合盖运行时机器会比较热，**开着时不要放进包里**——这正是菜单里那行红字的意思。
- 状态以菜单栏为准：橙色胶囊 = 开，空心月亮 = 关。
- **「已添加登录项」通知每次开盖 / 登录都出现？** 那是同一条通知，不是重新添加。第一次勾「登录时打开」时 macOS 发一条「已添加登录项 /“LidAwake”将在你登录时自动打开」。它是**提醒（Alert）样式，不点掉就不会消失**，每次解锁都会重新弹在屏幕右上角。把鼠标移到通知上点 **✕（关闭）**，或在通知中心里清掉，之后就不会再出现，「登录时打开」照常有效。重新构建并替换 App 后，macOS 可能会再发一次，同样关掉即可。

---

## Development

```sh
sh scripts/build.sh   # -> build/LidAwake.app (ad-hoc signed)
sh scripts/test.sh    # unit tests: pmset parsing (ON / OFF / missing line / garbage) + low-battery rule
```

- `Sources/LidAwakeCore` — pure parsing of `pmset -g` / `pmset -g batt` and the low-battery rule (unit-tested, no AppKit).
- `Sources/LidAwake` — the AppKit menu bar app.
- `scripts/install-sudoers.sh` — the one-time sudoers setup (also bundled into the app's `Resources`).

How toggling works: the app first runs `sudo -n /usr/bin/pmset -a disablesleep 0|1` (succeeds only with the sudoers rule, never prompts). If that fails and you clicked the menu yourself, it falls back to the macOS admin password dialog. After every change it re-reads `pmset -g`, so the menu bar only ever shows what the system reports.

Debug flags (none of them change power settings): `--render-preview <dir>`, `--write-iconset <dir>`, `--open-menu-after <sec>`, `--lang zh|en`, `--appearance dark|light`.

Requires macOS 13 or later.

## License

MIT

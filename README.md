<p align="center"><img src="images/icon.png" width="128" alt="A cup of coffee on a dark tile"></p>
<h1 align="center">ClaudeisMetaba2</h1>
<p align="center">Keeps your MacBook awake with the lid closed while Claude works.<br>When Claude finishes, your Mac goes to sleep by itself.</p>
<p align="center"><a href="../../releases/latest/download/ClaudeisMetaba2.dmg"><b>⬇︎ Download for Mac</b></a></p>
<p align="center"><a href="#install">Install</a> · <a href="#use-it">Use it</a> · <a href="#good-to-know">Good to know</a> · <a href="#if-something-goes-wrong">Problems</a> · <a href="#privacy">Privacy</a> · <a href="#remove">Remove</a></p>

Normally, closing the lid puts your Mac to sleep and Claude stops halfway. With this small menu bar app, you can give Claude a long task, close the lid and walk away.

**This is an early test version.** It has only been tried on one Mac so far (MacBook Air M4, macOS 27). Please say what happens on yours.

## Before you start

You need:
- a MacBook with macOS 13 or later
- the password of an administrator account on it (if you're the only person who uses your Mac, that's yours)
- [Claude Code](https://claude.com/claude-code) version 2.1.335 or later, in the terminal, in your code editor, or as the **Code** tab in the Claude desktop app

Not sure about your version? Update the Claude desktop app. If you use Claude Code in the terminal, run `claude update` there too.

If your company manages your Mac, it may block the app. Ask your IT team first.

## Install

It takes a few minutes. You don't need a GitHub account.

1. **[Download the app](../../releases/latest/download/ClaudeisMetaba2.dmg)**, then open **ClaudeisMetaba2.dmg** from your Downloads folder. (Use this link, not the green **Code** button on this page.)
2. In the window that opens, drag **ClaudeisMetaba2** onto the **Applications** folder.
3. Open **ClaudeisMetaba2** from your Applications folder. macOS shows this warning. Click **Done**, not the blue **Move to Trash** button.

   <img src="images/warning.png" width="290" alt="The macOS warning: ClaudeisMetaba2 Not Opened, with a blue Move to Trash button and a gray Done button">
4. Open **System Settings → Privacy & Security** and scroll down. Next to "ClaudeisMetaba2 was blocked", click **Open Anyway** and confirm. macOS may ask for your password or fingerprint.
5. In the window that opens, click **Set up** and type your Mac password.

   <img src="images/welcome.png" width="520" alt="The welcome window, which lists what setting up will do, with Not now and Set up buttons">
6. Click the moon icon at the top right of your screen and choose **While Claude works**. That's it.

**Why the warning?** Apple checks apps only from paid developer accounts, and this free test version doesn't have one. macOS shows a warning like this for every such app. Only continue if you trust the person who sent you here. All of the app's code is on this page for anyone to check. Older versions of macOS word the warning differently, but the steps are the same.

macOS may also tell you that a background item was added. That's how the app opens when you log in.

### Check that it works

1. Give Claude Code a task that takes a few minutes. The icon changes to a full cup.
2. Close the lid for a minute, then open it. Claude should have kept going.

If it didn't, see [If something goes wrong](#if-something-goes-wrong).

## Use it

Click the icon at the top right of your screen and pick one. **While Claude works** is the one to leave on.

<img src="images/menu.png" width="340" alt="The app's menu, with While Claude works ticked">

| Choice | What happens when you close the lid |
|---|---|
| **Off** | Your Mac sleeps, as usual |
| **While Claude works** | Your Mac stays awake until about 5 minutes after Claude finishes, then sleeps |
| **Always on** | Your Mac stays awake for 1 hour, 2 hours, or until you turn it off, whether or not Claude is working |

When **Always on** ends, or you restart your Mac, the app goes back to your last choice of **Off** or **While Claude works**.

| Icon | | Meaning |
|---|---|---|
| <img src="images/icon-off.png" width="36" alt="Moon"> | Moon | Off |
| <img src="images/icon-idle.png" width="36" alt="Empty cup"> | Empty cup | On, but your Mac can sleep: Claude isn't working, the battery is low, or the Mac is too hot |
| <img src="images/icon-awake.png" width="36" alt="Full cup"> | Full cup | Your Mac is being kept awake |
| <img src="images/icon-fix.png" width="36" alt="Warning triangle"> | Warning triangle | Something needs fixing. Click it: the first line says what, and **Fix setup…** often solves it |

The first line of the menu always says what the app is doing and why.

## Good to know

**Keeping your Mac safe**
- **Bags and heat:** a working Mac gets warm. Choose **Off** before you put it in a bag, unless you really need Claude to keep going.
- **Battery:** below 20%, the app lets your Mac sleep. It starts again when you plug in or reach 25%.
- **Too hot:** the app also lets your Mac sleep if macOS says it's overheating. If the lid is closed, your Mac then stays asleep until you open it.
- **Lock screen:** in **System Settings → Lock Screen**, set "Require password" to **Immediately**, so nobody can open the lid and use your Mac.
- **Shared Macs:** set the app up in one account only. Two accounts using it at once get in each other's way.

**When Claude may still stop**
- **No internet:** Claude needs it. If you lose your Wi-Fi, Claude may stop, and you may have to ask it to continue.
- **Claude is waiting for you:** if Claude asks for your approval, your Mac stays awake for about 35 minutes, then sleeps.
- **One very long step:** the same limit applies if Claude runs a single command for longer than that. Use **Always on** for those.
- **Chat and Cowork:** the app only notices Claude Code running on this Mac. For anything else, use **Always on**.

**When your Mac may stay awake longer than you expect**
- **Several sessions:** your Mac waits until all of them have finished.
- **Background work:** if Claude leaves something running, your Mac can stay awake for up to 6 hours after Claude's last activity.

## If something goes wrong

| Problem | Try this |
|---|---|
| You clicked **Move to Trash** | Drag the app to Applications again from the file you downloaded, then carry on from step 3 |
| There's no **Open Anyway** button | Open the app again first, then go straight back to Privacy & Security |
| You can't see the icon | Your menu bar may be full, or the notch may hide it. Quit an app or two that have icons there |
| Claude Code shows a warning about "Interrupt" when it starts | Your Claude Code is older than 2.1.335. Run `claude update` in the terminal |
| Your Mac slept while Claude was working | Check that **While Claude works** is ticked, then read [When Claude may still stop](#good-to-know). The last lines of the activity log say why it slept |
| Your Mac won't sleep | Look at the first line of the menu to see why, or choose **Off** |
| Your Mac shut down or restarted by itself while it was being kept awake | Log in once. Normal sleep comes back when the app opens. Until then, your Mac may stay awake with the lid closed |
| Your Mac won't sleep and the app is gone | Open the Terminal app, paste `sudo pmset -a disablesleep 0`, press Return and type your password |
| You put the app in the Trash without using **Remove** | [Install](#install) it again, then choose **Remove** from its menu |
| "Claude Code's settings file couldn't be changed" or "its settings file has a mistake" | Ask Claude Code: "Check that ~/.claude/settings.json is valid JSON, and fix it." Then choose **While Claude works** again |
| "Can't see Claude: setup needs fixing" | Choose **While Claude works** again. This can happen after you put back an old copy of Claude Code's settings |
| "Can't see Claude: its hooks are turned off" | Ask Claude Code: "Remove disableAllHooks from ~/.claude/settings.json." On a company Mac, check with your IT team first |

**Still stuck?** Choose **Copy activity log** from the menu and paste it into a message to the person who shared the app with you. You can also [report a problem](../../issues/new/choose) here. That needs a free GitHub account, and anyone can read what you post.

## Privacy

The app sends nothing anywhere and has no tracking. It never opens your conversations.

Claude Code tells the app when a session starts working, uses a tool or stops. Those messages come from Claude Code with extra details in them, such as what you typed. The app reads only what it needs to know if Claude is busy, and forgets the rest straight away.

Everything it saves stays on your Mac, in `~/Library/Application Support/ClaudeisMetaba2`:
- for each session: its ID, the ID of the Claude program running it, whether it's working, and when it last changed
- an activity log: when your Mac was kept awake and why

## What it changes on your Mac

- **A permission** to run two commands without your password: lid sleep on, and lid sleep off. Other programs in your account can use those two as well, but it allows nothing else.
- **A few lines in Claude Code's settings** (`~/.claude/settings.json`). Your other settings stay as they are, and a backup is saved next to the file first.
- **A login item**, so it opens when you log in.

If the app crashes, it restarts by itself and puts normal sleep back.

## Update

There are no automatic updates yet. New versions appear on the [releases page](../../releases), which also says what changed. To see which version you have, click the app once in your Applications folder and press ⌘I.

1. Choose **Quit** from the app's menu.
2. Do steps 1 to 4 of [Install](#install) again. When macOS asks, choose **Replace**.

The icon comes back by itself, and you don't need to set it up again.

## Remove

Choose **Remove ClaudeisMetaba2…** from the menu, click **Remove** and type your password. Don't just drag the app to the Trash, because that leaves its permission and settings behind.

This moves the app to the Trash and undoes everything listed in [What it changes on your Mac](#what-it-changes-on-your-mac). The backups of Claude Code's settings stay, in case you need them. They're in the hidden `.claude` folder in your home folder, with names starting `settings.json.backup-claudeismetaba2`, and you can delete them.

## For developers

It's written in Swift, with no dependencies. [CONTRIBUTING.md](CONTRIBUTING.md) explains how it works and how to build, test and release it.

## License

[MIT](LICENSE). Free to use and change, with no warranty.

ClaudeisMetaba2 is an independent project. It isn't made or endorsed by Anthropic. Claude is a product of Anthropic.

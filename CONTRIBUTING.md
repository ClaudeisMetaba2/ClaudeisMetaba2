# Working on ClaudeisMetaba2

Problems and ideas are welcome as [issues](../../issues/new/choose). For anything bigger than a small fix, please open an issue before you write code.

## How it works

```mermaid
flowchart LR
    C[Claude Code] -- "hook: started, used a tool, stopped" --> H[claude-hook]
    H -- "one small file per session" --> S[(sessions folder)]
    S --> A[Menu bar app]
    B[Battery, heat, lid] --> A
    A -- "sudo pmset disablesleep 1 or 0" --> M[macOS sleep]
```

1. Setup adds six [Claude Code hooks](https://code.claude.com/docs/en/hooks) to `~/.claude/settings.json`: `UserPromptSubmit`, `PreToolUse`, `Stop`, `StopFailure`, `Interrupt` and `SessionEnd`.
2. Each hook runs `claude-hook`, which writes `<state> <Claude's process id> <time>` to a file named after the session. It prints nothing and always succeeds, so it can't get in Claude's way.
3. The app checks when that folder or the lid changes, and every 10 seconds. `Policy` decides whether to stay awake, and `Controller` applies it.

### Why it's built this way

| Decision | Reason |
|---|---|
| `pmset disablesleep` | It's the only setting that overrides the lid. `caffeinate` and power assertions don't |
| A sudoers rule for two exact commands | `disablesleep` needs root. This avoids a password prompt every time and allows nothing else |
| `launchd` runs the app | macOS remembers `disablesleep` even after a restart. After a crash, `launchd` restarts the app, which puts normal sleep back. After a forced restart, that happens when the user logs in |
| No waking up again after overheating with the lid closed | macOS wakes briefly by itself. In a bag, that would start the heating again |
| Setup and removal happen inside the app | The people using it shouldn't need Terminal |
| The helper is copied to Application Support | Claude's settings keep working if the app is moved or updated |
| A JSON editor of our own | It keeps the order and the exact text of every value in the user's settings file, though spacing may change. It refuses anything that isn't strict JSON, as Claude Code does, rather than guessing |
| Claude Code 2.1.335 or later | `Interrupt` was added then. Older versions ignore it but show a warning at start, and the app notices a cancelled turn late |

The time, battery and heat limits are at the top of `Policy` in [Policy.swift](Sources/Shared/Policy.swift). If you change one, update the README too.

### Where things are

| Path | What's there |
|---|---|
| `Sources/Shared` | The rules, session files and hook messages, used by both the app and the helper |
| `Sources/App` | The menu, the welcome window, setup and removal, and the code that controls sleep |
| `Sources/Hook` | `claude-hook` |
| `Tests` | Automatic tests, and tests that run on a real Mac |
| `scripts` | Building, the app icon and the guide's pictures |

## Build and test

You need a Mac with Apple's Command Line Tools (`xcode-select --install`). You don't need Xcode.

```bash
scripts/build.sh        # builds the app and the disk image into build/
scripts/test.sh         # tests the rules, the settings editor and the setup files
Tests/package_test.sh   # tests the built app and the disk image
Tests/privacy_test.sh   # checks that nothing about you or your Mac would be shared
```

These don't change anything outside the project folder. On an Apple silicon Mac, `package_test.sh` tries the Intel version too if Rosetta is installed, and says so if it isn't.

The next ones use the app installed on your Mac. Install it and click **Set up** once first, and keep a Claude Code session working while they run.

```bash
scripts/update-installed.sh          # replaces the installed app with your build
Tests/check_install.sh               # shows what the installed app is doing, and changes nothing
Tests/live_test.sh                   # crashes, quits and reopens the installed app
Tests/lid_sleep_test.sh result.log   # start it, close the lid for 3 minutes, then read result.log
```

If you change the welcome window or the menu, run `scripts/pictures.sh` to remake the guide's pictures. `images/warning.png` is a real screenshot, so replace that one by hand. Then run `scripts/pictures.sh --clean images/warning.png`, because screenshots carry details of the screen they were taken on.

## Release a new version

1. Raise `version` in [AppInfo.swift](Sources/Shared/AppInfo.swift).
2. Run everything in [Build and test](#build-and-test), including the lid test.
3. Commit and push, then push a tag with a short note on what changed:

   ```bash
   git tag -a v0.4 -m "0.4" -m "What changed" && git push origin v0.4
   ```

   GitHub then builds the app, runs the automatic tests and publishes the release. See [release.yml](.github/workflows/release.yml).
4. Download it from the README's link in a private browser window and install it as a new user would.

Keep the file name `ClaudeisMetaba2.dmg`, and don't mark the release as a pre-release. The README's download link depends on both.

To publish without your name, set a neutral `user.name` and `user.email` for this project with `git config` before you commit.

If a release turns out to be broken, delete it on GitHub. The download link then goes back to the previous version.

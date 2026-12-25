<p align="center"><img src="docs/icon.png" width="128" alt="Wickmeter icon"></p>

<h1 align="center">Wickmeter</h1>

<p align="center"><b>Watch your day burn down, not slip away.</b><br>
Your daily time budget as a burning ring in the macOS menu bar. Small, private, free.</p>

<p align="center">
  <a href="https://github.com/rajucs/wickmeter/releases"><b>Download for macOS</b></a>
  · macOS 13 or later · Apple silicon and Intel · Free and open source
</p>

<p align="center"><img src="docs/menubar.png" width="330" alt="The menu bar item: yellow, orange and red"></p>

It is easy to lose track of a day: a client has four hours, you meant to study for two, an AI coding session
keeps going. A time tracker you have to open does not help. Wickmeter keeps the number in the menu bar, so you
see it without looking for it.

Why the name: before clocks, people told time with a candle. You could see how much was left. Wickmeter does the
same with your day: the ring in the menu bar burns away as you work, and its flame goes out when your time is up.

<p align="center">
  <img src="docs/popover.png" width="300" alt="Today: countdown, timer, timeline and projects">
  <img src="docs/stats.png" width="300" alt="Stats: month calendar, totals and projects">
</p>

## What you get

- **A live countdown**: yellow, orange in the last 30 minutes, red past the limit.
- **A simple timer**: Start, Pause, Stop and a label for what you are working on.
- **Honest numbers**: it pauses itself after 30 minutes without keyboard or mouse, and sleep is not counted.
- **Reminders** before and after the limit, so overtime does not happen by accident.
- **Add time** for calls, phone testing and other work away from the Mac.
- **Optional Claude Code tracking**: your coding sessions count without pressing Start.
- **A day timeline**: one bar, a colour per project.
- **Project budgets**: give a project its own daily minutes and, if you like, put its countdown in the menu bar.
- **This month at a glance**: calendar heatmap, total, average, days over the limit and time per project.
- **Your choice of reminder sounds**.
- **Private by design**: no account, no network, no analytics.

## Install

1. Download `Wickmeter-<version>.zip` from [Releases](https://github.com/rajucs/wickmeter/releases).
2. Unzip it and drag **Wickmeter.app** into your **Applications** folder.
3. Open it. Later you can also open it with Spotlight: press **⌘ Space** and type **Wickmeter**.

To update, quit Wickmeter, then replace the app in Applications with the new one. Your data is kept.

**Coming from Stintbar** (the earlier name of this app)? Quit Stintbar, open Wickmeter once and your data is
copied over. Then delete Stintbar.app, allow notifications again and turn on **Launch at login** again.

### The first time macOS will block it

This early version is not notarized by Apple, so macOS says it cannot verify the app. You only do this once:

- **macOS 15 and later:** click **Done** on the warning, open **System Settings › Privacy & Security**,
  scroll down and click **Open Anyway**.
- **macOS 13 and 14:** right-click (or Control-click) Wickmeter in Applications, choose **Open**, then **Open**.

If you prefer not to run an app that is not notarized, [build it yourself](#build-from-source).

Wickmeter has no Dock icon or window. **Look for a small flame on a ring and `4:00` at the right of the menu bar.**

## First five minutes

1. **Allow notifications** when asked. Without them there are no reminders.
2. Click the countdown, then **Settings**:
   - set your **Daily limit** (default 4 hours);
   - turn on **Launch at login**, so you never forget to start it;
   - if you use Claude Code, turn on **Claude Code** under Automatic tracking.
3. Click **Done**, type a label and press **Start**.

## Using it

| You want to | Do this |
|---|---|
| Start working | Type a label (optional), press **Start**. A dot beats next to the countdown. |
| Take a break | **Pause**, then **Start** to continue. |
| Switch to another task | **Stop**, type the new label, **Start**. (Editing the label while running renames the current block.) |
| Add work done away from the Mac | **+15**, **+30**, or type minutes and press **Add**. |
| Set a budget for a project | Under **Projects today**, open **⋯** and pick the minutes. **Show in the menu bar** pins it. |
| See this month | Open the **Stats** tab. |
| Correct a mistake | Type a negative number, such as `-30`, and press **Add**. It reduces the time you added by hand. |

One timer runs at a time.

**Projects:** for the timer, the project is the part of the label before a colon (`Client A: homepage` belongs to
`Client A`). For Claude Code, it is the name of the project's folder. The same name joins the two.

## Settings

| Setting | What it does |
|---|---|
| Daily limit | Your budget for one day, in steps of 15 minutes. |
| Remind at | Minutes at which to notify you, such as `60, 120, 180`. Empty means automatic: 1h, 2h, 3h, 30 minutes before the limit, and the limit. |
| After the limit, every | Repeat the reminder while you are over (or never). |
| Reminder sound, Time is up sound | Default, none, or a macOS system sound. Default follows Focus modes; a named sound plays even during Do Not Disturb. |
| New day starts at | For night owls: work before this hour belongs to the day before. |
| Theme | System, light or dark. |
| Launch at login | Start Wickmeter with your Mac. Move the app to Applications first. |
| Claude Code | Count Claude Code sessions automatically. Off by default. |
| Only projects containing… | Count only project folders in `~/.claude/projects` whose name contains this text. Press Return to apply. |

## How time is counted

- **Timer:** the time between Start and Pause or Stop. After 30 minutes without keyboard or mouse (or while the
  Mac sleeps) it pauses at your last activity. If you were in a long call, use **Add time**.
- **Claude Code:** messages closer together than 30 minutes form one block. Longer pauses are not counted, and a
  block that is still active counts up to now. These blocks are listed as **Auto**.
- **Both at once:** overlapping time is counted only once.
- Work on two projects at once counts in each project, but only once in the day's total.
- Claude Code deletes old logs. Wickmeter keeps each day's totals (not the logs) on your Mac.

## Privacy

- No account, no network connections, no analytics.
- Your data stays in `~/Library/Application Support/Wickmeter/` (`data.json`, `settings.json` and `history.json`).
- Claude Code tracking is off until you turn it on. It takes **only the timestamps** from the session logs; the
  conversation text is never kept, shown or sent anywhere.
  The code that does this is one short file:
  [ClaudeCodeLogs.swift](Sources/WickmeterCore/ClaudeCodeLogs.swift).

## Troubleshooting

**I don't see anything after opening it.** Look at the right side of the menu bar. On a MacBook with a notch and
many icons, macOS may hide some: quit a few other menu-bar apps.

**No reminders.** Open **Settings › Notification settings…** and allow notifications. A Focus mode such as
Do Not Disturb also hides them.

**Claude Code time is zero.** Check that **Claude Code** is on, and clear the project filter to see whether it
excludes everything. New activity shows within half a minute.

**Launch at login does not stick.** Move the app to Applications, open it from there and turn it on again.
You may have to allow it in **System Settings › General › Login Items**.

## Update or uninstall

**Update:** quit Wickmeter and replace the app with the new one. Your data is kept.

**Uninstall:** turn off **Launch at login**, press **Quit Wickmeter**, delete the app, and delete
`~/Library/Application Support/Wickmeter/` if you also want to remove your data.

## Build from source

Needs Xcode. No third-party packages.

```
git clone https://github.com/rajucs/wickmeter
cd wickmeter
sh scripts/build-app.sh install   # builds and copies to /Applications
swift test                        # tests
sh scripts/release.sh             # universal zip in build/, publishes nothing
```

`timebox.py` is the earlier command-line prototype (`python3 -m unittest -q` runs its tests).

## Feedback

Found a bug or missing something? [Open an issue](https://github.com/rajucs/wickmeter/issues).

## License

[MIT](LICENSE)

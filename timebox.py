#!/usr/bin/env python3
"""claude-timebox: a daily time budget for Claude Code sessions, with desktop reminders.

It reads ONLY the timestamps of your Claude Code session logs (~/.claude/projects/**/*.jsonl),
never the conversation text, and counts how long you worked today:

  * events closer together than GAP minutes belong to one block of work;
  * a gap longer than GAP minutes ends the block (that pause is not counted);
  * a block that is still running counts up to "now";
  * time you spent away from Claude (phone tests, calls) can be added with `timebox.py add 45`.

Commands: status | check | add MINUTES | install | uninstall | config
Standard library only, Python 3.8+.
"""
import argparse
import datetime as dt
import glob
import json
import os
import plistlib
import re
import subprocess
import sys

HOME = os.path.expanduser("~")
STATE_DIR = os.path.join(HOME, ".claude-timebox")
CONFIG_PATH = os.path.join(STATE_DIR, "config.json")
STATE_PATH = os.path.join(STATE_DIR, "state.json")
PLIST_LABEL = "com.claude-timebox.check"
PLIST_PATH = os.path.join(HOME, "Library", "LaunchAgents", PLIST_LABEL + ".plist")

DEFAULTS = {
    "limit_minutes": 240,                 # the daily budget
    "gap_minutes": 30,                    # a longer pause ends a block
    "remind_at_minutes": [60, 120, 180, 210, 240],
    "overtime_every_minutes": 30,         # after the limit: remind again every N minutes
    "project_filter": "",                 # only project folders whose name contains this (empty = all)
    "projects_dir": "",                   # default: $CLAUDE_CONFIG_DIR/projects or ~/.claude/projects
}

TS = re.compile(r'"timestamp"\s*:\s*"([^"]+)"')


# ----------------------------------------------------------------------------- pure logic

def load_json(path, default):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def save_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=2)


def load_config():
    cfg = dict(DEFAULTS)
    cfg.update(load_json(CONFIG_PATH, {}))
    return cfg


def counted_minutes(events, now, gap_minutes=30):
    """Minutes of work in `events` (datetimes of ONE day). A block still running at `now` counts up to now."""
    ev = sorted(events)
    if not ev:
        return 0.0
    gap = gap_minutes * 60
    total = 0.0
    start = last = ev[0]
    for t in ev[1:]:
        if (t - last).total_seconds() > gap:
            total += (last - start).total_seconds()
            start = t
        last = t
    if 0 <= (now - last).total_seconds() <= gap:   # session still warm: count up to now
        last = now
    total += (last - start).total_seconds()
    return total / 60.0


def due_reminders(used, cfg, already):
    """Which reminders should go out now. `already` = thresholds (minutes) sent today. Returns (message_minutes, new_keys)."""
    limit = cfg["limit_minutes"]
    keys = [m for m in cfg["remind_at_minutes"] if used >= m and m not in already]
    every = cfg["overtime_every_minutes"]
    if every and used >= limit + every:
        k = limit + int((used - limit) // every) * every
        if k not in already:
            keys.append(k)
    return (max(keys) if keys else None), keys


def fmt(minutes):
    m = int(round(abs(minutes)))
    return "%dh %02dm" % (m // 60, m % 60)


def summary(used, limit):
    left = limit - used
    if left >= 0:
        return "Today %s of %s. %s left." % (fmt(used), fmt(limit), fmt(left))
    return "Today %s of %s. Over by %s." % (fmt(used), fmt(limit), fmt(-left))


# ----------------------------------------------------------------------------- reading the logs

def projects_dir(cfg):
    if cfg["projects_dir"]:
        return os.path.expanduser(cfg["projects_dir"])
    base = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(HOME, ".claude")
    return os.path.join(base, "projects")


def todays_events(cfg, now):
    """Timestamps (local time) of today's session activity. Only the timestamp field is read."""
    day = now.date()
    midnight = dt.datetime.combine(day, dt.time.min).timestamp()
    out = []
    root = projects_dir(cfg)
    for folder in glob.glob(os.path.join(root, "*")):
        if cfg["project_filter"] and cfg["project_filter"] not in os.path.basename(folder):
            continue
        for path in glob.glob(os.path.join(folder, "**", "*.jsonl"), recursive=True):
            try:
                if os.path.getmtime(path) < midnight:
                    continue
                with open(path, errors="ignore") as f:
                    for line in f:
                        m = TS.search(line)
                        if not m:
                            continue
                        try:
                            t = dt.datetime.fromisoformat(m.group(1).replace("Z", "+00:00")).astimezone()
                        except ValueError:
                            continue
                        if t.date() == day:
                            out.append(t)
            except OSError:
                continue
    return out


def extra_minutes(day):
    return float(load_json(STATE_PATH, {}).get("extra", {}).get(str(day), 0))


def used_today(cfg, now=None):
    now = now or dt.datetime.now().astimezone()
    return counted_minutes(todays_events(cfg, now), now, cfg["gap_minutes"]) + extra_minutes(now.date())


# ----------------------------------------------------------------------------- notifications

def notify(title, message):
    if sys.platform == "darwin":
        script = 'display notification %s with title %s sound name "Glass"' % (json.dumps(message), json.dumps(title))
        subprocess.run(["osascript", "-e", script], check=False)
    elif sys.platform.startswith("linux"):
        subprocess.run(["notify-send", title, message], check=False)
    else:
        print("%s: %s" % (title, message))


# ----------------------------------------------------------------------------- commands

def cmd_status(_args):
    cfg = load_config()
    print(summary(used_today(cfg), cfg["limit_minutes"]))


def cmd_check(_args):
    cfg = load_config()
    now = dt.datetime.now().astimezone()
    used = counted_minutes(todays_events(cfg, now), now, cfg["gap_minutes"]) + extra_minutes(now.date())
    state = load_json(STATE_PATH, {})
    today = str(now.date())
    sent = state.get("sent", {})
    already = sent.get(today, [])
    top, keys = due_reminders(used, cfg, already)
    if top is not None:
        over = used >= cfg["limit_minutes"]
        notify("Claude Timebox: time is up" if over else "Claude Timebox", summary(used, cfg["limit_minutes"]))
        state["sent"] = {today: sorted(set(already + keys))}   # keeps today only
        save_json(STATE_PATH, state)


def cmd_add(args):
    state = load_json(STATE_PATH, {})
    today = str(dt.date.today())
    extra = state.setdefault("extra", {})
    extra = {today: float(extra.get(today, 0)) + args.minutes}
    state["extra"] = extra
    save_json(STATE_PATH, state)
    print("Added %d min. %s" % (args.minutes, summary(used_today(load_config()), load_config()["limit_minutes"])))


def cmd_config(_args):
    if not os.path.exists(CONFIG_PATH):
        save_json(CONFIG_PATH, DEFAULTS)
    print(CONFIG_PATH)


def cmd_install(args):
    if sys.platform != "darwin":
        sys.exit("install is macOS only (launchd). On Linux, run `python3 timebox.py check` from cron every 5 minutes.")
    cfg = dict(DEFAULTS)
    cfg.update(load_json(CONFIG_PATH, {}))
    if args.limit:
        cfg["limit_minutes"] = args.limit
        cfg["remind_at_minutes"] = sorted({m for m in [60, 120, 180, args.limit - 30, args.limit] if 0 < m <= args.limit})
    if args.filter is not None:
        cfg["project_filter"] = args.filter
    save_json(CONFIG_PATH, cfg)
    plist = {
        "Label": PLIST_LABEL,
        "ProgramArguments": [sys.executable, os.path.abspath(__file__), "check"],
        "StartInterval": 300,
        "RunAtLoad": True,
        "StandardErrorPath": os.path.join(STATE_DIR, "error.log"),
    }
    os.makedirs(os.path.dirname(PLIST_PATH), exist_ok=True)
    with open(PLIST_PATH, "wb") as f:
        plistlib.dump(plist, f)
    uid = str(os.getuid())
    subprocess.run(["launchctl", "bootout", "gui/" + uid, PLIST_PATH], check=False, capture_output=True)
    r = subprocess.run(["launchctl", "bootstrap", "gui/" + uid, PLIST_PATH], capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("launchctl failed: " + r.stderr.strip())
    print("Installed: checks every 5 minutes. Limit %s. Config: %s" % (fmt(cfg["limit_minutes"]), CONFIG_PATH))


def cmd_uninstall(_args):
    if sys.platform == "darwin" and os.path.exists(PLIST_PATH):
        subprocess.run(["launchctl", "bootout", "gui/" + str(os.getuid()), PLIST_PATH], check=False, capture_output=True)
        os.remove(PLIST_PATH)
        print("Removed the background job. Your config and state in %s are kept." % STATE_DIR)
    else:
        print("Nothing to remove.")


def main(argv=None):
    p = argparse.ArgumentParser(prog="timebox", description="Daily time budget for Claude Code, with reminders.")
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("status", help="print today's time and what is left").set_defaults(fn=cmd_status)
    sub.add_parser("check", help="send a reminder if a threshold was just passed (run by the background job)").set_defaults(fn=cmd_check)
    a = sub.add_parser("add", help="add minutes worked away from Claude today")
    a.add_argument("minutes", type=int)
    a.set_defaults(fn=cmd_add)
    sub.add_parser("config", help="create and print the config file path").set_defaults(fn=cmd_config)
    i = sub.add_parser("install", help="macOS: check every 5 minutes in the background")
    i.add_argument("--limit", type=int, help="daily limit in minutes (default 240)")
    i.add_argument("--filter", help="only count project folders whose name contains this text")
    i.set_defaults(fn=cmd_install)
    sub.add_parser("uninstall", help="remove the background job").set_defaults(fn=cmd_uninstall)
    args = p.parse_args(argv)
    args.fn(args)


if __name__ == "__main__":
    main()

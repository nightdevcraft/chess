#!/usr/bin/env python3
"""Manage the seasonal event fields in the published chess configuration."""

import argparse
import fcntl
import json
import os
from pathlib import Path
import re
import stat
import tempfile
from datetime import date

CONFIG = Path("/var/www/nightdevcraft/chess/config.json")
EVENTS = {"halloween": ((10, 24), (11, 9)), "newyear": ((12, 20), (1, 10))}
SKIPPED = {("halloween", 2026)}


def calendar_date(value):
    if not isinstance(value, str) or not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", value):
        raise ValueError("expected a calendar date in YYYY-MM-DD format")
    return date.fromisoformat(value)


def parse_date(value):
    try:
        return calendar_date(value)
    except ValueError as error:
        raise argparse.ArgumentTypeError(str(error)) from error


def object_field(parent, name, prefix=""):
    value = parent.setdefault(name, {})
    if not isinstance(value, dict):
        raise ValueError(f"{prefix}{name} must be a JSON object")
    return value


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key: {key}")
        result[key] = value
    return result


def invalid_constant(value):
    raise ValueError(f"invalid JSON value: {value}")


def effective_window(event, override, today):
    try:
        start = calendar_date(override.get("from"))
        end = calendar_date(override.get("to"))
        if start <= end:
            return "custom", start <= today <= end
    except ValueError:
        pass
    start, end = EVENTS[event]
    year = today.year - int(end < start and (today.month, today.day) <= end)
    in_window = start <= (today.month, today.day) <= end
    if end < start:
        in_window = (today.month, today.day) >= start or (today.month, today.day) <= end
    return "built-in", in_window and (event, year) not in SKIPPED


def show_status(events, today):
    active = None
    for event in EVENTS:
        override = events.get(event, {})
        source, in_window = effective_window(event, override, today)
        mode = "off" if override.get("off") is True else source
        if active is None and mode != "off" and in_window:
            active = event
        print(f"{event}: {mode}; saved window: {override.get('from', '—')} … {override.get('to', '—')}")
    print(f"Active on {today}: {active or 'none'}")


def replace_config(path, config, original):
    # The temporary file is on the same filesystem so replace is atomic.
    fd, name = tempfile.mkstemp(dir=path.parent, prefix=".seasonal-config-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as output:
            json.dump(config, output, ensure_ascii=True, indent=2, allow_nan=False)
            output.write("\n")
            output.flush()
            created = os.fstat(output.fileno())
            if (created.st_uid, created.st_gid) != (original.st_uid, original.st_gid):
                os.fchown(output.fileno(), original.st_uid, original.st_gid)
            os.fchmod(output.fileno(), stat.S_IMODE(original.st_mode))
            os.fsync(output.fileno())
        os.replace(name, path)
        directory = os.open(path.parent, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(directory)
        finally:
            os.close(directory)
    finally:
        Path(name).unlink(missing_ok=True)


def run(args):
    path = args.config.resolve(strict=True)
    # A separate stable lock inode survives replacing the configuration file.
    with path.with_name(f".{path.name}.seasonal.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_SH if args.command == "status" else fcntl.LOCK_EX)
        with path.open(encoding="utf-8") as source:
            original = os.fstat(source.fileno())
            config = json.load(source, object_pairs_hook=unique_object, parse_constant=invalid_constant)
        if not isinstance(config, dict):
            raise ValueError("config must be a JSON object")
        if "version" in config and (type(config["version"]) is not int or config["version"] != 1):
            raise ValueError("unsupported config version")
        app = object_field(config, "app")
        events = object_field(app, "events", "app.")
        for event in EVENTS:
            if event in events and not isinstance(events[event], dict):
                raise ValueError(f"app.events.{event} must be a JSON object")

        if args.command == "status":
            show_status(events, args.on or date.today())
            return

        if args.command == "window":
            override = object_field(events, args.event)
            override.update({"from": args.start.isoformat(), "to": args.end.isoformat()})
        else:
            for event in EVENTS:
                object_field(events, event)["off"] = args.command == "off" or event != args.event
        config.setdefault("version", 1)
        replace_config(path, config, original)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=CONFIG, help=f"JSON path (default {CONFIG})")
    commands = parser.add_subparsers(dest="command", required=True)
    status = commands.add_parser("status", help="show saved windows and the effective event")
    status.add_argument("--on", type=parse_date, help="calendar date (default server local date)")
    window = commands.add_parser("window", help="set an inclusive date window")
    window.add_argument("event", choices=EVENTS)
    window.add_argument("start", type=parse_date)
    window.add_argument("end", type=parse_date)
    select = commands.add_parser("select", help="enable one event and disable the other")
    select.add_argument("event", choices=EVENTS)
    commands.add_parser("off", help="disable both events")
    args = parser.parse_args()
    if args.command == "window" and args.start > args.end:
        parser.error("window start must be on or before its end")
    try:
        run(args)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()

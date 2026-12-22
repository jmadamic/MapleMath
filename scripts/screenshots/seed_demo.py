#!/usr/bin/env python3
"""Loads demo players, a setup and dated leaderboards into Maple Math on a simulator,
for App Store screenshots. Dates are relative to now, spread over the last two weeks.

    python3 scripts/screenshots/seed_demo.py <simulator-udid>

The app must be installed on that simulator. Replaces its leaderboards, achievements and settings.
"""
import json
import subprocess
import sys
import uuid
from datetime import datetime, timedelta, timezone

BUNDLE = "com.maplemath.app"


def config(operations, tables=None, question_count=20, penalty=2.0, add=(0, 10)):
    return {
        "operations": operations,
        "addRange": {"lower": add[0], "upper": add[1]},
        "subtractRange": {"lower": 0, "upper": 10},
        "allowNegatives": False,
        "tables": tables or list(range(1, 13)),
        "multiplierRange": {"lower": 0, "upper": 12},
        "questionCount": question_count,
        "penaltySeconds": penalty,
    }


NINE = config(["multiply"], [9])
ADD = config(["add"], add=(0, 20))
MIX = config(["add", "subtract", "multiply"])


def run(days_ago, hour, player, cfg, kind, time=None, misses=0, score=None):
    when = (datetime.now(timezone.utc) - timedelta(days=days_ago)).replace(hour=hour, minute=(days_ago * 7) % 60, second=0, microsecond=0)
    entry = {
        "id": str(uuid.uuid4()).upper(),
        "date": when.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "playerName": player,
        "totalTime": time if time is not None else 60.0,
        "rawTime": (time - misses * 2.0) if (time is not None and kind == "timed") else (time or 60.0),
        "misses": misses,
        "penaltySeconds": 2.0 if kind == "timed" else 0,
        "config": cfg,
        "kind": kind,
    }
    if score is not None:
        entry["score"] = score
    return entry


RUNS = [
    # 9× table: the setup shown on the home screen
    run(12, 23, "Sam", NINE, "timed", 41.86, 3),
    run(9, 22, "Ava", NINE, "timed", 36.10, 1),
    run(6, 23, "Sam", NINE, "timed", 33.84, 2),
    run(4, 0, "Dad", NINE, "timed", 28.97, 0),
    run(2, 22, "Sam", NINE, "timed", 31.42, 1),
    run(1, 23, "Mum", NINE, "timed", 30.55, 0),
    run(8, 22, "Ava", NINE, "quiz", 140, 3, 17),
    run(3, 23, "Sam", NINE, "quiz", 155, 4, 16),
    run(5, 22, "Dad", NINE, "madMinute", 60, 1, 27),
    run(2, 23, "Sam", NINE, "madMinute", 60, 2, 24),
    run(1, 22, "Ava", NINE, "madMinute", 60, 0, 22),
    # Other setups so the leaderboards screen has some range
    run(10, 22, "Ava", ADD, "timed", 22.48, 0),
    run(7, 23, "Sam", ADD, "timed", 24.13, 1),
    run(3, 22, "Mum", MIX, "madMinute", 60, 1, 21),
    run(5, 23, "Sam", MIX, "quiz", 160, 2, 18),
]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    udid = sys.argv[1]
    data = subprocess.check_output(["xcrun", "simctl", "get_app_container", udid, BUNDLE, "data"], text=True).strip()
    support = f"{data}/Library/Application Support"
    subprocess.run(["mkdir", "-p", support], check=True)
    with open(f"{support}/leaderboards.json", "w") as f:
        json.dump(RUNS, f)
    # Gone, so the app credits achievements from the demo runs on its next launch.
    subprocess.run(["rm", "-f", f"{support}/achievements.json"], check=True)

    def defaults(*args):
        subprocess.run(["xcrun", "simctl", "spawn", udid, "defaults", "write", BUNDLE, *args], check=True)

    defaults("config.v1", "-data", json.dumps(NINE).encode().hex())
    defaults("players", "-array", "Sam", "Ava", "Mum", "Dad")
    defaults("playerName", "-string", "Sam")
    defaults("autoCheck", "-bool", "YES")
    defaults("voiceEnabled", "-bool", "NO")
    defaults("penaltyDefault.v2", "-bool", "YES")
    print(f"Seeded {len(RUNS)} runs and 4 players on {udid}")


if __name__ == "__main__":
    main()

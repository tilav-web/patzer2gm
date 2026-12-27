#!/usr/bin/env python3
"""Bazaning kunlik nusxasi, oxirgi 14 kunniki qoladi.

Server ishlab turganda ham xavfsiz: SQLite'ning o'z nusxalash usuli yozilayotgan
paytda ham butun nusxa beradi. Cron: /etc/cron.d/patzer2gm
"""

import datetime
import pathlib
import sqlite3

DATABASE = "/var/lib/docker/volumes/patzer2gm_data/_data/patzer2gm.db"
FOLDER = pathlib.Path("/opt/patzer2gm-backups")
KEEP = 14

FOLDER.mkdir(mode=0o700, exist_ok=True)
target = FOLDER / f"{datetime.date.today()}.db"
source = sqlite3.connect(f"file:{DATABASE}?mode=ro", uri=True)
copy = sqlite3.connect(target)
with copy:
    source.backup(copy)
copy.close()
source.close()
for old in sorted(FOLDER.glob("*.db"))[:-KEEP]:
    old.unlink()

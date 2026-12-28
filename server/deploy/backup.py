#!/usr/bin/env python3
"""Baza va rasmlarning kunlik nusxasi, oxirgi 14 kunniki qoladi.

Server ishlab turganda ham xavfsiz: pg_dump bir lahzadagi butun holatni oladi.
Har kuni systemd ishga tushiradi: patzer2gm-backup.timer. Tiklash: README.md
"""

import datetime
import pathlib
import subprocess

COMPOSE = pathlib.Path(__file__).resolve().parent.parent / "compose.yml"
FOLDER = pathlib.Path("/opt/patzer2gm-backups")
KEEP = 14


def save(name: str, *command: str) -> None:
    """Konteynerdagi buyruq chiqargan nusxani faylga yozadi."""
    target = FOLDER / name
    # Yarim yozilgan nusxa tayyor bo'lib ko'rinmasin.
    part = target.with_name(name + ".part")
    with part.open("wb") as file:
        subprocess.run(
            ["docker", "compose", "-f", str(COMPOSE), "exec", "-T", *command],
            stdout=file,
            check=True,
        )
    part.rename(target)


FOLDER.mkdir(mode=0o700, exist_ok=True)
today = datetime.date.today()
save(f"{today}.dump", "db", "pg_dump", "-U", "patzer2gm", "-Fc", "patzer2gm")
save(f"{today}.images.tar", "server", "tar", "-C", "/data", "-cf", "-", "images")
for pattern in ("*.dump", "*.images.tar"):
    for old in sorted(FOLDER.glob(pattern))[:-KEEP]:
        old.unlink()

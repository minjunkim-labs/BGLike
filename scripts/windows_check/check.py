"""Scenarios for the exported Windows game. Trial only."""
import hashlib
import os
from pathlib import Path
import shutil
import sys
import time
import traceback

from winio import OUT, Game, log, set_display

HERE = Path(__file__).parent
EXE = Path(os.environ["GAME_EXE"])
USER_DIR = Path(os.environ["APPDATA"]) / "game.dice.tactics"


def files(folder=None):
    for path in sorted((folder or USER_DIR).rglob("*")):
        if path.is_file() and "shader_cache" not in str(path):
            log("file", path, path.stat().st_size, hashlib.sha256(path.read_bytes()).hexdigest()[:12])


def keep(name, folder=None):
    """Copy the user folder (save, settings, log) into the results."""
    target = OUT / f"user_{name}"
    shutil.copytree(folder or USER_DIR, target, dirs_exist_ok=True, ignore=shutil.ignore_patterns("shader_cache"))


def boot():
    log("user folder before", USER_DIR.exists())
    game = Game(EXE)
    for second in (1, 3, 6):
        time.sleep(2)
        game.shot(f"boot_{second}")
    game.shot("boot_desktop", whole=True)
    log("title", game.title(), "client", game.client())
    files()
    keep("boot")
    log("close button")
    game.close()
    files()


if __name__ == "__main__":
    set_display(1920, 1080)
    failed = False
    for name in sys.argv[1:]:
        log("=== scenario", name)
        try:
            globals()[name]()
        except Exception:
            log(traceback.format_exc())
            failed = True
    sys.exit(failed)

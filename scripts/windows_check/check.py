"""Scenarios for the exported Windows game. Trial only."""
import hashlib
import os
from pathlib import Path
import shutil
import sys
import time
import traceback

from PIL import ImageChops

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


def fresh(lang=None, save=None, folder=None, tutorial=True):
    """Start from an empty user folder, with the language and save given."""
    folder = folder or USER_DIR
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    if lang:
        (folder / "settings.cfg").write_text(f'[settings]\n\nlanguage="{lang}"\n' + ("" if tutorial else "tutorial=false\n"), encoding="utf-8")
    if save:
        shutil.copy(HERE / "saves" / f"{save}.bin", folder / "save.bin")


def digest(folder=None):
    path = (folder or USER_DIR) / "save.bin"
    return hashlib.sha256(path.read_bytes()).hexdigest()[:12] if path.exists() else None


def press(game, x, y, wait=4):
    """Click a title button. Click again only when the picture did not change, and say so."""
    first = game.shot("_before").convert("L").crop((0, 0, 620, 700))
    for attempt in (1, 2):
        game.click(x, y, wait=wait)
        game.move(640, 560)
        time.sleep(0.5)
        now = game.shot("_after").convert("L").crop((0, 0, 620, 700))
        changed = sum(ImageChops.difference(first, now).point(lambda v: v > 40 and 255).histogram()[255:])
        log("press", (x, y), "attempt", attempt, "changed pixels", changed)
        if changed > 20000:
            return


def new_battle(game, tag):
    """Title to the first turn of the first battle."""
    game.shot(f"{tag}_01_title")
    press(game, 262, 328, wait=1)
    game.shot(f"{tag}_02_party")
    game.click(296, 330)
    game.click(640, 330)
    game.shot(f"{tag}_03_party_two")
    game.click(726, 562, wait=3)
    game.shot(f"{tag}_04_staging")
    log("save at staging", digest())
    game.click(1168, 652, wait=4)
    game.shot(f"{tag}_05_battle")


def play(lang, env=None, folder=None, exe=EXE):
    """A new game by mouse and keys: fight, close, and continue."""
    fresh(lang, folder=folder)
    game = Game(exe, env=env)
    time.sleep(4)
    new_battle(game, lang)
    before = digest(folder)
    game.click(396, 274, right=True)
    game.shot(f"{lang}_06_move_preview")
    game.click(396, 274, right=True, wait=2)
    log("save after move", before, "->", digest(folder))
    game.click(704, 390)
    game.shot(f"{lang}_07_aim")
    game.click(704, 390, wait=1)
    game.shot(f"{lang}_08_hit")
    time.sleep(3)
    log("save after attack", digest(folder))
    game.click(176, 676)
    game.click(176, 676, wait=2)
    game.move(640, 560)
    time.sleep(0.5)
    game.shot(f"{lang}_09_after_skill")
    game.tap("esc", wait=1)
    game.shot(f"{lang}_10_pause")
    game.tap("esc", wait=1)
    game.shot(f"{lang}_11_before_close")
    saved = digest(folder)
    files(folder)
    game.close()
    log("save before close", saved, "after close", digest(folder))
    keep(lang, folder)

    game = Game(exe, env=env)
    time.sleep(4)
    game.shot(f"{lang}_12_title_continue")
    press(game, 262, 301)
    game.shot(f"{lang}_13_continued")
    log("save after continue", digest(folder))
    game.click(1180, 674, wait=12)
    game.shot(f"{lang}_14_next_turns")
    log("killing the game without closing it")
    saved = digest(folder)
    game.proc.kill()
    game.wait_exit()
    game = Game(exe, env=env)
    time.sleep(4)
    press(game, 262, 301)
    game.shot(f"{lang}_15_continued_after_kill")
    log("save before kill", saved, "after", digest(folder))
    game.close()
    keep(f"{lang}_end", folder)
    files(folder)


def play_ko():
    play("ko")


def play_en():
    play("en")


def saves(lang):
    """Open each saved place with Continue."""
    for path in sorted((HERE / "saves").glob("*.bin")):
        fresh(lang, path.stem, tutorial=False)
        game = Game(EXE)
        time.sleep(4)
        press(game, 262, 301)
        game.shot(f"{lang}_save_{path.stem}")
        if "battle" in path.stem or "boss" in path.stem:
            game.click(1168, 652, wait=6)
            game.shot(f"{lang}_save_{path.stem}_started")
        game.close()
        keep(f"{lang}_save_{path.stem}")


def saves_ko():
    saves("ko")


def saves_en():
    saves("en")


def menus(lang):
    fresh(lang)
    game = Game(EXE)
    time.sleep(4)
    for index, name in enumerate(("settings", "help", "credits")):
        game.click(262, 380 + 52 * index, wait=1)
        game.shot(f"{lang}_menu_{name}")
        game.tap("esc", wait=0.6)
    game.shot(f"{lang}_menu_back")
    game.close()


def menus_ko():
    menus("ko")


def menus_en():
    menus("en")


def hangul():
    """The game folder and the Windows user folder both have Hangul and spaces in their paths."""
    base = Path("C:/Users/Public/민준")
    shutil.copytree(EXE.parent, base / "바탕 화면" / "BGLike 게임", dirs_exist_ok=True)
    roaming = base / "AppData" / "Roaming"
    roaming.mkdir(parents=True, exist_ok=True)
    play("ko", env={"APPDATA": str(roaming)}, folder=roaming / "game.dice.tactics",
         exe=base / "바탕 화면" / "BGLike 게임" / "BGLike.exe")


def window():
    """Settings by mouse: full screen and language. Then small desktops and another program in front."""
    fresh()
    game = Game(EXE)
    time.sleep(4)
    game.click(262, 380, wait=1)
    game.shot("win_01_settings_first_language")
    game.click(620, 280, wait=2)
    game.shot("win_02_full_settings", whole=True)
    log("full screen client", game.client())
    game.click(676, 567, wait=1)
    game.shot("win_03_full_language", whole=True)
    game.tap("esc", wait=1)
    log((USER_DIR / "settings.cfg").read_text(encoding="utf-8").split())
    new_battle(game, "win_full")
    game.close()
    game = Game(EXE)
    time.sleep(4)
    log("full screen after restart", game.client())
    game.shot("win_04_full_restart", whole=True)
    game.click(262, 405, wait=1)
    game.click(620, 280, wait=2)
    log("back to a window", game.client())
    game.shot("win_05_window_again", whole=True)
    game.close()
    fresh("ko")
    for size in ((1366, 768), (1280, 720)):
        set_display(*size)
        game = Game(EXE)
        time.sleep(4)
        log("window on a small desktop", size, game.client())
        game.shot(f"win_06_desktop_{size[0]}", whole=True)
        game.close()
    set_display(1920, 1080)


def marks():
    """Signs that the game fonts lack, in both languages."""
    for lang in ("ko", "en"):
        fresh(lang, tutorial=False)
        game = Game(EXE)
        time.sleep(4)
        press(game, 262, 328, wait=1)
        game.click(296, 330)
        game.shot(f"marks_{lang}_party")
        game.close()
        fresh(lang, "b_act2_battle", tutorial=False)
        game = Game(EXE)
        time.sleep(4)
        press(game, 262, 301)
        game.click(1168, 652, wait=0.3)
        for index in range(8):
            game.shot(f"marks_{lang}_turn_{index}")
            time.sleep(0.4)
        game.close()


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

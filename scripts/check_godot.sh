#!/usr/bin/env bash
set -euo pipefail
# The save test is the longest by far, so its two stage halves start first and the rest take whichever slot frees up.
# An entry may carry Godot user arguments after a space; the save test takes its share as "index/count".
tests=(
  "tests/combat_save_test.gd 0/2"
  "tests/combat_save_test.gd 1/2"
  tests/combat_{hud,hud_guidance,hud_camera,hud_presentation,hud_input,hud_portrait,hud_map,undo,tutorial,ai,turns,checks,actions,selection,snapshot,progression,loot,capture,feedback,preparation_save,growth,growth_screen,staging,dice_roll,group_rolls,warrior,warrior_upgrades,unique_warrior,unique_shared,unique_mage,archer,mage,oil,sound,cover,monster_stats}_test.gd
  tests/{save,hub,forge,screen_guide,title,help,pause,continue,ui_theme,readability,music,skill_card,shell_club,shell_club_screen,shell_club_battle}_test.gd
)
check_qa=true
if [ "$#" -gt 0 ]; then
  check_qa=false
  selected=()
  for arg in "$@"; do
    registered=false
    for test_script in "${tests[@]}"; do
      if [ "$arg" = "${test_script%% *}" ]; then
        registered=true
        break
      fi
    done
    if [ "$registered" != true ]; then
      printf 'Expected registered Godot test paths; omit arguments to run all tests.\n' >&2
      exit 2
    fi
    duplicate=false
    for existing in "${selected[@]+"${selected[@]}"}"; do
      if [ "$arg" = "$existing" ]; then
        duplicate=true
        break
      fi
    done
    if [ "$duplicate" != true ]; then
      selected+=("$arg")
    fi
  done
  tests=("${selected[@]}")
fi
source scripts/godot_environment.sh
godot="${GODOT:-$GODOT_BINARY}"
if [ -z "${GODOT:-}" ] && [ ! -x "$godot" ] && [[ "$GODOT_PLATFORM" == macos.* ]]; then
  macos_app_godot="${GODOT_MACOS_APP_BINARY:-/Applications/Godot.app/Contents/MacOS/Godot}"
  if [ -x "$macos_app_godot" ]; then
    godot="$macos_app_godot"
  fi
fi
if [ -z "${GODOT:-}" ] && [ ! -x "$godot" ]; then
  path_godot=$(command -v godot 2>/dev/null || true)
  if [ -n "$path_godot" ] && [ -x "$path_godot" ]; then
    godot="$path_godot"
  fi
fi
if [ ! -x "$godot" ]; then
  printf 'Godot is missing: run make godot-install or set GODOT to the pinned editor executable.\n' >&2
  exit 1
fi
actual=$("$godot" --version)
case "$actual" in
  "$GODOT_VERSION.stable.official."*) ;;
  *) printf 'Godot mismatch: expected %s stable official, got %s\n' "$GODOT_VERSION" "$actual" >&2; exit 1 ;;
esac
printf 'Godot: %s\nCommit: %s\n' "$actual" "$(git rev-parse HEAD)"
# The tests read Korean screen text, but the game follows the OS language, which is English on CI.
# Godot exits 0 even when a script fails to parse, so the output decides.
log=$(mktemp "${TMPDIR:-/tmp}/godot.XXXXXX")
trap 'rm -f "$log"' EXIT
run_godot() {
  "$godot" --headless --language ko --path . "$@" 2>&1 | tee "$log"
  if grep -qE 'SCRIPT ERROR|Failed to load script' "$log"; then
    printf 'Godot script error during: %s\n' "$*" >&2
    exit 1
  fi
}
run_godot --import
run_godot --quit-after 2
if [ "$check_qa" = true ]; then
  for qa_script in tests/*_qa.gd; do
    [ -e "$qa_script" ] || continue
    run_godot --check-only --script "$qa_script"
  done
fi
rm -f "$log"
trap - EXIT
# Separate process groups let cancellation stop each owned test and its children.
# Each line is relayed as it arrives with the test name and elapsed time, so a cancelled job still shows where time went.
exec python3 - "$godot" "${tests[@]}" <<'PY'
import os
from pathlib import Path
import signal
import subprocess
import sys
import threading
import time

tests = iter(sys.argv[2:])
active = []
failed = []
status = 0
lock = threading.Lock()
def label(test):
    script, *arguments = test.split(" ")
    return " ".join([Path(script).stem, *arguments])
def say(name, started, text):
    with lock:
        print(f"[{name} {time.monotonic() - started:.0f}s] {text}", end="", flush=True)
def relay(name, started, process, lines):
    for line in process.stdout:
        lines.append(line)
        # A broken stdout must not stop draining, or Godot blocks on a full pipe.
        try:
            say(name, started, line if line.endswith("\n") else line + "\n")
        except (OSError, UnicodeError):
            pass
        # A runtime script error skips quit(), so Godot would wait until the CI job times out.
        if "SCRIPT ERROR" in line or "Failed to load script" in line:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except OSError:  # The group is already gone (macOS reports EPERM for a reaped leader).
                pass
spawning = False
deferred = False
def cancel(_signal, _frame):
    global deferred
    # A signal between starting a test and registering it would leave that test unstopped.
    if spawning:
        deferred = True
        return
    raise KeyboardInterrupt
signal.signal(signal.SIGTERM, cancel)
signal.signal(signal.SIGINT, cancel)
try:
    pending = True
    while pending or active:
        while pending and len(active) < 3:
            test = next(tests, None)
            if test is None:
                pending = False
                break
            script, *arguments = test.split(" ")
            name = label(test)
            started = time.monotonic()
            lines = []
            spawning = True
            process = subprocess.Popen([sys.argv[1], "--headless", "--language", "ko", "--path", ".", "--script", script,
                                        *(["--", *arguments] if arguments else [])],
                                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                       errors="replace", start_new_session=True)
            reader = threading.Thread(target=relay, args=(name, started, process, lines), daemon=True)
            active.append((test, process, reader, lines, started))
            spawning = False
            if deferred:
                raise KeyboardInterrupt
            say(name, started, "started\n")
            reader.start()
        for item in active[:]:
            test, process, reader, lines, started = item
            result = process.poll()
            if result is None:
                continue
            # Leftover children would hold the pipe open and outlive the check.
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            reader.join(timeout=5)
            output = "".join(lines)
            say(label(test), started, f"finished with exit code {result}\n")
            if reader.is_alive():
                # Unread output could still hold a script error, so it cannot pass.
                print(f"Godot output did not end during: --script {test}", file=sys.stderr)
                result = 1
            elif "SCRIPT ERROR" in output or "Failed to load script" in output:
                print(f"Godot script error during: --script {test}", file=sys.stderr)
                result = 1
            if result:
                failed.append(label(test))
                status = result if result > 0 else 128 - result
            active.remove(item)
        if active:
            time.sleep(0.02)
except KeyboardInterrupt:
    status = 130
finally:
    # Cancellation often sends a second signal (SIGINT, then SIGTERM); it must not cut cleanup short.
    signal.signal(signal.SIGINT, signal.SIG_IGN)
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
    # The group may outlive an exited test process or ignore SIGTERM, so stop it either way.
    for _, process, _, _, _ in active:
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
    for _, process, _, _, _ in active:
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait()
    for _, _, reader, _, _ in active:
        if reader.is_alive():
            reader.join(timeout=1)
if failed:
    print(f"Failed Godot tests: {', '.join(failed)}", file=sys.stderr)
sys.exit(status)
PY

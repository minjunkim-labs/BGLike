"""Real mouse, keyboard, and screen capture on a Windows desktop session. Trial only."""
import ctypes as C
import ctypes.wintypes as W
import os
from pathlib import Path
import subprocess
import time

from PIL import ImageGrab

user = C.WinDLL("user32", use_last_error=True)
OUT = Path(os.environ.get("CHECK_OUT", "out"))
OUT.mkdir(parents=True, exist_ok=True)
VK = {"esc": 0x1B, "enter": 0x0D, "space": 0x20, "tab": 9, "left": 0x25, "up": 0x26, "right": 0x27, "down": 0x28, "f4": 0x73, "alt": 0x12}


class Mouse(C.Structure):
    _fields_ = [("dx", W.LONG), ("dy", W.LONG), ("data", W.DWORD), ("flags", W.DWORD), ("time", W.DWORD), ("extra", C.c_size_t)]


class Key(C.Structure):
    _fields_ = [("vk", W.WORD), ("scan", W.WORD), ("flags", W.DWORD), ("time", W.DWORD), ("extra", C.c_size_t)]


class Body(C.Union):
    _fields_ = [("mi", Mouse), ("ki", Key)]


class Input(C.Structure):
    _fields_ = [("type", W.DWORD), ("body", Body)]


def log(*parts):
    line = time.strftime("%H:%M:%S ") + " ".join(str(p) for p in parts)
    print(line, flush=True)
    with (OUT / "steps.txt").open("a", encoding="utf-8") as handle:
        handle.write(line + "\n")


def send(item):
    if user.SendInput(1, C.byref(item), C.sizeof(Input)) != 1:
        log("SendInput failed", C.get_last_error())


class DevMode(C.Structure):
    _fields_ = [("name", C.c_wchar * 32), ("spec", W.WORD), ("driver", W.WORD), ("size", W.WORD), ("extra", W.WORD),
                ("fields", W.DWORD), ("union", C.c_byte * 16), ("color", C.c_short), ("duplex", C.c_short), ("yres", C.c_short),
                ("tt", C.c_short), ("collate", C.c_short), ("form", C.c_wchar * 32), ("logpixels", W.WORD), ("bits", W.DWORD),
                ("width", W.DWORD), ("height", W.DWORD), ("rest", C.c_byte * 40)]


def set_display(width, height):
    user.SetProcessDpiAwarenessContext(C.c_void_p(-4))
    modes, index = set(), 0
    mode = DevMode()
    mode.size = C.sizeof(DevMode)
    while user.EnumDisplaySettingsW(None, index, C.byref(mode)):
        modes.add((mode.width, mode.height))
        index += 1
    log("display modes", sorted(modes))
    user.EnumDisplaySettingsW(None, -1, C.byref(mode))
    log("display now", mode.width, mode.height, "devmode", C.sizeof(DevMode))
    mode.width, mode.height, mode.fields = width, height, 0x80000 | 0x100000
    log("change display ->", user.ChangeDisplaySettingsW(C.byref(mode), 0), (user.GetSystemMetrics(0), user.GetSystemMetrics(1)))


class Game:
    """One run of the exported game."""

    def __init__(self, exe, args=(), env=None, wait=60):
        self.exe = Path(exe)
        self.start = time.time()
        self.proc = subprocess.Popen([str(self.exe), *args], cwd=str(self.exe.parent), env={**os.environ, **(env or {})})
        self.hwnd = None
        while time.time() - self.start < wait and self.proc.poll() is None and not self.hwnd:
            self.hwnd = self._find()
            time.sleep(0.1)
        log("launched", self.exe, list(args), "window", self.hwnd, f"after {time.time() - self.start:.1f}s", "exit", self.proc.poll())
        if self.hwnd:
            self.front()

    def _find(self):
        found = []

        @C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
        def visit(hwnd, _):
            pid = W.DWORD()
            user.GetWindowThreadProcessId(hwnd, C.byref(pid))
            if pid.value == self.proc.pid and user.IsWindowVisible(hwnd):
                found.append(hwnd)
            return True
        user.EnumWindows(visit, 0)
        return found[0] if found else None

    def title(self):
        text = C.create_unicode_buffer(256)
        user.GetWindowTextW(self.hwnd, text, 256)
        return text.value

    def front(self):
        # An Alt tap lets a background process move a window to the front.
        self.tap("alt")
        user.SetForegroundWindow(self.hwnd)
        time.sleep(0.3)

    def client(self):
        rect, point = W.RECT(), W.POINT(0, 0)
        user.GetClientRect(self.hwnd, C.byref(rect))
        user.ClientToScreen(self.hwnd, C.byref(point))
        return point.x, point.y, rect.right, rect.bottom

    def move(self, x, y):
        """x, y are pixels of the 1280x720 picture."""
        left, top, width, height = self.client()
        px, py = left + x * width / 1280, top + y * height / 720
        sw, sh = user.GetSystemMetrics(0), user.GetSystemMetrics(1)
        item = Input(0, Body(mi=Mouse(int(px * 65535 / (sw - 1)), int(py * 65535 / (sh - 1)), 0, 0x8001, 0, 0)))
        send(item)
        time.sleep(0.2)

    def click(self, x, y, right=False, wait=0.5):
        self.move(x, y)
        for flag in ((8, 16) if right else (2, 4)):
            send(Input(0, Body(mi=Mouse(0, 0, 0, flag, 0, 0))))
            time.sleep(0.08)
        time.sleep(wait)

    def tap(self, name, wait=0.3):
        vk = VK.get(name) or ord(name.upper())
        scan = user.MapVirtualKeyW(vk, 0)
        extended = 1 if name in ("left", "up", "right", "down") else 0
        for flag in (0, 2):
            send(Input(1, Body(ki=Key(vk, scan, flag | extended, 0, 0))))
            time.sleep(0.06)
        time.sleep(wait)

    def shot(self, name, whole=False):
        left, top, width, height = self.client()
        box = None if whole else (left, top, left + width, top + height)
        image = ImageGrab.grab(box)
        image.save(OUT / f"{name}.png")
        log("shot", name, image.size, "alive", self.proc.poll() is None, "front", user.GetForegroundWindow() == self.hwnd)
        return image

    def wait_exit(self, seconds=15):
        try:
            code = self.proc.wait(seconds)
        except subprocess.TimeoutExpired:
            code = None
        log("exit code", code)
        return code

    def close(self):
        """Press the window's close button the way Windows does."""
        user.PostMessageW(self.hwnd, 0x10, 0, 0)
        return self.wait_exit()

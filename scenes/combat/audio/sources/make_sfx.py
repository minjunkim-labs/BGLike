#!/usr/bin/env python3
"""전투·UI 효과음(#628)과 승리 곡(#1046)을 OGG로 쓴다.

발소리(흙·돌)·점프는 Kenney CC0 원본(kenney/ 폴더)을 잘라 다듬어 만든다.
전투 불능·착지(#558)와 CODEX_VARIANTS의 21종은 OpenAI Codex Sound로 만든 AI 효과음(codex_sound/ 폴더)의 크기만 맞춘다. 갈래도 각각 생성한 소리다.
타격·치명타(#1046)는 Kenney CC0 원본에 합성한 중간 음역(짧은 파열음, 나무·금속 울림)을 겹친다.
턴 신호·주사위·회복·방어막·함성·UI(#1046)는 나무·종·하프·뿔피리의 진동을 흉내 내 numpy로 합성한다(외부 샘플 없음).
빗나감과 물 발소리(#1046)는 합성음에 Kenney CC0 원본을 조금 섞는다. 환경음은 순환 잡음이다.
자주 나는 11개 cue(#630)는 원본(1번)에 갈래 `<cue>_2.ogg`, `<cue>_3.ogg`를 더한다.
Kenney만 쓰는 cue의 갈래는 같은 원본에서 결정적으로 만든다: 2번은 앞 8ms를 잘라 내고 2.5kHz 저역 통과, 3번은 앞 16ms를 잘라 내고 1.03배로 다시 샘플링한다.
합성 cue의 갈래는 씨앗과 높낮이만 바꾸고 크게 들리는 정도를 1번과 같게 맞춘다(각 함수 참고).

실행: python3 scenes/combat/audio/sources/make_sfx.py [cue ...]  (저장소 루트에서, numpy와 libvorbis가 든 ffmpeg 필요)
cue를 적으면 그 cue와 갈래만 쓴다. 적지 않으면 모두 다시 쓴다.
난수 씨앗을 고정해 다시 실행하면 같은 소리를 만든다. cue별 변수는 sfx_generation.json에 적는다.
kenney/impactWood_heavy_000.ogg는 #1046 전까지 hit_wood.ogg로 쓰던 원본이다.
원본과 출처는 THIRD_PARTY_NOTICES.md와 sfx_generation.json의 external에 있다.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

RATE = 44100
ROOT = Path(__file__).resolve().parents[4]
COMBAT = ROOT / "scenes/combat/audio"
UI = ROOT / "scenes/ui/audio"
MUSIC = ROOT / "scenes/audio/music"
KENNEY = Path(__file__).resolve().parent / "kenney"
CODEX_SOUND = Path(__file__).resolve().parent / "codex_sound"


VARIANT_TRIM = {2: 0.008, 3: 0.016}


def kenney(name, seconds, peak=0.8, variant=1):
    """Kenney 원본을 모노 44.1kHz로 읽어 seconds까지 자르고 끝을 줄여 정규화한다.

    variant 2·3(#630)은 같은 원본에서 만든 갈래다. 2번은 앞 8ms를 잘라 내고 2.5kHz 저역 통과, 3번은 앞 16ms를 잘라 내고 1.03배로 다시 샘플링한다.
    """
    path = KENNEY / f"{name}.ogg"
    data = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE),
                           "-f", "s16le", "-"], check=True, capture_output=True).stdout
    x = np.frombuffer(data, dtype=np.int16).astype(float) / 32768.0
    if variant > 1:
        x = x[int(RATE * VARIANT_TRIM[variant]):]
        if variant == 2:
            x = lowpass(x, 2500)
        else:
            x = np.interp(np.arange(0, len(x) - 1, 1.03), np.arange(len(x)), x)
    x = x[:int(RATE * seconds)]
    tail = min(len(x) // 3, int(RATE * 0.04))
    x[-tail:] *= np.linspace(1, 0, tail)
    return norm(x, peak)


def codex_sound(name, gain):
    """Codex Sound로 만들어 다듬은 원본(#558)을 모노 44.1kHz로 읽어 gain dB만 바꾼다. 만든 법은 sfx_generation.json의 codex_sound에 있다."""
    data = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(CODEX_SOUND / f"{name}.flac"), "-ac", "1",
                           "-ar", str(RATE), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(data, dtype=np.float32).astype(float) * 10 ** (gain / 20)


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def norm(x, peak=0.8):
    return x / max(1e-9, np.abs(x).max()) * peak


# --- 합성 도구 (#1046)

def samples(seconds):
    return int(round(seconds * RATE))


def clock(seconds):
    return np.arange(samples(seconds)) / RATE


def hiss(seconds, seed):
    return np.random.default_rng(seed).standard_normal(samples(seconds))


def band(x, low=None, high=None):
    """주파수 영역에서 low 아래와 high 위를 줄인다(2차 버터워스 크기 곡선)."""
    n = len(x) * 2
    f = np.fft.rfftfreq(n, 1 / RATE)
    gain = np.ones(len(f))
    if high:
        gain /= np.sqrt(1 + (f / high) ** 4)
    if low:
        gain *= (np.maximum(f, 1e-3) / low) ** 2 / np.sqrt(1 + (np.maximum(f, 1e-3) / low) ** 4)
    return np.fft.irfft(np.fft.rfft(x, n) * gain, n)[:len(x)]


def rise(x, seconds):
    """앞을 짧게 올려 시작의 튀는 소리를 막는다."""
    x[:samples(seconds)] *= np.linspace(0, 1, samples(seconds))
    return x


def mix(seconds, *parts):
    """(시작 초, 소리, 세기)를 겹친다. 끊기는 자리마다 끝 12ms를 줄여 튀는 소리를 막는다."""
    out = np.zeros(samples(seconds))
    for start, x, gain in parts:
        s = samples(start)
        if s >= len(out):
            raise ValueError(f"{start}초에 시작하는 소리는 {seconds}초 안에 들어가지 않는다")
        e = min(len(out), s + len(x))
        y = np.array(x[:e - s]) * gain
        k = min(len(y) // 3, samples(0.012))
        y[len(y) - k:] *= np.linspace(1, 0, k)
        out[s:e] += y
    return out


def room(x, wet, seconds, high=5000):
    """짧은 방 울림(감쇠하는 잡음과의 합성곱)을 더한다."""
    tail = band(hiss(seconds, 99) * 10 ** (-3 * clock(seconds) / seconds), 250, high)
    tail[:samples(0.008)] = 0
    tail /= np.sqrt((tail ** 2).sum())
    n = len(x) + len(tail) - 1
    size = 1 << int(np.ceil(np.log2(n)))
    out = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)[:n] * wet
    out[:len(x)] += x
    return out


def modal(freq, seconds, modes, attack=0.001):
    """물체의 울림. modes는 (배음비, 세기, 감쇠 초)이다."""
    time = clock(seconds)
    x = sum(a * np.sin(2 * np.pi * freq * r * time) * np.exp(-time / d) for r, a, d in modes if freq * r < 16000)
    return rise(x, attack)


def click(seconds, decay, low, high, seed):
    return band(hiss(seconds, seed) * np.exp(-clock(seconds) / decay), low, high)


def crackle(*args):
    return norm(click(*args), 1.0)


def wood(freq, seconds, seed, hard):
    return modal(freq, seconds, [(1, 1, 0.012), (2.57, 0.55, 0.008), (4.3, 0.3, 0.005)], 0.0003) \
        + hard * click(seconds, 0.0025, 700, 6500, seed)


def marimba(freq, seconds, seed, hard=0.25):
    return modal(freq, seconds, [(1, 1, 0.16), (3.93, 0.28, 0.05), (9.2, 0.10, 0.018)]) \
        + hard * click(seconds, 0.004, 800, 5000, seed)


def bell(freq, seconds, bright):
    return modal(freq, seconds, [(1, 1, 0.35 * seconds), (2.0, 0.35 * bright, 0.25 * seconds),
                                 (3.01, 0.22 * bright, 0.14 * seconds), (5.4, 0.10 * bright, 0.06 * seconds)], 0.002)


def harp(freq, seconds, bright=0.5):
    """뜯은 줄. 배음마다 감쇠가 다르고 줄의 0.2 자리를 뜯는다."""
    time = clock(seconds)
    x = np.zeros(len(time))
    for k in range(1, 14):
        if freq * k > 9000:
            break
        x += np.sin(2 * np.pi * freq * k * np.sqrt(1 + 0.0002 * k * k) * time) * abs(np.sin(np.pi * k * 0.2)) \
            / k ** (1.9 - bright) * np.exp(-time * (1.8 + 1.1 * k * (freq / 440) ** 0.5) / 0.7)
    return rise(x, 0.0015)


def swell(seconds, attack, release):
    time = clock(seconds)
    return np.minimum(1, time / attack) * np.minimum(1, (seconds - time) / release)


def horn(freq, seconds, attack, release, bright):
    """뿔피리·금관. 세질수록 높은 배음이 열린다."""
    time = clock(seconds)
    e = swell(seconds, attack, release) ** 1.2
    vibrato = 1 + 0.003 * np.sin(2 * np.pi * 5.2 * time) * np.minimum(1, time / 0.4)
    phase = 2 * np.pi * np.cumsum(freq * vibrato) / RATE
    return sum(np.sin(k * phase) * np.exp(-0.42 * (k - 1) / bright) * e ** (1 + 0.35 * k)
               for k in range(1, 12) if freq * k < 7000)


def strings(freq, seconds, attack, release):
    time = clock(seconds)
    x = np.zeros(len(time))
    for detune, shift in ((-0.0035, 0.3), (0.0, 1.1), (0.004, 2.0)):
        vibrato = 1 + 0.003 * np.sin(2 * np.pi * (5 + detune * 100) * time + shift)
        phase = 2 * np.pi * np.cumsum(freq * (1 + detune) * vibrato) / RATE + shift
        x += sum(np.sin(k * phase) / k ** 1.5 for k in range(1, 12) if freq * k < 6000)
    return x * swell(seconds, attack, release)


def drum(freq, seconds, decay, seed=8):
    time = clock(seconds)
    phase = 2 * np.pi * np.cumsum(freq * (1 + 0.9 * np.exp(-time / 0.02))) / RATE
    return np.sin(phase) * np.exp(-time / decay) + 0.25 * click(seconds, 0.012, 200, 1800, seed)


def droplet(freq):
    """물방울. 높낮이가 살짝 올라가며 빨리 사라진다."""
    time = clock(0.07)
    f = freq * 1.35 ** np.minimum(1, time / 0.042)
    return rise(np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-time / 0.014), 0.002)


def raw(name, seconds=None, rate=1.0):
    """Kenney 원본을 다듬지 않고 피크 1로 읽는다. rate는 재생 빠르기다."""
    data = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(KENNEY / f"{name}.ogg"), "-ac", "1",
                           "-ar", str(RATE), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    x = np.frombuffer(data, np.float32).astype(float)
    if rate != 1.0:
        x = np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)
    x = x / np.abs(x).max()
    return x if seconds is None else x[:samples(seconds)]


def presence(x, low, high, gain):
    """중간 음역을 더해 작은 스피커에서도 맞는 순간이 들리게 한다."""
    return x + gain * band(x, low, high)


NOTES = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def note(name):
    return 440 * 2 ** ((NOTES[name[0]] + name.count("#")) / 12 + int(name[-1]) - 4)


def loudness(x):
    """크게 들리는 정도(dB): K 가중 뒤 100ms 창의 가장 큰 RMS."""
    x = np.concatenate([x, np.zeros(samples(0.1))])
    n = len(x) * 2
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1e-3)
    gain = (f / 38) ** 2 / (1 + (f / 38) ** 2) * 10 ** ((4 / (1 + (1500 / f) ** 4)) / 20)
    y = np.fft.irfft(np.fft.rfft(x, n) * gain, n)[:len(x)] ** 2
    total = np.cumsum(np.concatenate([[0], y]))
    k = samples(0.1)
    return 10 * np.log10((total[k:] - total[:-k]).max() / k)


def finish(x, level, longest=1.15, release=0.25):
    """조용한 꼬리를 자르고(-62dB) 크게 들리는 정도를 level로 맞춘다. longest초를 넘으면 release초 동안 줄이며 자른다."""
    loud = np.abs(x)
    if not loud.max() > 0:
        raise ValueError("빈 소리는 크기를 맞출 수 없다")
    x = x[:np.nonzero(loud > loud.max() * 10 ** (-62 / 20))[0][-1] + 1].copy()
    fade_out = 0.03
    if len(x) > samples(longest):
        x = x[:samples(longest)]
        fade_out = release
    k = min(len(x) // 4, samples(fade_out))
    x[-k:] *= np.linspace(1, 0, k)
    x = rise(x, 0.0008)
    x *= 10 ** ((level - loudness(x)) / 20)
    if np.abs(x).max() > 0.97:
        raise ValueError(f"level {level}은 피크 {np.abs(x).max():.2f}로 넘친다")
    return x


def write(path, x):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "a.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-ac", "2", "-c:a", "libvorbis",
                        "-q:a", "6", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        str(path)], check=True)


# --- 타격과 치명타 (#1046): Kenney 원본에 중간 음역을 더한다. 갈래는 원본 빠르기와 파열음 씨앗을 바꾼다

SPEED = {1: 1.0, 2: 0.96, 3: 1.05}


def hit_flesh(v=1):
    x = mix(0.32, (0, presence(raw("impactPunch_medium_000", 0.3, SPEED[v]), 350, 3500, 2.0), 0.8),
            (0, crackle(0.07, 0.010, 500, 3800, 30 + v), 0.42))
    return finish(x, -14.0)


def hit_metal(v=1):
    ring = modal(1180 * SPEED[v], 0.38, [(1, 1, 0.07), (1.53, 0.6, 0.05), (2.34, 0.45, 0.035), (3.6, 0.25, 0.02)])
    x = mix(0.40, (0, presence(raw("impactMetal_medium_000", 0.27, SPEED[v]), 600, 6000, 1.0), 0.8), (0, ring, 0.16))
    return finish(x, -17.0)


def hit_wood(v=1):
    x = mix(0.34, (0, raw("impactWood_heavy_000", None, SPEED[v]), 0.76),
            (0, wood(410 * SPEED[v], 0.16, 32 + v, 0.9), 0.42),
            (0.018, wood(690 * SPEED[v], 0.1, 42 + v, 0.6), 0.22), (0, crackle(0.06, 0.009, 600, 4200, 52 + v), 0.25))
    return finish(x, -20.5)


def hit_stone(v=1):
    """바위 파편은 작은 파열음 9개다."""
    rng = np.random.default_rng(35 + v)
    chips = [(rng.uniform(0.03, 0.24), crackle(0.03, 0.004, 900, 5000, 36 + 10 * (v - 1) + k + 1),
              rng.uniform(0.06, 0.2)) for k in range(9)]
    x = mix(0.46, (0, presence(raw("impactMining_000", 0.45, SPEED[v]), 350, 3500, 3.0), 0.75),
            (0, crackle(0.09, 0.016, 350, 2800, 35 + v), 0.5), *chips)
    return finish(x, -16.5)


def critical():
    """보통 타격과 음색이 다르게: 저음을 덜고 금속 파열음과 짧은 라(A5) 울림을 겹친다."""
    punch = band(raw("impactPunch_heavy_000", 0.45), 70)
    x = mix(0.85, (0, presence(punch, 350, 3500, 2.0), 0.6), (0, crackle(0.1, 0.014, 700, 6000, 71), 0.85),
            (0.012, raw("impactMetal_medium_000", 0.27, 1.12), 0.75),
            (0.03, raw("impactMetal_heavy_000", 0.16), 0.45), (0.02, norm(bell(note("A5"), 0.7, 1.3), 1.0), 0.34))
    return finish(room(x, 0.14, 0.5), -14.0)


def miss(v=1):
    """휘두르는 동안 음색이 올라갔다 내려오는 바람 소리와 옷자락. 갈래는 잡음 씨앗을 바꾼다."""
    seconds = 0.3
    time = clock(seconds)
    shape = np.sin(np.pi * np.minimum(1, time / seconds) ** 0.75) ** 2.2
    centre = 600 + 1500 * np.sin(np.pi * time / seconds)
    x = hiss(seconds, 40 + v)
    out = np.zeros(len(time))
    low = middle = 0.0
    for i in range(len(time)):
        g = 2 * np.sin(np.pi * centre[i] / RATE)
        middle += g * (x[i] - low - 0.55 * middle)
        low += g * middle
        out[i] = middle
    cloth = raw("cloth1", 0.3, SPEED[v])
    cloth = np.pad(cloth, (0, max(0, len(time) - len(cloth))))[:len(time)]
    return finish(norm(out, 1.0) * shape + 0.35 * cloth * shape, -14.0)


def step_water(v=1):
    """물 튐과 작은 방울 9개. 갈래는 방울과 잡음의 씨앗을 바꾼다."""
    rng = np.random.default_rng(11 + v)
    x = click(0.32, 0.028, 350, 3200, 50 + v) * 0.55 + 0.5 * mix(0.32, (0, raw("footstep00", 0.15), 1))
    for _ in range(9):
        freq = rng.uniform(450, 1500)
        start = rng.uniform(0.01, 0.16)
        x = x + mix(0.32, (start, droplet(freq), rng.uniform(0.15, 0.5)))
    return finish(x, -15.0)


# 순간 라우드니스(M) 최댓값을 바꾸기 전 소리(downed -19.8, land -23.8 LUFS)에 맞추는 dB(#558). land_3은 트루 피크 -1dBTP를 지키려고 0.3dB 작다
DOWNED_GAIN = 13.1
LAND_GAIN = {1: 1.0, 2: 1.3, 3: 1.9}


def downed():
    return codex_sound("downed", DOWNED_GAIN)


def step_dirt(v=1):
    return kenney("footstep00", 0.2, 0.7, variant=v)


def step_stone(v=1):
    return kenney("footstep_concrete_000", 0.11, 0.7, variant=v)


def jump(v=1):
    return kenney("cloth1", 0.3, 0.6, variant=v)


def land(v=1):
    return codex_sound("land" if v == 1 else f"land_{v}", LAND_GAIN[v])


## Codex Sound로 만든 나머지 소리(#558, 2026-12-30)와 갈래 수. 원본의 크기를 이미 맞춰 두어 CODEX_GAIN에 있는 것만 바꾼다
CODEX_VARIANTS = {"bow_shot": 3, "shove": 3, "poison_tick": 2, "bottle_oil": 1, "crate_break": 2, "rock_break": 2,
                  "wall_rise": 1, "whistle_arrow": 1, "pickup": 1, "reaction_alert": 1, "absolute_success": 1,
                  "act_start": 1, "forge_success": 1, "forge_break": 1, "coins": 1, "burn_tick": 1, "boss_intro": 1,
                  "fire_burst": 1, "shield_block": 1, "absolute_failure": 1, "jackpot": 1}
## 메뉴와 거점에서 UiSounds가 내는 소리
CODEX_UI = ("coins", "jackpot")
## bow_shot 1번은 피크 때문에 작은 2번에 맞춘다. 절대성공·절대실패는 다른 주사위 소리처럼 -10dB로 재생하므로 그만큼 키운다
CODEX_GAIN = {"bow_shot": -2.0, "absolute_success": 10.0, "absolute_failure": 10.0}


def codex_cue(name):
    return lambda v=1: codex_sound(name if v == 1 else f"{name}_{v}", CODEX_GAIN.get(name if v == 1 else "", 0.0))


# --- 신호음·마법·주사위·UI (#1046): 나무와 종. 음은 두 배경음에 많은 라·레·미를 중심으로 쓴다

def turn_ally():
    x = mix(0.9, (0, harp(note("D5"), 0.7), 0.9), (0, bell(note("D5"), 0.5, 0.5), 0.35),
            (0.12, harp(note("A5"), 0.75), 1), (0.12, bell(note("A5"), 0.75, 0.5), 0.5))
    return finish(room(x, 0.2, 0.6), -12.0)


def turn_enemy():
    x = mix(0.95, (0, drum(82, 0.5, 0.14), 0.9), (0, horn(note("D3"), 0.32, 0.03, 0.12, 1.0), 0.40),
            (0.2, drum(65, 0.6, 0.18, 9), 1.0), (0.2, horn(note("A2"), 0.6, 0.04, 0.35, 1.1), 0.5))
    return finish(room(x, 0.14, 0.6, 2500), -12.0)


def heal():
    strum = [(0.06 * i, harp(note(k), 0.7, 0.7), 0.75) for i, k in enumerate(("A4", "D5", "E5", "A5"))]
    return finish(room(mix(0.95, *strum, (0.24, bell(note("E6"), 0.65, 0.5), 0.55)), 0.25, 0.7), -12.0)


def shield():
    chord = [(0.018 * i, bell(note(k), 1.0, 1.0), g)
             for i, (k, g) in enumerate((("A4", 0.8), ("E5", 0.8), ("A5", 0.6), ("E6", 0.35)))]
    shimmer = band(hiss(0.5, 21) * np.sin(np.pi * clock(0.5) / 0.5) ** 2, 3000, 9000)
    return finish(room(mix(1.1, *chord, (0, shimmer, 0.10)), 0.28, 0.8), -13.0)


def shout():
    """뿔피리 화음과 북 세 번(0.28초 간격)."""
    x = mix(1.25, (0, drum(78, 0.5, 0.16), 1.1), (0, horn(note("D3"), 1.0, 0.09, 0.4, 1.3), 0.42),
            (0.02, horn(note("A3"), 1.0, 0.10, 0.4, 1.2), 0.36), (0.04, horn(note("D4"), 0.98, 0.12, 0.4, 1.0), 0.24),
            (0.28, drum(78, 0.5, 0.16, 12), 0.9), (0.56, drum(66, 0.6, 0.2, 13), 1.1))
    return finish(room(x, 0.18, 0.8, 3500), -11.0)


def dice_roll(v=1):
    """면이 8번 바뀌는 굴림(0.45초)에 맞춘 나무 틱 8개와 멈추는 틱 하나. 갈래는 씨앗 628·629다.

    원래 높낮이에서 화면의 굴림 시간(TUMBLE_TIME) 안에 끝난다. 가장 낮은 높낮이(1/1.06배)에서는 줄어드는 끝 0.02초가 결과음과 겹친다."""
    rng = np.random.default_rng(626 + v)
    parts = []
    for k in range(8):
        freq = rng.uniform(1050, 1750) * (1 - 0.035 * k)
        parts.append((0.05 * k, wood(freq, 0.07, 60 + k, 0.55), 0.6 + 0.05 * k + rng.uniform(-0.1, 0.1)))
        parts.append((0.05 * k + 0.011, wood(freq * 0.71, 0.05, 80 + k, 0.3), 0.28))
    parts.append((0.40, wood(620, 0.1, 90, 0.5), 1.05))
    return finish(room(mix(0.5, *parts), 0.10, 0.18), -16.0, 0.445, 0.03)


def roll_success():
    """화면의 결과 표시 시간(HOLD_TIME) 안에 끝난다."""
    bells = [(0.055 * i, bell(note(k), 0.5 if i < 3 else 0.58, 0.6), g)
             for i, (k, g) in enumerate((("A5", 0.7), ("D6", 0.7), ("E6", 0.75), ("A6", 0.85)))]
    return finish(room(mix(0.75, *bells, (0.165, harp(note("A4"), 0.55), 0.5)), 0.16, 0.5), -11.5, 0.79)


def roll_fail():
    x = mix(0.55, (0, marimba(note("D4"), 0.3, 11, 0.15), 0.8), (0.1, marimba(note("C4"), 0.3, 12, 0.15), 0.8),
            (0.2, marimba(note("A3"), 0.35, 13, 0.15), 1), (0.2, wood(260, 0.1, 14, 0.3), 0.4))
    return finish(room(x, 0.08, 0.25, 2500), -12.5)


def ui_click():
    """누를 때마다 같은 소리. 울림을 짧게 막고 높은 소리를 덜어 연달아 눌러도 가락처럼 들리지 않게 한다."""
    tap = modal(note("A4"), 0.12, [(1, 1, 0.022), (2.57, 0.22, 0.010)], 0.002)
    return finish(band(mix(0.12, (0, tap, 1), (0, click(0.03, 0.004, 500, 2200, 3), 0.12)), None, 2400), -19.0)


def ui_cancel():
    return finish(mix(0.34, (0, marimba(note("A4"), 0.2, 4), 0.8), (0.075, marimba(note("E4"), 0.26, 5), 0.9)), -15.0)


def ui_disabled():
    x = mix(0.22, (0, wood(330, 0.1, 6, 0.4), 1), (0.075, wood(300, 0.1, 7, 0.4), 0.8))
    return finish(band(x, None, 1400), -16.0)


def victory():
    """승리 곡(#1046). 가장조, 3.3초. 금관 가락, 현 화음, 북, 하프."""
    beat = 0.155
    parts = [(beat * i, horn(note("A4"), beat * 0.92, 0.012, 0.05, 1.25), 0.42) for i in range(3)]
    for at, k, length in ((3, "E5", 2), (5, "D5", 1), (6, "E5", 1), (7, "A5", 7)):
        parts.append((beat * at, horn(note(k), beat * length + 0.12, 0.02, 0.2 if length < 3 else 0.7, 1.2), 0.45))
        parts.append((beat * at, bell(note(k) * 2, 1.0, 0.6), 0.13))
    for at, length, chord in ((0, 3, "A2 A3 C#4 E4"), (3, 2, "F#2 A3 C#4 F#4"), (5, 2, "G2 G3 B3 D4"),
                              (7, 8.5, "A2 A3 C#4 E4 A4")):
        for k in chord.split():
            parts.append((beat * at, strings(note(k), beat * length + 0.25, 0.05, 0.25 if length < 4 else 1.0), 0.16))
    for at, gain in ((0, 0.6), (3, 0.6), (5, 0.6), (6.5, 0.4), (7, 1.0)):
        parts.append((beat * at, drum(73 if at else 82, 0.7, 0.16, int(at * 2) + 3), gain * 0.7))
    for i, k in enumerate("A4 C#5 E5 A5 C#6 E6 A6".split()):
        parts.append((beat * 7 + 0.05 * i, harp(note(k), 1.6, 0.7), 0.3))
    return finish(room(mix(3.6, *parts), 0.22, 1.3, 4500), -16.0, 4.0)


def ambient(seed, cutoff, lfo, seconds=8.0):
    """처음과 끝을 이어 붙여 반복해도 끊기지 않게 한다(순환 잡음 + 정수 주기 LFO)."""
    n = int(RATE * seconds)
    spectrum = np.fft.rfft(np.random.default_rng(seed).uniform(-1, 1, n))
    freqs = np.fft.rfftfreq(n, 1 / RATE)
    spectrum *= 1.0 / (1.0 + (freqs / cutoff) ** 2)
    x = np.fft.irfft(spectrum, n)
    x *= 0.6 + 0.4 * np.sin(2 * np.pi * lfo * np.arange(n) / RATE)
    return norm(x, 0.5)


def ambient_water():
    n = int(RATE * 8.0)
    x = ambient(21, 1200, 0.25)
    bubbles = np.random.default_rng(22).uniform(-1, 1, n)
    spectrum = np.fft.rfft(bubbles)
    freqs = np.fft.rfftfreq(n, 1 / RATE)
    spectrum *= np.exp(-((freqs - 900) / 500) ** 2)
    band = np.fft.irfft(spectrum, n)
    mod = 0.5 + 0.5 * np.sin(2 * np.pi * 3.0 * np.arange(n) / n * 8.0 / 8.0 * 3)
    return norm(x + 0.5 * norm(band, 0.5) * mod, 0.5)


COMBAT_CUES = {
    "hit_flesh": hit_flesh, "hit_metal": hit_metal, "hit_wood": hit_wood, "hit_stone": hit_stone,
    "critical": critical, "miss": miss, "downed": downed, "shield": shield, "heal": heal, "shout": shout,
    "step_dirt": step_dirt, "step_stone": step_stone, "step_water": step_water,
    "jump": jump, "land": land, "turn_ally": turn_ally, "turn_enemy": turn_enemy,
    "dice_roll": dice_roll, "roll_success": roll_success, "roll_fail": roll_fail,
    "ambient_water": ambient_water, "ambient_wind": lambda: ambient(23, 500, 0.125),
    **{name: codex_cue(name) for name in CODEX_VARIANTS if name not in CODEX_UI},
}
UI_CUES = {"ui_click": ui_click, "ui_cancel": ui_cancel, "ui_disabled": ui_disabled, **{name: codex_cue(name) for name in CODEX_UI}}
MUSIC_CUES = {"victory": victory}

## 갈래를 더하는 cue(#630). 원본이 첫 갈래이고 `<cue>_2.ogg`, `<cue>_3.ogg`를 만든다.
VARIANTS = ("hit_flesh", "hit_metal", "hit_stone", "hit_wood", "miss", "step_dirt", "step_stone", "step_water",
            "jump", "land", "dice_roll")


def main(wanted):
    cues = {name: (folder, fn) for folder, table in ((COMBAT, COMBAT_CUES), (UI, UI_CUES), (MUSIC, MUSIC_CUES))
            for name, fn in table.items()}
    unknown = [name for name in wanted if name not in cues]
    if unknown:
        raise SystemExit(f"모르는 cue: {', '.join(unknown)}")
    for name in wanted or cues:
        folder, fn = cues[name]
        write(folder / f"{name}.ogg", fn())
        for v in range(2, (3 if name in VARIANTS else CODEX_VARIANTS.get(name, 1)) + 1):
            write(folder / f"{name}_{v}.ogg", fn(v))


if __name__ == "__main__":
    main(sys.argv[1:])

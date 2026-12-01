#!/usr/bin/env python3
"""Procedural retro (GBA-style) sound effects for the demo - 100% original, no samples.

Writes mono 16-bit 22.05 kHz WAV files to assets/audio/sfx/ (loops at 22.05 kHz too).
Every sound is synthesised from oscillators + seeded noise below, so the output is
reproducible and the project owns all rights (see assets/audio/LICENSES.md).

    python3 tools/gen_sfx.py
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx")


def env_exp(t, k):
    return math.exp(-t * k)


def square(ph, duty=0.5):
    return 1.0 if (ph % 1.0) < duty else -1.0


def tri(ph):
    x = ph % 1.0
    return 4.0 * x - 1.0 if x < 0.5 else 3.0 - 4.0 * x


class Noise:
    """Sample-and-hold noise (GBA noise channel feel); `hz` = new value rate."""

    def __init__(self, seed, hz=RATE):
        self.r = random.Random(seed)
        self.hz = hz
        self.acc = 1.0
        self.v = 0.0

    def next(self, hz=None):
        self.acc += (hz or self.hz) / RATE
        if self.acc >= 1.0:
            self.acc -= math.floor(self.acc)
            self.v = self.r.uniform(-1.0, 1.0)
        return self.v


def lowpass(samples, a):
    out, y = [], 0.0
    for s in samples:
        y += a * (s - y)
        out.append(y)
    return out


def crush(samples, levels=48):
    return [round(s * levels) / levels for s in samples]


def write(name, samples, gain=0.9):
    peak = max(1e-6, max(abs(s) for s in samples))
    k = gain / peak
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * k)) * 32767)) for s in samples))
    return path


def n_of(sec):
    return int(sec * RATE)


# ------------------------------------------------------------------ weapons
def gun(seed, dur, body_hz, k, noise_hz, click=0.004, tail_lp=0.35):
    nz = Noise(seed, noise_hz)
    out, ph = [], 0.0
    for i in range(n_of(dur)):
        t = i / RATE
        f = body_hz * (1.0 + 2.5 * env_exp(t, 60))
        ph += f / RATE
        s = nz.next() * env_exp(t, k) * 0.9 + square(ph) * env_exp(t, k * 1.6) * 0.45
        if t < click:
            s += 1.0
        out.append(s)
    return crush(lowpass(out, tail_lp))


def sfx_pistol():
    return gun(1, 0.22, 140, 22, 9000)


def sfx_smg():
    return gun(2, 0.11, 190, 38, 11000, tail_lp=0.45)


def sfx_shotgun():
    a = gun(3, 0.42, 90, 11, 6000, click=0.006, tail_lp=0.25)
    b = gun(4, 0.42, 70, 9, 3000, tail_lp=0.15)
    return [x + 0.6 * y for x, y in zip(a, b)]


def sfx_punch():
    nz = Noise(5, 2500)
    out, ph = [], 0.0
    for i in range(n_of(0.14)):
        t = i / RATE
        ph += (120 - 300 * t) / RATE
        out.append(math.sin(ph * math.tau) * env_exp(t, 30) + nz.next() * env_exp(t, 55) * 0.6)
    return lowpass(out, 0.4)


def sfx_swing():
    nz = Noise(6)
    out = []
    d = 0.16
    for i in range(n_of(d)):
        t = i / RATE
        e = math.sin(math.pi * t / d) ** 2
        out.append(nz.next() * e)
    return lowpass(out, 0.12)


def sfx_explosion():
    nz = Noise(7, 2200)
    nz2 = Noise(8, 600)
    out, ph = [], 0.0
    for i in range(n_of(1.05)):
        t = i / RATE
        ph += (60 - 25 * t) / RATE
        s = nz.next(2200 * env_exp(t, 2.2) + 200) * env_exp(t, 3.2)
        s += nz2.next() * env_exp(t, 1.8) * 0.7 + math.sin(ph * math.tau) * env_exp(t, 4) * 0.8
        if t < 0.01:
            s += 1.2
        out.append(s)
    return crush(lowpass(out, 0.3), 40)


# ------------------------------------------------------------------ vehicles
def sfx_crash(heavy):
    nz = Noise(9 if heavy else 10, 5000 if heavy else 8000)
    d = 0.55 if heavy else 0.25
    out, ph = [], 0.0
    for i in range(n_of(d)):
        t = i / RATE
        ph += (70 if heavy else 150) / RATE
        s = nz.next() * env_exp(t, 9 if heavy else 18) + tri(ph) * env_exp(t, 12) * (0.8 if heavy else 0.4)
        # metal clank partials
        s += 0.35 * math.sin(t * math.tau * (820 if heavy else 1250)) * env_exp(t, 14)
        out.append(s)
    return crush(lowpass(out, 0.5))


def sfx_glass():
    r = random.Random(11)
    out = [0.0] * n_of(0.5)
    for _ in range(22):
        start = r.randint(0, n_of(0.25))
        f = r.uniform(2200, 5200)
        amp = r.uniform(0.3, 1.0)
        for i in range(n_of(0.12)):
            j = start + i
            if j >= len(out):
                break
            t = i / RATE
            out[j] += amp * math.sin(t * math.tau * f) * env_exp(t, 40)
    nz = Noise(12)
    for i in range(n_of(0.05)):
        out[i] += nz.next() * env_exp(i / RATE, 60)
    return out


def sfx_horn():
    out, p1, p2 = [], 0.0, 0.0
    d = 0.45
    for i in range(n_of(d)):
        t = i / RATE
        p1 += 392 / RATE
        p2 += 494 / RATE
        e = min(1.0, t / 0.01) * min(1.0, (d - t) / 0.04)
        out.append((square(p1, 0.4) + square(p2, 0.4)) * 0.5 * e)
    return lowpass(out, 0.35)


def sfx_engine_start():
    nz = Noise(13, 300)
    out, ph = [], 0.0
    d = 0.75
    for i in range(n_of(d)):
        t = i / RATE
        crank = t < 0.32
        f = 18 + 8 * math.sin(t * 40) if crank else 32 + 30 * env_exp(t - 0.32, 5)
        ph += f / RATE
        s = square(ph, 0.25) * (0.6 if crank else 1.0) + nz.next() * 0.25
        out.append(s * min(1.0, (d - t) / 0.1))
    return lowpass(out, 0.2)


def loop_engine():
    # exactly 0.4 s, base firing 40 Hz with 2 harmonics -> pitch_scale 0.8..1.6 by speed
    d = 0.4
    nz = Noise(14, 900)
    out = []
    n = n_of(d)
    for i in range(n):
        t = i / RATE
        ph = 40 * t   # integer cycles over 0.4 s -> seamless loop
        s = square(ph, 0.3) * 0.7 + tri(ph * 2) * 0.35 + math.sin(ph * 3 * math.tau) * 0.15
        s *= 0.75 + 0.25 * math.sin(math.tau * 5 * t)   # cylinder throb, 2 cycles per loop
        out.append(s + nz.next() * 0.12)
    return lowpass(out, 0.25)


def loop_drift():
    d = 0.5
    nz = Noise(15, 7000)
    out = []
    for i in range(n_of(d)):
        t = i / RATE
        squeal = math.sin(math.tau * (1400 * t + 6 * math.sin(math.tau * 4 * t)))
        out.append(nz.next() * 0.55 + squeal * 0.35)
    return lowpass(out, 0.45)


def loop_siren():
    # 1.6 s wail (up + down) - original two-tone sweep, integer phase at the loop point
    d = 1.6
    out = []
    ph = 0.0
    n = n_of(d)
    for i in range(n):
        t = i / RATE
        f = 650 + 450 * (0.5 - 0.5 * math.cos(math.tau * t / d))
        ph += f / RATE
        out.append(square(ph, 0.5) * 0.6 + tri(ph) * 0.4)
    # fix tiny loop click: fade last/first 64 samples
    for i in range(64):
        k = i / 64
        out[i] *= k
        out[-1 - i] *= k
    return lowpass(out, 0.5)


# ------------------------------------------------------------------ pickups / UI
def arp(notes, step, duty=0.5, decay=8.0, tail=0.0):
    out = []
    for f in notes:
        ph = 0.0
        for i in range(n_of(step)):
            t = i / RATE
            ph += f / RATE
            out.append(square(ph, duty) * env_exp(t, decay))
    out += [0.0] * n_of(tail)
    return out


def sfx_pickup():
    return arp([988, 1319, 1976], 0.05, 0.25, 10)


def sfx_cash():
    return arp([1568, 2093, 1568, 2637], 0.045, 0.5, 14)


def sfx_ui_confirm():
    return arp([880, 1760], 0.06, 0.5, 18)


def sfx_ui_cancel():
    return arp([440, 330], 0.08, 0.5, 14)


def sfx_wanted_up():
    return arp([660, 880, 660, 880], 0.07, 0.25, 6)


def sfx_hurt():
    nz = Noise(16, 1800)
    out, ph = [], 0.0
    for i in range(n_of(0.16)):
        t = i / RATE
        ph += (300 - 900 * t) / RATE
        out.append(square(ph, 0.3) * env_exp(t, 18) * 0.7 + nz.next() * env_exp(t, 30) * 0.5)
    return out


def sfx_heartbeat():
    out = []
    for beat, amp in ((0.0, 1.0), (0.16, 0.7)):
        start = n_of(beat)
        while len(out) < start:
            out.append(0.0)
        for i in range(n_of(0.12)):
            t = i / RATE
            out.append(math.sin(math.tau * 55 * t) * env_exp(t, 30) * amp)
    out += [0.0] * n_of(0.1)
    return out


def melody(notes, bpm=180, duty=0.5, bass=None):
    beat = 60.0 / bpm
    out = []
    for f, beats in notes:
        ph = 0.0
        bp = 0.0
        n = n_of(beat * beats)
        for i in range(n):
            t = i / RATE
            e = min(1.0, t / 0.005) * env_exp(t, 2.5 / (beat * beats))
            s = 0.0
            if f > 0:
                ph += f / RATE
                s += square(ph, duty) * 0.6
                bp += f / 2 / RATE
                s += tri(bp) * 0.4
            out.append(s * e)
    return out


def sfx_mission_passed():
    C5, E5, G5, C6, A5, F5 = 523, 659, 784, 1047, 880, 698
    return melody([(C5, 0.5), (E5, 0.5), (G5, 0.5), (C6, 1), (A5, 0.5), (C6, 2)], 200, 0.5)


def sfx_mission_failed():
    return melody([(392, 0.75), (370, 0.75), (349, 0.75), (262, 2)], 160, 0.5)


def sfx_wasted():
    return melody([(330, 0.5), (311, 0.5), (294, 0.5), (220, 1), (0, 0.25), (110, 2.5)], 150, 0.25)


def sfx_busted():
    return melody([(523, 0.5), (392, 0.5), (523, 0.5), (392, 0.5), (262, 1), (196, 2)], 170, 0.5)


# ------------------------------------------------------------------ gta6/05 P2 (J5 reload, A6 ambience, D6)
def sfx_reload_out():
    # magazine release: short metallic clack + slide
    nz = Noise(31, 5000)
    out = []
    for i in range(n_of(0.16)):
        t = i / RATE
        click = square(1900 * t, 0.3) * env_exp(t, 60) * 0.6
        slide = nz.next() * env_exp(max(0.0, t - 0.03), 30) * (0.5 if t > 0.03 else 0.0)
        out.append(click + slide)
    return lowpass(out, 0.6)


def sfx_reload_in():
    # magazine seated + slide rack: two clicks
    nz = Noise(32, 6000)
    out = []
    for i in range(n_of(0.22)):
        t = i / RATE
        a = square(1500 * t, 0.4) * env_exp(t, 70)
        t2 = max(0.0, t - 0.11)
        b = (square(2300 * t2, 0.25) * 0.7 + nz.next() * 0.5) * env_exp(t2, 55) if t >= 0.11 else 0.0
        out.append(a * 0.7 + b)
    return lowpass(out, 0.55)


def sfx_shell_in():
    nz = Noise(33, 4000)
    out = []
    for i in range(n_of(0.09)):
        t = i / RATE
        out.append((tri(900 * t) * 0.6 + nz.next() * 0.4) * env_exp(t, 45))
    return lowpass(out, 0.5)


def loop_city():
    # 2.0 s distant traffic rumble + soft hiss, integer-cycle hums for a seamless loop
    d = 2.0
    nz = Noise(41, 600)
    nz2 = Noise(42, 3000)
    out = []
    for i in range(n_of(d)):
        t = i / RATE
        hum = math.sin(math.tau * 55 * t) * 0.25 + math.sin(math.tau * 82.5 * t) * 0.12
        swell = 0.75 + 0.25 * math.sin(math.tau * t / d)
        out.append((nz.next() * 0.45 + nz2.next() * 0.12 + hum) * swell)
    out = lowpass(out, 0.18)
    for i in range(256):
        k = i / 256
        out[i] *= k
        out[-1 - i] *= k
    return out


def loop_waves():
    # 3.0 s surf: one wash in, one hiss out
    d = 3.0
    nz = Noise(43, 9000)
    out = []
    for i in range(n_of(d)):
        t = i / RATE
        env = 0.2 + 0.8 * (0.5 - 0.5 * math.cos(math.tau * t / d)) ** 1.5
        out.append(nz.next() * env)
    out = lowpass(out, 0.22)
    for i in range(256):
        k = i / 256
        out[i] *= k
        out[-1 - i] *= k
    return out


def sfx_radio_chirp():
    # police radio: squelch burst + two-tone chirp + garbled "voice"
    nz = Noise(44, 4500)
    out = []
    for i in range(n_of(0.55)):
        t = i / RATE
        if t < 0.06:
            s = nz.next() * 0.8
        elif t < 0.16:
            s = square((1800 if t < 0.11 else 1350) * t, 0.5) * 0.5
        else:
            f = 300 + 160 * math.sin(math.tau * 9 * t) + 80 * math.sin(math.tau * 23 * t)
            s = (square(f * t, 0.3) * 0.35 + nz.next() * 0.25) * (0.5 + 0.5 * math.sin(math.tau * 7 * t))
            s *= env_exp(max(0.0, t - 0.4), 20) if t > 0.4 else 1.0
        out.append(s)
    return crush(lowpass(out, 0.4), 24)


def sfx_stunt():
    return arp([523, 659, 784, 1047, 1319], 0.05, duty=0.25, decay=5.0, tail=0.15)


SOUNDS = {
    # 16 core SFX (gta6/05 §2 Q1 A2 list: #16 = wasted + busted jingles)
    "pistol": sfx_pistol,
    "smg": sfx_smg,
    "shotgun": sfx_shotgun,
    "punch": sfx_punch,
    "explosion": sfx_explosion,
    "crash_light": lambda: sfx_crash(False),
    "crash_heavy": lambda: sfx_crash(True),
    "glass": sfx_glass,
    "siren_loop": loop_siren,
    "horn": sfx_horn,
    "engine_start": sfx_engine_start,
    "pickup": sfx_pickup,
    "ui_confirm": sfx_ui_confirm,
    "ui_cancel": sfx_ui_cancel,
    "mission_passed": sfx_mission_passed,
    "wasted": sfx_wasted,
    "busted": sfx_busted,
    # A3 loops (not counted in the 16)
    "engine_loop": loop_engine,
    "drift_loop": loop_drift,
    # extras (brief: swing, cash, wanted, hurt / heartbeat, mission failed)
    "swing": sfx_swing,
    "cash": sfx_cash,
    "wanted_up": sfx_wanted_up,
    "hurt": sfx_hurt,
    "heartbeat": sfx_heartbeat,
    "mission_failed": sfx_mission_failed,
    # gta6/05 P2: J5 reload, A6 ambience, D6 stunt jump
    "reload_out": sfx_reload_out,
    "reload_in": sfx_reload_in,
    "shell_in": sfx_shell_in,
    "city_loop": loop_city,
    "waves_loop": loop_waves,
    "radio_chirp": sfx_radio_chirp,
    "stunt": sfx_stunt,
}


def main():
    total = 0
    for name, fn in SOUNDS.items():
        p = write(name, fn())
        sz = os.path.getsize(p)
        total += sz
        print("%-16s %6.1f KB" % (name, sz / 1024))
    print("total %d files, %.1f KB" % (len(SOUNDS), total / 1024))


if __name__ == "__main__":
    main()

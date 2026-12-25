#!/usr/bin/env python3
"""
Generate cute micro-interaction sounds for NotchRobot.
Produces 44.1kHz 16-bit PCM WAV files in sounds/
"""

import wave, math, struct, os

def write_wav(path, duration, fn, sample_rate=44100):
    total = int(duration * sample_rate)
    samples = []
    for i in range(total):
        t = i / sample_rate
        val = fn(t, duration)
        samples.append(val)
    with wave.open(path, 'w') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sample_rate)
        raw = bytearray()
        for s in samples:
            clamped = max(-0.95, min(0.95, s))
            val = int(clamped * 32767)
            raw.extend(struct.pack('<h', val))
        f.writeframes(raw)

def main():
    os.makedirs('sounds', exist_ok=True)

    # 1. Giggle: 4 joyful bursts with laughing inflection
    def giggle(t, d):
        bursts = [
            (0.00, 0.075, 760, 0.40),
            (0.09, 0.080, 880, 0.45),
            (0.19, 0.085, 1020, 0.50),
            (0.29, 0.095, 960, 0.42),
        ]
        val = 0.0
        for start, dur, base_f, amp in bursts:
            if start <= t < start + dur:
                ct = t - start
                p = ct / dur
                env = (math.sin(p * math.pi) ** 1.6) * (1.0 - 0.2 * p)
                f = base_f + 70.0 * math.sin(p * math.pi) + 15.0 * math.sin(ct * 60.0)
                s = 0.72 * math.sin(2 * math.pi * f * ct) + \
                    0.22 * math.sin(2 * math.pi * f * 2.0 * ct) + \
                    0.06 * math.sin(2 * math.pi * f * 3.0 * ct)
                val += s * env * amp
        return val

    # 2. Chuckle: softer, 2-burst cute chuckle
    def chuckle(t, d):
        bursts = [
            (0.00, 0.085, 720, 0.38),
            (0.11, 0.090, 860, 0.42),
        ]
        val = 0.0
        for start, dur, base_f, amp in bursts:
            if start <= t < start + dur:
                ct = t - start
                p = ct / dur
                env = math.sin(p * math.pi) ** 1.8
                f = base_f + 50.0 * math.sin(p * math.pi)
                s = 0.75 * math.sin(2 * math.pi * f * ct) + \
                    0.20 * math.sin(2 * math.pi * f * 2.0 * ct) + \
                    0.05 * math.sin(2 * math.pi * f * 3.0 * ct)
                val += s * env * amp
        return val

    # 3. Poke: springy, bouncy pop
    def poke(t, d):
        dur = 0.15
        if t < dur:
            p = t / dur
            env = (1.0 - p) ** 1.3 * math.sin(min(1.0, p * 4.0) * math.pi * 0.5)
            f = 320.0 + 550.0 * (1.0 - math.exp(-p * 15.0)) - 80.0 * math.sin(p * math.pi * 4.0)
            s = 0.80 * math.sin(2 * math.pi * f * t) + \
                0.15 * math.sin(2 * math.pi * f * 2.0 * t) + \
                0.05 * math.sin(2 * math.pi * f * 3.0 * t)
            return s * env * 0.46
        return 0.0

    # 4. Fidget: subtle micro-chirp
    def fidget(t, d):
        dur = 0.055
        if t < dur:
            p = t / dur
            env = math.sin(p * math.pi) ** 2.2
            f = 580.0 + 160.0 * math.sin(p * math.pi)
            s = 0.85 * math.sin(2 * math.pi * f * t) + 0.15 * math.sin(2 * math.pi * f * 2.0 * t)
            return s * env * 0.22
        return 0.0

    # 5. Glance: curious double micro-tick
    def glance(t, d):
        val = 0.0
        for start, f_base in [(0.00, 680), (0.045, 840)]:
            dur = 0.038
            if start <= t < start + dur:
                ct = t - start
                p = ct / dur
                env = math.sin(p * math.pi) ** 2.0
                f = f_base + 60.0 * p
                s = 0.88 * math.sin(2 * math.pi * f * ct) + 0.12 * math.sin(2 * math.pi * f * 2.0 * ct)
                val += s * env * 0.20
        return val

    # 6. Wake: yawn stretch + cute alert chirp
    def wake(t, d):
        val = 0.0
        if t < 0.22:
            p = t / 0.22
            env = math.sin(p * math.pi) ** 1.3
            f = 420.0 + 200.0 * p + 10.0 * math.sin(p * math.pi * 6.0)
            s = 0.82 * math.sin(2 * math.pi * f * t) + 0.18 * math.sin(2 * math.pi * f * 2.0 * t)
            val += s * env * 0.35
        if 0.23 <= t < 0.36:
            ct = t - 0.23
            dur = 0.13
            p = ct / dur
            env = (1.0 - p) ** 1.2 * math.sin(min(1.0, p * 5.0) * math.pi * 0.5)
            f = 780.0 + 220.0 * (1.0 - p)
            s = 0.80 * math.sin(2 * math.pi * f * ct) + 0.20 * math.sin(2 * math.pi * f * 2.0 * ct)
            val += s * env * 0.42
        return val

    # 7. Sleep: descending cozy sigh
    def sleep(t, d):
        dur = 0.42
        if t < dur:
            p = t / dur
            env = math.sin(p * math.pi) ** 1.3 * (1.0 - p * 0.3)
            f = 540.0 - 240.0 * (p ** 0.85) + 6.0 * math.sin(p * math.pi * 5.0)
            s = 0.88 * math.sin(2 * math.pi * f * t) + 0.12 * math.sin(2 * math.pi * f * 2.0 * t)
            return s * env * 0.30
        return 0.0

    # 8. Happy: 4-note cute chime arpeggio
    def happy(t, d):
        notes = [
            (0.00, 1046.50, 0.08),
            (0.07, 1318.51, 0.08),
            (0.14, 1567.98, 0.09),
            (0.22, 2093.00, 0.18),
        ]
        val = 0.0
        for start, freq, dur in notes:
            if start <= t < start + dur:
                ct = t - start
                p = ct / dur
                env = (1.0 - p) ** 1.4 * math.sin(min(1.0, p * 8.0) * math.pi * 0.5)
                f = freq + 6.0 * math.sin(ct * 30.0)
                s = 0.72 * math.sin(2 * math.pi * f * ct) + \
                    0.22 * math.sin(2 * math.pi * f * 2.0 * ct) + \
                    0.06 * math.sin(2 * math.pi * f * 3.0 * ct)
                val += s * env * 0.38
        return val

    write_wav('sounds/bot_giggle.wav', 0.42, giggle)
    write_wav('sounds/bot_chuckle.wav', 0.24, chuckle)
    write_wav('sounds/bot_poke.wav', 0.16, poke)
    write_wav('sounds/bot_fidget.wav', 0.07, fidget)
    write_wav('sounds/bot_glance.wav', 0.10, glance)
    write_wav('sounds/bot_wake.wav', 0.38, wake)
    write_wav('sounds/bot_sleep.wav', 0.45, sleep)
    write_wav('sounds/bot_happy.wav', 0.42, happy)

    print('Generated all 8 sounds into sounds/')

if __name__ == '__main__':
    main()

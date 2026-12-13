"""Rebuild Deadwater's original audio assets with Python 3, standard library only."""
from array import array
from math import sin, exp, tau, tanh, cos
from pathlib import Path
from random import Random
import wave

ROOT = Path(__file__).resolve().parents[1] / "audio"
rate = 44100
rng = Random(9401)


class Mix:
    def __init__(self, duration):
        self.samples = [0.] * int(duration * rate)

    def add(self, start, decay, power, freq, end=None, noise=False, attack=.001):
        # A sliding oscillator or a band of noise with a decaying envelope.
        start = round(start * rate)
        phase = hp = lp = 0.
        a = 1 - exp(-tau * freq / rate)
        b = 1 - exp(-tau * (end or 10) / rate)
        for i in range(min(len(self.samples) - start, int(decay * 8 * rate))):
            t = i / rate
            if noise:
                lp += a * (rng.uniform(-1, 1) - lp)
                hp += b * (lp - hp)
                signal = (lp - hp) * 1.6 / a**.5
            else:
                phase += tau / rate * (freq if end is None else end + (freq - end) * exp(-5 * t / decay))
                signal = sin(phase)
            self.samples[i+start] += signal * power * exp(-t / decay) * min(1, t / attack)

    def hiss(self, t, d, p, top=8200, base=80, rise=.0004):
        self.add(t, d, p, top, base, True, rise)

    def save(self, name, drive=1.0):
        data = array("h", (int(tanh(x * drive) * 29500) for x in self.samples))
        with wave.open(str(ROOT / (name + ".wav")), "wb") as output:
            output.setparams((1, 2, rate, 0, "NONE", ""))
            output.writeframes(data.tobytes())


for name, low, length, harsh, tail in [
        ("kestrel", 74, .083, 5900, .34), ("wake", 115, .048, 7200, .21),
        ("breaker", 53, .139, 3900, .43), ("dart", 91, .071, 8900, .29),
        ("hostile", 156, .055, 2600, .24)]:
    for version in range(3):
        m = Mix(1.2)
        # Transient, body and short mechanical chatter.
        m.hiss(0, .009, 1.15, 14000, 1500, .00005)
        m.hiss(.002, length * .52, .82, harsh, 370)
        m.hiss(.004, length * .87, .8, 790, 80)
        m.add(.001, length * .74, 1.1, low * 4.5, low)
        m.add(.009, length * 1.1, .56, low * 1.1, low * .76)
        m.add(.002, .027, .28, harsh * .66, 530)
        for t in (.017, .042 if name == "wake" else .067):
            m.hiss(t, .013, .35, 12500, 3600)
            m.add(t, .009, .18, 1550, 940)
        # Reflections from the yard and distant metallic slap.
        for t, volume in [(.066, .22), (.113, .135), (.182, .085), (.291, .04)]:
            m.hiss(t + rng.random() * .01, .06, volume, 2700, 160)
        m.hiss(.026, tail * .68, .26, 980, 95, .028)
        m.hiss(.038, tail, .095, 2400, 450, .04)
        if name == "breaker":
            for t in [.34, .48]:
                m.hiss(t, .029, .4, 6400, 1000)
                m.add(t, .02, .25, 860, 190)
        m.save(name + str(version), 1.4)

for name, pitch, damp in [
        ("hit", 1350, .022), ("kill", 2370, .087), ("wall", 370, .031),
        ("hurt", 130, .15), ("step", 107, .038), ("mag", 690, .02),
        ("rack", 1270, .016), ("dry", 1780, .014), ("brass", 4980, .078),
        ("pick", 1040, .071), ("click", 890, .018), ("alert", 620, .070)]:
    m = Mix(.77)
    if name in ("hit", "kill", "hurt", "step", "wall"):
        m.hiss(0, damp * .8, .7, 1850 if name != "step" else 960, 80)
        m.add(.003, damp * 1.1, .84, 370, 67)
        m.hiss(.005, .035, .28, 8700, 1200)
    if name in ("mag", "rack", "dry", "wall", "click"):
        for t in [0, .021, .074] if name in ("mag", "rack") else [0]:
            m.hiss(t, damp, .62, 9200, 2000)
            m.add(t, damp * .64, .42, pitch, pitch * .45)
    if name in ("brass", "pick", "kill", "hit", "alert"):
        for i, f in enumerate([pitch, pitch * 1.49, pitch * 2.08]):
            m.add(.016 * i, damp, .41, f * 1.04, f)
        m.hiss(0, .012, .36)
    m.save(name)

for name, notes in [("ready", [220, 330, 660]), ("success", [196, 294, 392, 494, 588]),
                    ("lost", [164, 123, 82, 55]), ("heal", [523, 659, 784])]:
    m = Mix(2.8)
    for i, f in enumerate(notes):
        t = i * (.09 if name in ("ready", "heal") else .21)
        m.add(t, .33, .36, f, attack=.008)
        m.add(t, .39, .26, f / 2, attack=.005)
        m.add(t, .54, .14, f * 2 + 1, attack=.024)
    m.save(name)

m = Mix(.48)
m.hiss(0, .09, .9, 2100, 147, .052)
m.add(0, .09, .33, 266, 55, attack=.01)
m.save("rush")

# Cyclic rain, wind, harbor horn and a two-chord menu drone.
duration = 12
rain, drone = Mix(duration), Mix(duration)
bass = mid = 0
for i in range(len(rain.samples)):
    t = i / rate
    angle = tau * t / duration
    n = rng.uniform(-1, 1)
    mid += .29 * (n - mid)
    bass += .012 * (mid - bass)
    rain.samples[i] = (.15 * n + .36 * mid + 1.9 * bass) * (.89 + .11 * sin(angle * 3))
    rain.samples[i] += .14 * (sin(tau * 87 * t) + .62 * sin(tau * 130.5 * t)) * max(0, -cos(angle))**14
    drone.samples[i] = .26 * sin(55 * tau * t) + .21 * sin(55.25 * tau * t)
    drone.samples[i] += .1 * sin(82.5 * tau * t + sin(angle * 5)) + bass * .34
    drone.samples[i] += .1 * sin(110 * tau * t) * (.5 + .5 * cos(16 * angle))**6
    drone.samples[i] += .14 * sin(146.83 * tau * t) * sin(angle/2)**4
for _ in range(1600):
    rain.hiss(rng.uniform(.01, duration-.1), .009, rng.uniform(.018, .11), 12500, 2700)
for i, note in enumerate([220, 330, 440, 349, 330, 294, 220, 196]):
    drone.add(.2 + i * 1.5, .47, .093, note, attack=.035)
    drone.add(.45 + i * 1.5, .37, .056, note/2, attack=.056)
rain.save("rain")
drone.save("drone")

# The second armory set has its own palette of mechanical and electronic tails.
for name, bass, length in [("trident", 118, .046), ("marlin", 56, .135),
                           ("undertow", 70, .076), ("cinder", 94, .091)]:
    for version in range(3):
        m = Mix(1.35)
        m.hiss(0, .009, 1.02, 14000, 1400, .00005)
        m.hiss(.002, length * .65, .95, 5500, 230)
        m.add(.001, length, 1.12, bass * 4.6, bass)
        m.hiss(.009, length, .63, 740, 104)
        m.hiss(.078, .18, .19, 1600, 240, .02)
        if name == "marlin":
            m.add(0, .16, .43, 2650, 234)
            m.add(.01, .29, .27, 1400, 110)
            m.hiss(.036, .31, .29, 9000, 1220, .04)
            m.add(.24, .13, .14, 351, 1180, attack=.08)
        elif name == "trident":
            m.add(.003, .039, .31, 2100, 710)
            m.hiss(.021, .02, .41, 9100, 2500)
        elif name == "undertow":
            m.add(.004, .066, .52, 175, 62)
            m.hiss(.046, .023, .55, 4800, 850)
            m.add(.043, .03, .27, 1100, 380)
        else:
            m.hiss(.006, .108, .65, 7800, 350)
            m.add(.009, .05, .43, 800, 139)
            m.hiss(.16, .12, .24, 2200, 165)
        m.save(name + str(version), 1.38)

# Signals for different enemy attacks. Pitched cues remain distinct in rain.
for name in ("charge", "lock", "marker", "phase", "slam", "bolt"):
    m = Mix(1.6)
    if name == "charge":
        m.add(0, .37, .5, 82, 314, attack=.11)
        m.hiss(0, .31, .5, 980, 146, .19)
        m.add(.18, .19, .38, 168, 464, attack=.12)
    elif name == "lock":
        for j in range(3):
            m.add(.25 * j, .065, .42, 792 + 264 * j, attack=.009)
        m.add(.04, .55, .21, 270, 605, attack=.35)
    elif name == "marker":
        for t in (0, .13, .43, .56):
            m.add(t, .071, .4, 670, 565)
            m.add(t, .066, .17, 335, 282)
    elif name == "phase":
        for i in range(3):
            m.add(.12*i, .62, .38, 180 + i*14, 67 + i*11, attack=.06)
        m.hiss(0, .51, .38, 530, 65, .06)
    elif name == "slam":
        m.hiss(0, .08, .95, 7400)
        m.hiss(.003, .24, .86, 490, 80)
        m.add(.002, .18, .95, 183, 44)
        m.hiss(.109, .31, .27, 1630)
    elif name == "bolt":
        m.add(0, .11, .51, 1860, 170)
        m.hiss(.001, .039, .42)
        m.add(.001, .12, .65, 465, 88)
    m.save(name, 1.24)

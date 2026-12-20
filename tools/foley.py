"""Mix short variations from Mosslight's edited one-shots. Run after tools.sound."""
import wave
from pathlib import Path

import numpy as np

SOUND = Path("godot/sound")
RATE = 24000


def sample(name, speed=1.0, gain=1.0, delay=0.0):
    with wave.open(str(SOUND / (name + ".wav"))) as file:
        assert (file.getframerate(), file.getsampwidth(), file.getnchannels()) == (RATE, 2, 1)
        data = np.frombuffer(file.readframes(file.getnframes()), "<i2") / 32768
    if speed < 0:
        data = data[::-1]
    pitched = np.interp(np.arange(0, len(data), abs(speed)), np.arange(len(data)), data)
    return np.pad(pitched * gain, (round(RATE * delay), 0))


def mix(name, duration, *layers):
    t = np.arange(round(RATE * duration)) / RATE
    audio = np.zeros_like(t)
    for layer in layers:
        length = min(len(layer), len(t))
        audio[:length] += layer[:length]
    audio *= np.minimum(1, t / .003) * np.minimum(1, (duration - t) / (.28 * duration)) ** 2
    audio *= min(.78 / abs(audio).max(), .17 / np.std(audio))
    with wave.open(str(SOUND / (name + ".wav")), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes((audio * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    # Movement and changes of shape.
    mix("land", .17, sample("leap", .63), sample("hit", .73, .56))
    mix("flutter", .30, sample("jump", 1.38), sample("leap", 1.42, .71, .06))
    mix("dash", .22, sample("slash", 1.16), sample("leap", .82, .44))
    mix("dive", .34, sample("blade", .81), sample("bat", 1.32, .36))
    mix("bounce", .27, sample("guard", 1.21, .49), sample("leap", 1.32, 1, .027))
    mix("shift", .58, sample("magic", -1.37), sample("leap", .85, 1, .07), sample("cast", .9, .62))
    # Weapons and contact materials.
    mix("whip", .25, sample("slash", 1.32), sample("blade", 1.48, .48), sample("smack", 1.5, .28, .087))
    mix("pike", .39, sample("blade", .71), sample("beetle", 1.73, .34, .024))
    mix("wand", .21, sample("slash", 1.52), sample("guard", .67, .42))
    mix("weak", .32, sample("smack", .87), sample("guard", 1.1, .39, .015))
    mix("resist", .19, sample("hit", .6), sample("beetle", 1.63, .36))
    mix("block", .32, sample("guard", .7), sample("blade", 1.55, .55))
    mix("shatter", .71, sample("smack", .73), sample("guard", .88), sample("magic", 1.2, .73, .056))
    mix("absorb", .37, sample("leap", 1.3), sample("feather", 1.49, .58, .042))
    # Enemy releases. Each pattern has a distinct rhythm.
    mix("rush", .32, sample("slash", .74), sample("beetle", 1.18, .6))
    mix("slam", .49, sample("hit", .56), sample("smack", .62), sample("beetle", .88, .5, .065))
    mix("bolt", .28, sample("cast", 1.73), sample("cap", 1.88, .39))
    mix("fan", .46, *(sample("bolt", speed, .8, i * .076) for i, speed in enumerate([1.21, 1, .84])))
    mix("pulse", .67, sample("bat", .65, .63), sample("bell", 1.8), sample("slash", .54))
    mix("fault", .64, sample("slam", .82), sample("hit", .65, .71, .136))
    mix("bloom", .78, sample("cap", .74), sample("magic", .8, .73))

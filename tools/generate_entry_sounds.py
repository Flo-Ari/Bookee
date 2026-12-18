#!/usr/bin/env python3
"""Generate original dry UI transients (not music) as mono PCM WAV assets."""
from pathlib import Path
import math
import random
import struct
import wave

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / "assets/sounds"

def transient(t, length, freq, decay, noise, rng):
    if t < 0 or t >= length:
        return 0.0
    # Short smooth attack and tail; no clipping, reverberation or ringing melody.
    envelope = min(1.0, t / .0015) * math.exp(-t / decay) * min(1., (length-t) / .004)
    tone = math.sin(2*math.pi*freq*t) + .22*math.sin(2*math.pi*freq*1.62*t)
    return envelope * ((1-noise)*tone/1.22 + noise*rng.uniform(-1,1))

def write(name, duration, clicks):
    rng = random.Random(name)
    samples = []
    for i in range(round(duration * RATE)):
        t = i/RATE
        val = sum(gain*transient(t-offset,length,freq,decay,noise,rng)
                  for offset,length,freq,decay,noise,gain in clicks)
        samples.append(round(max(-1.,min(1.,val*2))*32767))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setparams((1,2,RATE,len(samples),"NONE","not compressed"))
        f.writeframes(struct.pack(f"<{len(samples)}h",*samples))

def generate():
    OUT.mkdir(parents=True, exist_ok=True)
    write("open", .072, [(0,.072,820,.014,.18,.40)])
    write("category", .052, [(0,.052,1280,.010,.25,.34)])
    write("amount", .036, [(0,.036,1820,.0055,.46,.29)])
    write("note", .043, [(0,.043,1010,.008,.47,.25)])
    # Two non-melodic taps, slightly longer than other actions.
    write("complete", .155, [(0,.065,1040,.015,.24,.40),(.070,.085,1040,.020,.18,.34)])

if __name__ == "__main__":
    generate()

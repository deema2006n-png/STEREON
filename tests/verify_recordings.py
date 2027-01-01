"""Recompute the published spectral and direction results from the six WAV files.

    python tests/verify_recordings.py

Checks that the recordings reproduce results/*.csv. This is a reproducibility
check, not a measure of drone-detection accuracy or angular error.
"""
import csv
import sys
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parents[1]
WAV = ROOT / "matlab/02_PART4_REAL_AUDIO/MATLAB-Handoff/recordings"
MIC_SPACING_M, SPEED_OF_SOUND = 0.14, 343.0
failures = 0


def load(name):
    fs, x = wavfile.read(WAV / name)
    assert x.ndim == 2 and x.shape[1] == 2, f"{name}: expected stereo"
    return fs, x.astype(float) / 32768


def report(ok, text):
    global failures
    failures += not ok
    print("PASS" if ok else "FAIL", text)


def rows(name):
    with open(ROOT / "results" / name, newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


for r in rows("TDOA_Real_Directions.csv"):
    fs, x = load(r["AudioFile"])
    seg = x[int(float(r["Start_s"]) * fs):int(float(r["End_s"]) * fs)]
    seg = seg - seg.mean(axis=0)
    left, right = seg.T
    cc = signal.correlate(left, right) / np.sqrt((left @ left) * (right @ right))
    lags = np.arange(-len(left) + 1, len(left))
    keep = np.abs(lags) <= int(MIC_SPACING_M / SPEED_OF_SOUND * fs)
    k = int(lags[keep][np.argmax(cc[keep])])
    angle = float(np.degrees(np.arcsin(k / fs * SPEED_OF_SOUND / MIC_SPACING_M)))
    ok = k == int(r["Lag_samples"]) and abs(angle - float(r["EstimatedAngle_deg_RightPositive"])) < 0.01
    report(ok, f"{r['RecordedPosition']:<7} lag {k:+d} samples, estimated bearing {angle:+.1f} deg")

FILES = {"Drone Playback": "drone-playback-center.wav", "Fan": "fan-center.wav",
         "Room Background": "room-background.wav"}
for r in rows("Energy_Band_Comparison.csv"):
    fs, x = load(FILES[r["Sound"]])
    mono = x.mean(axis=1)
    f, p = signal.welch(mono - mono.mean(), fs, nperseg=4096)
    share = 100 * p[(f >= 3500) & (f <= 6000)].sum() / p[(f >= 100) & (f <= 6000)].sum()
    published = float(r["WholeRecordingPercent"])
    # Welch settings differ slightly from the MATLAB script, hence a 0.5-point tolerance.
    report(abs(share - published) < 0.5,
           f"{r['Sound']:<16} power above 3.5 kHz {share:.1f}% (published {published:.1f}%)")

sys.exit(1 if failures else 0)

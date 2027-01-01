# STEREON: acoustic drone detection and direction finding

**Deema Aldawayan** · Electronic Engineering student, Princess Nourah bint Abdulrahman University (PNU), Riyadh

**1st place, Level 5 engineering projects, Affinity EXPO 2026** (team award)

STEREON is a low-cost embedded sensor that listens for a drone with two microphones, decides on the device whether it hears one, and estimates which side the sound comes from. Our team built it across three courses: Circuits II, Signals & Systems, and Digital Logic Circuit Design.

This is my portfolio version of the project. It holds the work I contributed: **signal processing in MATLAB and Simulink, acoustic visualisation, and two interactive engineering games**. The full system, with firmware, hardware and Verilog, is in the [team repository](https://github.com/mudhishlina-del/stereon).

**[Play the games](https://stereon-games.netlify.app/)** · **[Open the dashboard demo](https://mudhishlina-del.github.io/stereon/demo/)**

![STEREON prototype beside the live dashboard](media/stereon-with-live-dashboard.jpg)

## My contributions

| Area | What I worked on | Where |
|---|---|---|
| Signal processing | Band-pass filtering, FFT, Welch PSD, spectrograms, harmonic features | [`01_CORE_v2_ORIGINAL`](matlab/01_CORE_v2_ORIGINAL) |
| Direction finding | Two-microphone time difference of arrival (TDOA) by cross-correlation, with rejection of unreliable windows | [`sentinel_tdoa.m`](matlab/01_CORE_v2_ORIGINAL/sentinel_tdoa.m) |
| Simulink | Decision-logic model, checked window by window against MATLAB | [`04_SIMULINK`](matlab/04_SIMULINK) |
| Validation | Recording checks, threshold and noise studies, comparison of two filter bands | [`02_PART4_REAL_AUDIO`](matlab/02_PART4_REAL_AUDIO), [`03_ANALYSIS`](matlab/03_ANALYSIS) |
| Visualisation | 3D acoustic scene, 3D product viewer, analysis dashboards | [`05_ACOUSTIC_ATLAS`](matlab/05_ACOUSTIC_ATLAS), [`06_PRODUCT_VIEWER`](matlab/06_PRODUCT_VIEWER) |
| Interactive software | PLAY THE LOGIC and the BEAT STEREON browser arcade | [`games`](games) |
| Hardware | Prototype assembly, shared with the team | [team repository](https://github.com/mudhishlina-del/stereon) |

My band-pass design was also the reference for the team's [fixed-point Verilog filter](https://github.com/mudhishlina-del/stereon/tree/main/digital_logic/filter). Every team member's role is listed in [CONTRIBUTORS.md](CONTRIBUTORS.md).

## System architecture

```mermaid
flowchart LR
  M["2 x INMP441 microphones<br/>14 cm apart, 16 kHz"] --> E["ESP32-S3<br/>TinyML detection, GCC-PHAT bearing"]
  E --> L["Alert state machine<br/>42 gates, 5 flip-flops"]
  L --> A["Display, buzzer, servo"]
  E -->|stereo clips over USB| F
  subgraph P["MATLAB and Simulink (this repository)"]
    F["Band-pass filter"] --> H["FFT and harmonic features"]
    F --> T["TDOA bearing"]
    F --> S["Simulink check"]
    H --> S
  end
  P --> D["Dashboard"]
  L -.->|same verified netlist| G["Browser games (this repository)"]
```

The device makes the live detection with its TinyML model. MATLAB and Simulink are the analysis and verification layer.

## Interactive engineering software

### PLAY THE LOGIC

An educational digital logic game with **5 worlds and 25 levels**. It starts with single gates and ends with the circuit that drives STEREON's alert.

| World | Levels | What the player does |
|---|---:|---|
| Gate Builder | 8 | Builds circuits from truth tables, ending with STEREON's hit detector |
| Binary Rush | 3 | Works with 8-bit values and thresholds against the clock |
| State Master | 6 | Drives the alert state machine one clock edge at a time |
| Chip Doctor | 3 | Injects bit flips and compares Gray, parity and triple-redundant designs |
| Circuit Architect | 5 | Trades off gate count, speed, power and fault tolerance |

| Worlds | Gate Builder |
|---|---|
| ![World selection](media/play-the-logic-worlds.png) | ![Gate Builder level](media/play-the-logic-gate-builder.png) |

### BEAT STEREON

A drone arcade with five levels. The player hovers near STEREON to upload data and must leave before three hits in a row raise the alert. The screen shows the state machine reacting on every clock tick.

![BEAT STEREON with the alert state machine](media/beat-stereon.png)

The public version is a simulation. A distance-based loudness model produces the score, and the team's verified 42-gate netlist decides HIT and ALERT. At the exhibition, a connected version used the real device. The mission and flight model are based on Lina Mudhish's original game.

## Signal processing method

1. **Filter.** A Butterworth band-pass from 100 to 3500 Hz, run as four cascaded second-order sections for numerical stability. The prototype order is 4, which gives an 8th-order band-pass.
2. **Spectral features.** 128 ms windows. The strongest peak between 120 and 500 Hz is the candidate fundamental, and the score is the share of band energy in up to six harmonics.
3. **Direction.** Cross-correlation gives the delay τ between the microphones, and the bearing is θ = arcsin(cτ/d) with d = 0.14 m. Physically impossible delays are rejected before the arcsine.
4. **Verification.** Simulink runs the decision logic separately, and its output is compared with MATLAB for every window.

![MATLAB engineering dashboard](media/engineering-dashboard.png)

| Filter response | Drone playback and room spectrograms |
|---|---|
| ![Butterworth response](media/butterworth_response.png) | ![Spectrograms and PSD](media/spectrograms_psd.png) |

| 3D product viewer | Simulink model |
|---|---|
| ![3D product viewer](media/product-viewer-3d.png) | ![Simulink model](media/simulink_model.png) |

## Results

**Direction estimates from prototype recordings** ([data](results/TDOA_Real_Directions.csv))

| Source position | Lag | Delay | Estimated bearing |
|---|---:|---:|---:|
| Left | −3 samples | −187.5 µs | −27.3° |
| Center | +1 sample | +62.5 µs | +8.8° |
| Right | +4 samples | +250.0 µs | +37.8° |

**Effect of the filter band on direction** ([data](results/Direction_Band_Study_38wav.csv))

| Source | Band | Windows accepted | Accepted windows matching the labelled side |
|---|---|---:|---:|
| Real BetaFPV drone | 100–3500 Hz | 101 / 350 | 62 / 101 (61.4%) |
| Real BetaFPV drone | 300–1200 Hz | 177 / 350 | 117 / 177 (66.1%) |
| Speaker playback | 100–3500 Hz | 396 / 410 | 285 / 396 (72.0%) |
| Speaker playback | 300–1200 Hz | 406 / 410 | 253 / 406 (62.3%) |

For the real drone, the narrower band accepted more windows and agreed with the labels more often. It also stays below the spatial aliasing limit of the 14 cm array, about 1225 Hz.

**MATLAB and Simulink agreement** ([data](results/Simulink_vs_MATLAB_recordings.csv)): 0 decision mismatches over 60 windows. Both confirmed 15 of 20 windows for drone playback, 0 of 20 for a fan and 0 of 20 for room noise.

**Software regression tests** ([data](results/06_software_regression_tests.csv)): 19 of 19 MATLAB cases passed.

### Limits

- The results above are not a drone-detection accuracy. Each of the first three positions was recorded once.
- True source angles were not measured, so the bearings are estimates with no error figure.
- Two microphones give a left or right angle only, not front/back, height or distance.
- The simple spectral rule can be triggered by a loud non-drone tone. This is why the device uses a TinyML classifier.

## Run it

**Games:** download the repository and open [`games/index.html`](games/index.html) in a browser. Nothing needs installing.

**MATLAB** (Signal Processing Toolbox, plus Simulink for the model checks):

```matlab
cd matlab
addpath('01_CORE_v2_ORIGINAL','03_ANALYSIS','05_ACOUSTIC_ATLAS')
RUN_ECE270                       % tests, analysis, Simulink check and dashboard
STEREON_FINAL_DASHBOARD_FIXED    % engineering dashboard from the recordings
ECE270_PART4_PHASE5              % MATLAB and Simulink comparison
STEREON_ATLAS_V4_STABLE          % interactive 3D acoustic scene
```

For the 3D product viewer, run `RUN_STEREON_PRODUCT_VIEWER` from `matlab/06_PRODUCT_VIEWER`.

**Checks without a MATLAB licence** (Python 3 and Node.js):

```bash
pip install -r requirements.txt
python tests/verify_recordings.py      # recomputes direction and spectral results
python tests/independent_check.py      # separate implementation of the algorithms
node tests/check_games.mjs             # game structure and syntax
```

## Repository

```
matlab/    analysis pipeline, studies, Simulink model, 3D visualisation, recordings
games/     PLAY THE LOGIC and BEAT STEREON, with readable source
results/   exported result tables
tests/     checks that run without MATLAB
docs/      pipeline reference, validation notes, sources, changelog
media/     figures, screenshots and photos
```

The MATLAB folders keep their original project names because the scripts locate each other by those names.

## Award and team

<img src="media/first-place-certificate.jpg" alt="First-place certificate beside the STEREON prototype" width="480">

The certificate prints the event name as "INFINITY EXPO".

**Team:** Deema Aldawayan, Lina Mudhish, Arwa Alshangiti and Layan Asiri, with Rand Almuaither in the Signals & Systems group.

Rights, third-party material and a note on AI assistance are in [NOTICE.md](NOTICE.md).

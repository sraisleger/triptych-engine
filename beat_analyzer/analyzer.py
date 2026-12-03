# 2026-06-14  Layered audio analysis pipeline using librosa.

import hashlib
import json

import numpy as np
import librosa


def load_audio(path):
    """Load audio as mono, preserving the original sample rate."""
    y, sr = librosa.load(path, sr=None, mono=True)
    return y, sr


def detect_activity(y, sr, hop_length=512):
    """Return a boolean array: True for active (playing) frames."""
    rms = librosa.feature.rms(y=y, hop_length=hop_length)[0]
    threshold = np.percentile(rms, 15)
    return rms > threshold


def regions_from_activity(active, hop_length, sr, min_duration=2.0):
    """Convert an activity boolean array into timestamped regions."""
    regions = []
    start = None

    for i, value in enumerate(active):
        if value and start is None:
            start = i
        if not value and start is not None:
            region_start = start * hop_length / sr
            region_end = i * hop_length / sr
            if region_end - region_start >= min_duration:
                regions.append({
                    "start": region_start,
                    "end": region_end,
                    "kind": "playing"
                })
            start = None

    if start is not None:
        region_start = start * hop_length / sr
        region_end = len(active) * hop_length / sr
        if region_end - region_start >= min_duration:
            regions.append({
                "start": region_start,
                "end": region_end,
                "kind": "playing"
            })

    return regions


def detect_regions(y, sr, hop_length=512):
    """Level 0: Detect active (playing) regions, filtering silence / count-ins."""
    active = detect_activity(y, sr, hop_length=hop_length)
    return regions_from_activity(active, hop_length, sr)


def detect_bpm(y, sr):
    """Level 1: Estimate BPM for a given audio segment."""
    tempo, _beats = librosa.beat.beat_track(y=y, sr=sr)
    return float(tempo)


def beat_grid(y, sr):
    """Level 2: Generate a beat-grid (timestamps) for a given audio segment."""
    _tempo, beat_frames = librosa.beat.beat_track(y=y, sr=sr)
    return librosa.frames_to_time(beat_frames, sr=sr).tolist()


def onset_strength(y, sr, hop_length=512):
    """Raw onset strength envelope."""
    return librosa.onset.onset_strength(y=y, sr=sr, hop_length=hop_length)


def detect_fills(y, sr, hop_length=512):
    """Detect fill regions where onset density spikes above mean + 2*std."""
    strength = onset_strength(y, sr, hop_length=hop_length)
    mean = np.mean(strength)
    std = np.std(strength)

    fill_mask = strength > (mean + 2 * std)
    times = librosa.frames_to_time(np.arange(len(strength)), sr=sr, hop_length=hop_length)

    fills = []
    start = None
    for i, value in enumerate(fill_mask):
        if value and start is None:
            start = i
        if not value and start is not None:
            fills.append({
                "start": float(times[start]),
                "end": float(times[i]),
                "kind": "fill"
            })
            start = None

    if start is not None:
        fills.append({
            "start": float(times[start]),
            "end": float(times[-1]),
            "kind": "fill"
        })

    return fills


def waveform(y, samples=5000):
    """Down-sample the raw audio into a fixed-length peak envelope for UI waveforms."""
    if len(y) == 0:
        return []
    step = max(1, len(y) // samples)
    return [
        float(np.max(np.abs(y[i:i + step])))
        for i in range(0, len(y), step)
    ]


def groove_vector(y, sr):
    """Level 3: Create a normalized onset envelope for pattern fingerprinting."""
    env = librosa.onset.onset_strength(y=y, sr=sr)
    if env.max() == 0:
        return env.tolist()
    return (env / env.max()).tolist()


def pattern_hash(groove):
    """Generate a simple perceptual hash from a groove vector."""
    vec = np.array(groove)
    quantized = np.round(vec * 15).astype(int)
    digest = hashlib.sha1(quantized.tobytes()).hexdigest()
    return digest[:16]


def analyze(path):
    """Run the full layered analysis pipeline on a single audio file."""
    y, sr = load_audio(path)
    duration = len(y) / sr

    # Level 0 — activity / silence removal
    regions = detect_regions(y, sr)

    segments = []
    all_beats = []
    all_fills = []
    groove = []

    for region in regions:
        start_sample = int(region["start"] * sr)
        end_sample = int(region["end"] * sr)
        clip = y[start_sample:end_sample]

        if len(clip) == 0:
            continue

        # Level 1 — tempo per region
        bpm = detect_bpm(clip, sr)

        segments.append({
            "start": region["start"],
            "end": region["end"],
            "bpm": bpm,
            "confidence": 1.0
        })

        # Level 2 — beat grid per region
        beats = beat_grid(clip, sr)
        offset = region["start"]
        all_beats.extend([b + offset for b in beats])

        # Fill detection per region
        fills = detect_fills(clip, sr)
        for f in fills:
            f["start"] += offset
            f["end"] += offset
        all_fills.extend(fills)

        # Level 3 — fingerprint
        groove.extend(groove_vector(clip, sr))

    return {
        "duration": duration,
        "regions": regions,
        "segments": segments,
        "beats": all_beats,
        "fills": all_fills,
        "waveform": waveform(y),
        "pattern_hash": pattern_hash(groove) if groove else None
    }

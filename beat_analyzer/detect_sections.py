#!/usr/bin/env python3
"""
detect_sections.py — Section detection for Triptych engine.

Reads a transient map JSON + audio file, detects section boundaries by:
  1. RMS energy steps (sudden loudness changes)
  2. Vocal entry/exit (mid/high band onset density ratio)
  3. Onset density shifts (percussive activity changes)
  4. Spectral contrast changes (band-shift events)
Snaps boundaries to beat grid, merges close ones, classifies sections.

Usage:
  python3 detect_sections.py <audio_path> <transient_map_path> <output_path>

Output JSON:
  {
    "version": 1,
    "sections": [
      {
        "position": 0,
        "kind": "intro",
        "label": "intro",
        "start_time": 0.0,
        "end_time": 8.53,
        "energy": 0.34,
        "onset_density": 0.12,
        "vocal_present": false,
        "confidence": 0.85
      },
      ...
    ],
    "boundary_count": 7,
    "detector_version": "triptych-1.0"
  }
"""

import sys
import os
import json
import types

# Stub missing C extensions before librosa import (same as MED analyzer)
bz2_stub = types.ModuleType("_bz2")
bz2_stub.BZ2Compressor = type("BZ2Compressor", (), {"__init__": lambda self, *a, **k: None, "compress": lambda self, d: b"", "flush": lambda self: b""})
bz2_stub.BZ2Decompressor = type("BZ2Decompressor", (), {"__init__": lambda self, *a, **k: None, "decompress": lambda self, d: d, "eof": True})
sys.modules["_bz2"] = bz2_stub

lzma_stub = types.ModuleType("_lzma")
lzma_stub.LZMACompressor = type("LZMACompressor", (), {"__init__": lambda self, *a, **k: None, "compress": lambda self, d: b"", "flush": lambda self: b""})
lzma_stub.LZMADecompressor = type("LZMADecompressor", (), {"__init__": lambda self, *a, **k: None, "decompress": lambda self, d: d, "eof": True, "needs_input": False})
lzma_stub.LZMAError = type("LZMAError", (Exception,), {})
lzma_stub._encode_filter_properties = lambda *a, **k: b""
lzma_stub._decode_filter_properties = lambda *a, **k: None
lzma_stub.FORMAT_AUTO = 0
lzma_stub.FORMAT_XZ = 1
lzma_stub.FORMAT_ALONE = 2
lzma_stub.FORMAT_RAW = 3
lzma_stub.CHECK_NONE = 0
lzma_stub.CHECK_CRC32 = 1
lzma_stub.CHECK_CRC64 = 4
lzma_stub.CHECK_SHA256 = 8
lzma_stub.CHECK_ID_MAX = 15
lzma_stub.CHECK_UNKNOWN = 16
sys.modules["_lzma"] = lzma_stub

import numpy as np
import librosa

DETECTOR_VERSION = "triptych-1.1"

# Analysis parameters
HOP_LENGTH = 512
FRAME_LENGTH = 2048
MIN_SECTION_SECONDS = 12.0
MERGE_DISTANCE_BARS = 8
VOCAL_BANDS = ["mid", "high"]
PERCUSSIVE_BANDS = ["kick", "snare"]
MAX_SECTIONS = 12


def load_transient_map(map_path):
    with open(map_path) as f:
        return json.load(f)


def compute_rms_envelope(y, sr, hop_length=HOP_LENGTH):
    rms = librosa.feature.rms(y=y, frame_length=FRAME_LENGTH, hop_length=hop_length)[0]
    times = librosa.frames_to_time(np.arange(len(rms)), sr=sr, hop_length=hop_length)
    return rms, times


def compute_spectral_contrast(y, sr, hop_length=HOP_LENGTH):
    sc = librosa.feature.spectral_contrast(y=y, sr=sr, hop_length=hop_length, n_bands=6)
    return sc, librosa.frames_to_time(np.arange(sc.shape[1]), sr=sr, hop_length=hop_length)


def compute_onset_density(y, sr, hop_length=HOP_LENGTH, window_seconds=2.0):
    onset_env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=hop_length)
    frames_per_window = int(window_seconds * sr / hop_length)
    if frames_per_window < 1:
        frames_per_window = 1
    # Sliding window mean
    kernel = np.ones(frames_per_window) / frames_per_window
    density = np.convolve(onset_env, kernel, mode='same')
    times = librosa.frames_to_time(np.arange(len(density)), sr=sr, hop_length=hop_length)
    return density, times


def detect_energy_steps(rms, times, threshold_factor=3.0):
    """Detect sudden RMS energy changes (steps). Only large jumps qualify."""
    if len(rms) < 20:
        return []
    # Heavy smoothing to avoid micro-fluctuations
    kernel_size = 15
    smoothed = np.convolve(rms, np.ones(kernel_size)/kernel_size, mode='same')
    diff = np.abs(np.diff(smoothed))
    mean_diff = np.mean(diff)
    std_diff = np.std(diff)
    if mean_diff == 0:
        return []
    # Use mean + 3*std as threshold, plus an absolute floor
    threshold = max(mean_diff + 3 * std_diff, 0.05)
    candidates = []
    last_added = -100.0
    for i in range(1, len(diff)):
        if diff[i] > threshold and times[i] - last_added > MIN_SECTION_SECONDS:
            candidates.append(float(times[i]))
            last_added = times[i]
    return candidates


def detect_vocal_boundaries(h_rms, p_rms, sr, hop_length=HOP_LENGTH, window_seconds=6.0):
    """Detect vocal entry/exit by looking at harmonic/percussive energy ratio.
    Only fires on sustained transitions (not momentary dips).
    Takes pre-computed h_rms and p_rms from a single global HPSS pass."""
    times = librosa.frames_to_time(np.arange(len(h_rms)), sr=sr, hop_length=hop_length)

    total = h_rms + p_rms + 1e-10
    vocal_ratio = h_rms / total

    # Heavy smoothing — only sustained transitions matter
    frames_per_window = int(window_seconds * sr / hop_length)
    if frames_per_window < 1:
        frames_per_window = 1
    kernel = np.ones(frames_per_window) / frames_per_window
    smoothed_ratio = np.convolve(vocal_ratio, kernel, mode='same')

    # Use 25th/75th percentile as thresholds for vocal/no-vocal
    low_threshold = np.percentile(smoothed_ratio, 25)
    high_threshold = np.percentile(smoothed_ratio, 75)

    candidates = []
    # State machine: only transition when crossing well past the thresholds
    if len(smoothed_ratio) == 0:
        return candidates
    state = "vocal" if smoothed_ratio[0] > np.median(smoothed_ratio) else "no_vocal"
    for i in range(1, len(smoothed_ratio)):
        if state == "no_vocal" and smoothed_ratio[i] > high_threshold:
            candidates.append(float(times[i]))
            state = "vocal"
        elif state == "vocal" and smoothed_ratio[i] < low_threshold:
            candidates.append(float(times[i]))
            state = "no_vocal"
    return candidates


def detect_onset_density_shifts(density, times, threshold_factor=3.0):
    """Detect significant changes in onset density. Only large sustained shifts."""
    if len(density) < 20:
        return []
    # Smooth heavily
    kernel_size = 15
    smoothed = np.convolve(density, np.ones(kernel_size)/kernel_size, mode='same')
    diff = np.abs(np.diff(smoothed))
    mean_diff = np.mean(diff)
    std_diff = np.std(diff)
    if mean_diff == 0:
        return []
    threshold = mean_diff + 3 * std_diff
    candidates = []
    last_added = -100.0
    for i in range(1, len(diff)):
        if diff[i] > threshold and times[i] - last_added > MIN_SECTION_SECONDS:
            candidates.append(float(times[i]))
            last_added = times[i]
    return candidates


def detect_band_shifts(contrast, times, threshold_factor=3.0):
    """Detect spectral contrast changes (frequency content shifts). Only major shifts."""
    if contrast.shape[1] < 20:
        return []
    centroid = np.mean(contrast, axis=0)
    # Heavy smoothing
    kernel_size = 15
    smoothed = np.convolve(centroid, np.ones(kernel_size)/kernel_size, mode='same')
    diff = np.abs(np.diff(smoothed))
    mean_diff = np.mean(diff)
    std_diff = np.std(diff)
    if mean_diff == 0:
        return []
    threshold = mean_diff + 3 * std_diff
    candidates = []
    last_added = -100.0
    for i in range(1, len(diff)):
        if diff[i] > threshold and times[i] - last_added > MIN_SECTION_SECONDS:
            candidates.append(float(times[i]))
            last_added = times[i]
    return candidates


def snap_to_beat(timestamp, beat_times):
    """Snap a timestamp to the nearest beat time."""
    if not beat_times:
        return timestamp
    beats = np.array(beat_times)
    idx = np.argmin(np.abs(beats - timestamp))
    return float(beats[idx])


def merge_boundaries(boundaries, beat_times, bpm, min_bars=MERGE_DISTANCE_BARS):
    """Merge boundaries that are closer than min_bars apart."""
    if not boundaries:
        return []
    if bpm is None or bpm <= 0:
        min_seconds = MIN_SECTION_SECONDS
    else:
        beats_per_bar = 4
        min_seconds = min_bars * beats_per_bar * 60.0 / bpm
    min_seconds = max(min_seconds, MIN_SECTION_SECONDS)

    merged = [boundaries[0]]
    for b in boundaries[1:]:
        if b - merged[-1] >= min_seconds:
            merged.append(b)
    return merged


def enforce_max_sections(merged, duration, max_sections=MAX_SECTIONS):
    """If we have too many sections, keep only the strongest boundaries."""
    if len(merged) <= max_sections + 1:
        return merged
    # Evenly sample to get max_sections boundaries (including 0 and duration)
    step = len(merged) / (max_sections + 1)
    indices = [int(i * step) for i in range(max_sections + 1)]
    indices = sorted(set(indices))
    if indices[0] != 0:
        indices.insert(0, 0)
    if merged[indices[-1]] < duration - 1.0:
        indices.append(len(merged) - 1)
    return [merged[i] for i in indices]


def classify_section(position, total_sections, start, end, rms, vocal_present, onset_density, duration):
    """Classify a section based on position and features."""
    section_duration = end - start
    relative_pos = position / max(total_sections - 1, 1)

    # Position-based heuristics
    if position == 0:
        if section_duration < duration * 0.15:
            return "intro"
        return "verse"
    if position == total_sections - 1:
        if section_duration < duration * 0.15:
            return "outro"
        return "verse"

    # Energy-based classification
    mean_rms = float(np.mean(rms)) if len(rms) > 0 else 0.0
    mean_density = float(np.mean(onset_density)) if len(onset_density) > 0 else 0.0

    # High energy + vocal = likely chorus
    if mean_rms > 0.15 and vocal_present:
        return "chorus"

    # Low energy = bridge or breakdown
    if mean_rms < 0.05:
        return "bridge"

    # High onset density but low vocal = instrumental/drop
    if mean_density > 0.3 and not vocal_present:
        return "instrumental"

    # Default
    if relative_pos < 0.33:
        return "verse"
    elif relative_pos < 0.66:
        return "chorus" if vocal_present else "instrumental"
    else:
        return "verse"


def detect_sections(audio_path, tmap):
    """Main section detection pipeline."""
    y, sr = librosa.load(audio_path, sr=None, mono=True)
    duration = len(y) / sr
    beat_times = tmap.get("beat_times", [])
    bpm = tmap.get("bpm")

    # Compute features
    rms, rms_times = compute_rms_envelope(y, sr)
    onset_density, od_times = compute_onset_density(y, sr)
    contrast, contrast_times = compute_spectral_contrast(y, sr)

    # HPSS: run once globally, reuse for vocal boundaries + per-section vocal presence
    h, p = librosa.effects.hpss(y)
    h_rms = librosa.feature.rms(y=h, frame_length=FRAME_LENGTH, hop_length=HOP_LENGTH)[0]
    p_rms = librosa.feature.rms(y=p, frame_length=FRAME_LENGTH, hop_length=HOP_LENGTH)[0]

    # Detect candidate boundaries from all features
    energy_boundaries = detect_energy_steps(rms, rms_times)
    vocal_boundaries = detect_vocal_boundaries(h_rms, p_rms, sr)
    density_boundaries = detect_onset_density_shifts(onset_density, od_times)
    band_boundaries = detect_band_shifts(contrast, contrast_times)

    # Combine all candidates
    all_candidates = sorted(set(
        energy_boundaries + vocal_boundaries + density_boundaries + band_boundaries
    ))

    # Always include 0 and duration as boundaries
    if not all_candidates or all_candidates[0] > 0.5:
        all_candidates.insert(0, 0.0)
    if all_candidates[-1] < duration - 0.5:
        all_candidates.append(duration)

    # Snap to beat grid
    snapped = [snap_to_beat(t, beat_times) for t in all_candidates]
    snapped = sorted(set(snapped))

    # Merge close boundaries
    merged = merge_boundaries(snapped, beat_times, bpm)

    # Ensure 0 and duration are included
    if merged[0] > 0.5:
        merged.insert(0, 0.0)
    if merged[-1] < duration - 0.5:
        merged.append(duration)

    # Cap at MAX_SECTIONS if we still have too many
    merged = enforce_max_sections(merged, duration)

    # Build sections
    sections = []
    for i in range(len(merged) - 1):
        start = merged[i]
        end = merged[i + 1]

        # Extract features for this section
        start_idx = np.searchsorted(rms_times, start)
        end_idx = np.searchsorted(rms_times, end)
        section_rms = rms[start_idx:end_idx]

        od_start = np.searchsorted(od_times, start)
        od_end = np.searchsorted(od_times, end)
        section_density = onset_density[od_start:od_end]

        # Vocal presence: slice from global HPSS results (no recomputation)
        start_sample = int(start * sr)
        end_sample = int(end * sr)
        h_section = h[start_sample:end_sample]
        p_section = p[start_sample:end_sample]
        h_rms_section = float(np.sqrt(np.mean(h_section**2))) if len(h_section) > 0 else 0.0
        p_rms_section = float(np.sqrt(np.mean(p_section**2))) if len(p_section) > 0 else 0.0
        vocal_present = h_rms_section > p_rms_section * 0.3 and h_rms_section > 0.01

        mean_rms = float(np.mean(section_rms)) if len(section_rms) > 0 else 0.0
        mean_density = float(np.mean(section_density)) if len(section_density) > 0 else 0.0

        kind = classify_section(
            i, len(merged) - 1, start, end, section_rms, vocal_present, section_density, duration
        )

        # Confidence: higher when more features agree
        confidence = 0.5
        if len(energy_boundaries) > 0:
            confidence += 0.1
        if len(vocal_boundaries) > 0:
            confidence += 0.1
        if len(density_boundaries) > 0:
            confidence += 0.1
        if len(band_boundaries) > 0:
            confidence += 0.1
        confidence = min(confidence, 0.95)

        sections.append({
            "position": i,
            "kind": kind,
            "label": kind,
            "start_time": round(start, 3),
            "end_time": round(end, 3),
            "energy": round(mean_rms, 4),
            "onset_density": round(mean_density, 4),
            "vocal_present": vocal_present,
            "confidence": round(confidence, 2)
        })

    return {
        "version": 1,
        "sections": sections,
        "boundary_count": len(merged) - 1,
        "detector_version": DETECTOR_VERSION
    }


def main():
    if len(sys.argv) < 4:
        print(json.dumps({"error": "usage: detect_sections.py <audio_path> <transient_map_path> <output_path>"}))
        sys.exit(1)

    audio_path = sys.argv[1]
    map_path = sys.argv[2]
    output_path = sys.argv[3]

    if not os.path.exists(audio_path):
        print(json.dumps({"error": f"audio file not found: {audio_path}"}))
        sys.exit(1)
    if not os.path.exists(map_path):
        print(json.dumps({"error": f"transient map not found: {map_path}"}))
        sys.exit(1)

    try:
        tmap = load_transient_map(map_path)
        result = detect_sections(audio_path, tmap)

        os.makedirs(os.path.dirname(output_path) or ".", exist_ok=True)
        with open(output_path, "w") as f:
            json.dump(result, f, separators=(",", ":"))

        print(json.dumps({
            "sections": len(result["sections"]),
            "boundary_count": result["boundary_count"],
            "error": None
        }))
    except Exception as e:
        print(json.dumps({"sections": 0, "boundary_count": 0, "error": str(e)}))
        sys.exit(1)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
Beat-grid extraction & phase alignment for drum track substitution.

Extracts beat positions (kick-weighted), tempo, and per-band onset stats
from drum tracks, then computes optimal rate + offset to align beat grids
between pairs of tracks.

Usage:
    python transient_align.py --manifest /path/to/manifest.json [--output results.json]
    python transient_align.py track1.mp3 track2.mp3 [--output results.json]
"""

import argparse
import json
import os
import sys
import types
from pathlib import Path

# Stub out missing C extensions before any librosa import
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
import soundfile as sf
from scipy.signal import butter, sosfiltfilt


BANDS = {
    "kick":  (20, 150),
    "snare": (600, 1200),
    "hats":  (4000, 12000),
}


def _load_audio(filepath, sr=22050):
    y, orig_sr = sf.read(filepath, dtype="float32", always_2d=False)
    if y.ndim > 1:
        y = y.mean(axis=1)
    if orig_sr != sr:
        y = librosa.resample(y, orig_sr=orig_sr, target_sr=sr)
    return y, sr


def analyze_track(filepath, sr=22050):
    """Extract beats, tempo, and per-band onset stats from a drum track."""
    y, sr = _load_audio(filepath, sr)
    duration = len(y) / sr
    hop = 512

    # Full-band onset envelope + beat tracking
    full_env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=hop)
    tempo, beat_frames = librosa.beat.beat_track(onset_envelope=full_env, sr=sr, hop_length=hop)
    beat_times = librosa.frames_to_time(beat_frames, sr=sr, hop_length=hop)

    # Also try with kick-weighted envelope for better downbeat detection
    nyq = sr / 2.0
    sos_kick = butter(4, [20 / nyq, 150 / nyq], btype="band", output="sos")
    y_kick = sosfiltfilt(sos_kick, y)
    kick_env = librosa.onset.onset_strength(y=y_kick, sr=sr, hop_length=hop)
    tempo_kick, beat_frames_kick = librosa.beat.beat_track(onset_envelope=kick_env, sr=sr, hop_length=hop)
    beat_times_kick = librosa.frames_to_time(beat_frames_kick, sr=sr, hop_length=hop)

    # Per-band onset stats
    band_stats = {}
    for band_name, (f_lo, f_hi) in BANDS.items():
        low = f_lo / nyq
        high = min(f_hi / nyq, 0.99)
        if low >= high:
            continue
        sos = butter(4, [low, high], btype="band", output="sos")
        y_band = sosfiltfilt(sos, y)
        env = librosa.onset.onset_strength(y=y_band, sr=sr, hop_length=hop)
        onset_frames = librosa.onset.onset_detect(
            onset_envelope=env, sr=sr, hop_length=hop,
            backtrack=True, pre_max=3, post_max=3, pre_avg=3, post_avg=5, delta=0.07, wait=4
        )
        onset_times = librosa.frames_to_time(onset_frames, sr=sr, hop_length=hop)
        band_stats[band_name] = {
            "onset_count": len(onset_times),
            "onset_rate": round(len(onset_times) / duration, 2),
            "first_10_onsets": [round(t, 4) for t in onset_times[:10]],
        }

    # Inter-beat intervals
    ibis = np.diff(beat_times)
    median_ibi = float(np.median(ibis)) if len(ibis) > 0 else 0
    mean_ibi = float(np.mean(ibis)) if len(ibis) > 0 else 0
    ibi_std = float(np.std(ibis)) if len(ibis) > 0 else 0

    return {
        "duration": round(duration, 3),
        "sr": sr,
        "tempo": round(float(tempo), 2),
        "tempo_kick": round(float(tempo_kick), 2),
        "beat_count": len(beat_times),
        "beat_times": [round(t, 4) for t in beat_times[:100]],
        "beat_times_kick": [round(t, 4) for t in beat_times_kick[:100]],
        "median_ibi": round(median_ibi, 4),
        "mean_ibi": round(mean_ibi, 4),
        "ibi_std": round(ibi_std, 4),
        "ibi_cv": round(ibi_std / mean_ibi, 4) if mean_ibi > 0 else 0,
        "first_beat": round(float(beat_times[0]), 4) if len(beat_times) > 0 else 0,
        "bands": band_stats,
    }


def align_beat_grids(track_a, track_b, max_offset=20.0, offset_step=0.001):
    """Compute optimal rate and offset to align beat grid of track_b to track_a.

    Strategy:
    1. Compute tempo ratio (rate) from median IBIs
    2. Rescale track_b's beat times by the rate
    3. Sweep offsets to find the phase that minimizes beat-to-beat distance

    Returns alignment dict with rate, offset, and quality metrics.
    """
    beats_a = np.array(track_a["beat_times"])
    beats_b = np.array(track_b["beat_times"])

    if len(beats_a) < 4 or len(beats_b) < 4:
        return {"rate": 1.0, "offset": 0.0, "quality": 0.0, "note": "insufficient beats"}

    # Tempo ratio: how much to speed up/slow down B to match A's tempo
    ibi_a = track_a["median_ibi"]
    ibi_b = track_b["median_ibi"]
    rate = ibi_b / ibi_a if ibi_a > 0 and ibi_b > 0 else 1.0

    # Rescale B's beat times (if B plays at `rate`x, its beats occur at time/rate)
    beats_b_scaled = beats_b / rate

    # Phase alignment: find offset that best aligns the two beat grids
    best_offset = 0.0
    best_cost = float("inf")

    # Use first 30 beats of each for speed
    a = beats_a[:30]
    b = beats_b_scaled[:30]

    offsets = np.arange(-max_offset, max_offset, offset_step)
    for offset in offsets:
        b_shifted = b + offset

        # Cost: bidirectional minimum distance
        # For each A beat, find nearest B beat
        cost_a = sum(np.min(np.abs(b_shifted - ta)) for ta in a) if len(b_shifted) > 0 else 0
        # For each B beat, find nearest A beat
        cost_b = sum(np.min(np.abs(a - tb)) for tb in b_shifted) if len(a) > 0 else 0

        total_cost = (cost_a + cost_b) / (len(a) + len(b_shifted))

        if total_cost < best_cost:
            best_cost = total_cost
            best_offset = offset

    # Quality: 1 - normalized_cost (0 = no alignment, 1 = perfect)
    ref_ibi = max(ibi_a, 0.01)
    quality = max(0.0, 1.0 - best_cost / (ref_ibi * 0.5))

    return {
        "rate": round(rate, 4),
        "offset": round(best_offset, 4),
        "cost": round(best_cost, 4),
        "quality": round(quality, 4),
        "tempo_a": track_a["tempo"],
        "tempo_b": track_b["tempo"],
        "ibi_a": round(ibi_a, 4),
        "ibi_b": round(ibi_b, 4),
    }


def analyze_manifest(manifest_path):
    with open(manifest_path) as f:
        manifest = json.load(f)

    sources = manifest.get("sources", [])
    base_dir = os.path.dirname(manifest_path)

    tracks = []
    for s in sources:
        url = s["url"]
        candidates = [os.path.join(base_dir, url), url]
        filepath = None
        for c in candidates:
            if os.path.isfile(c):
                filepath = c
                break
        if not filepath:
            print(f"  WARNING: could not find {url} for source {s['id']}")
            continue
        tracks.append({"id": s["id"], "label": s.get("label", s["id"]), "path": filepath, "bpm_manifest": s.get("bpm")})

    # Analyze each track individually
    print(f"\nAnalyzing {len(tracks)} tracks individually...")
    track_data = {}
    for t in tracks:
        print(f"  {t['id']:12s} ({t['label']})...", end=" ")
        data = analyze_track(t["path"])
        data["id"] = t["id"]
        data["label"] = t["label"]
        data["bpm_manifest"] = t["bpm_manifest"]
        track_data[t["id"]] = data
        print(f"tempo={data['tempo']:.1f} (manifest={t['bpm_manifest']})  beats={data['beat_count']}  ibi={data['median_ibi']:.4f}s  cv={data['ibi_cv']:.3f}  first_beat={data['first_beat']:.3f}s")

    # Analyze all pairs for beat-grid alignment
    print(f"\nComputing beat-grid alignment for {len(tracks) * (len(tracks)-1) // 2} pairs...")
    pairs = []
    for i in range(len(tracks)):
        for j in range(i + 1, len(tracks)):
            ta = track_data[tracks[i]["id"]]
            tb = track_data[tracks[j]["id"]]
            print(f"  {tracks[i]['id']:12s} x {tracks[j]['id']:12s}...", end=" ")
            align = align_beat_grids(ta, tb)
            print(f"rate={align['rate']:.4f}  offset={align['offset']:+.4f}s  quality={align['quality']:.3f}")
            pairs.append({
                "source_a_id": tracks[i]["id"],
                "source_b_id": tracks[j]["id"],
                "label_a": tracks[i]["label"],
                "label_b": tracks[j]["label"],
                "alignment": align,
            })

    return {
        "manifest": manifest_path,
        "track_count": len(tracks),
        "tracks": list(track_data.values()),
        "pairs": pairs,
    }


def main():
    parser = argparse.ArgumentParser(description="Beat-grid extraction & phase alignment for drum tracks")
    parser.add_argument("tracks", nargs="*", help="Two audio file paths to compare")
    parser.add_argument("--manifest", help="Manifest JSON with sources to analyze all pairs")
    parser.add_argument("--output", "-o", default=None, help="Output JSON file path")
    args = parser.parse_args()

    if args.manifest:
        print(f"Analyzing manifest: {args.manifest}")
        result = analyze_manifest(args.manifest)
    elif len(args.tracks) >= 2:
        print(f"Analyzing: {args.tracks[0]} x {args.tracks[1]}")
        ta = analyze_track(args.tracks[0])
        tb = analyze_track(args.tracks[1])
        align = align_beat_grids(ta, tb)
        result = {"track_a": ta, "track_b": tb, "alignment": align}
    else:
        parser.error("Provide either --manifest or two audio file paths")

    output_path = args.output
    if not output_path:
        if args.manifest:
            base = os.path.splitext(args.manifest)[0]
            output_path = f"{base}_transients.json"
        else:
            output_path = "transient_analysis.json"

    with open(output_path, "w") as f:
        json.dump(result, f, indent=2)
    print(f"\nResults written to {output_path}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
Batch audio analysis — reads a JSON list of files to analyze,
detects BPM via librosa, generates transient maps, outputs results JSON.

Usage:
    python batch_analyze.py input.json output.json [--verbose] [--limit N]

Input:  [{"id": "...", "suno_id": "...", "file_path": "/abs/path.mp3"}, ...]
Output: [{"id": "...", "bpm": 120.5, "transient_map_path": "/abs/path.json", "error": null}, ...]
"""

import json
import os
import sys
import types
import time
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor, as_completed

# Stub missing C extensions before librosa import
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
from scipy.signal import butter, sosfiltfilt

MED_ROOT = Path(__file__).resolve().parent.parent
TRANSIENT_MAPS_DIR = MED_ROOT / "proxy" / "triptych" / "prj" / "transient_maps"

BANDS = [
    {"name": "sub",   "low": 20,   "high": 80},
    {"name": "kick",  "low": 60,   "high": 120},
    {"name": "snare", "low": 150,  "high": 400},
    {"name": "mid",   "low": 400,  "high": 2000},
    {"name": "high",  "low": 2000, "high": 8000},
    {"name": "air",   "low": 8000, "high": 16000},
]


def bandpass_filter(y, sr, low, high, order=4):
    nyq = 0.5 * sr
    low_n = max(low / nyq, 0.001)
    high_n = min(high / nyq, 0.999)
    if low_n >= high_n:
        return y.copy()
    sos = butter(order, [low_n, high_n], btype="band", output="sos")
    return sosfiltfilt(sos, y)


def generate_transient_map(y, sr, hop_length=512):
    tempo, beat_frames = librosa.beat.beat_track(y=y, sr=sr, hop_length=hop_length)
    tempo_val = float(np.asarray(tempo).item())
    beat_times = librosa.frames_to_time(beat_frames, sr=sr, hop_length=hop_length).tolist()

    onset_env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=hop_length)

    if len(onset_env) > 500:
        step = len(onset_env) // 500
        onset_env_ds = onset_env[::step].tolist()
    else:
        onset_env_ds = onset_env.tolist()

    band_stats = []
    for band in BANDS:
        filtered = bandpass_filter(y, sr, band["low"], band["high"])
        band_env = librosa.onset.onset_strength(y=filtered, sr=sr, hop_length=hop_length)
        onset_frames = librosa.onset.onset_detect(
            y=filtered, sr=sr, hop_length=hop_length,
            onset_envelope=band_env, pre_max=3, post_max=3,
            pre_avg=3, post_avg=5, delta=0.07, wait=4
        )
        onset_times = librosa.frames_to_time(onset_frames, sr=sr, hop_length=hop_length).tolist()
        band_stats.append({
            "name": band["name"],
            "freq_range": [band["low"], band["high"]],
            "onset_count": len(onset_times),
            "onset_times": onset_times,
            "mean_strength": float(np.mean(band_env)) if len(band_env) > 0 else 0.0,
            "max_strength": float(np.max(band_env)) if len(band_env) > 0 else 0.0,
            "std_strength": float(np.std(band_env)) if len(band_env) > 0 else 0.0,
        })

    return {
        "version": 1,
        "sample_rate": sr,
        "hop_length": hop_length,
        "duration": len(y) / sr,
        "bpm": tempo_val,
        "beat_count": len(beat_times),
        "beat_times": beat_times,
        "onset_envelope": onset_env_ds,
        "band_stats": band_stats,
    }


def analyze_file(file_path):
    try:
        y, sr = librosa.load(file_path, sr=None, mono=True)
        if len(y) == 0:
            return None, None
        tmap = generate_transient_map(y, sr)
        return tmap["bpm"], tmap
    except Exception as e:
        print(f"  ERROR: {e}", file=sys.stderr)
        return None, None


def _process_entry(args):
    """Worker function for ProcessPoolExecutor. Returns a result dict."""
    entry_id, suno_id, file_path, maps_dir = args
    if not file_path or not os.path.exists(file_path):
        return {"id": entry_id, "bpm": None, "transient_map_path": None, "error": "file missing"}

    bpm, tmap = analyze_file(file_path)
    if bpm is None:
        return {"id": entry_id, "bpm": None, "transient_map_path": None, "error": "analysis failed"}

    map_filename = f"{suno_id}.json" if suno_id else f"{entry_id}.json"
    map_path = str(Path(maps_dir) / map_filename)
    with open(map_path, "w") as f:
        json.dump(tmap, f, separators=(",", ":"))

    return {"id": entry_id, "bpm": bpm, "transient_map_path": map_path, "error": None}


def main():
    import argparse
    parser = argparse.ArgumentParser(description="Batch analyze audio files")
    parser.add_argument("input_json", help="JSON file with list of {id, suno_id, file_path}")
    parser.add_argument("output_json", help="Output JSON file for results")
    parser.add_argument("--limit", type=int, default=None, help="Max files to process")
    parser.add_argument("--workers", "-w", type=int, default=4, help="Number of parallel workers (default: 4)")
    parser.add_argument("--verbose", "-v", action="store_true", help="Print per-file progress")
    args = parser.parse_args()

    TRANSIENT_MAPS_DIR.mkdir(parents=True, exist_ok=True)

    with open(args.input_json) as f:
        entries = json.load(f)

    if args.limit:
        entries = entries[:args.limit]

    total = len(entries)
    workers = min(args.workers, total)
    print(f"Analyzing {total} files with {workers} workers...")

    # Build work items
    work_items = [
        (entry["id"], entry.get("suno_id", ""), entry["file_path"], str(TRANSIENT_MAPS_DIR))
        for entry in entries
    ]

    results = []
    analyzed = 0
    errors = 0
    start_time = time.time()

    with ProcessPoolExecutor(max_workers=workers) as executor:
        future_to_entry = {
            executor.submit(_process_entry, item): entries[i]
            for i, item in enumerate(work_items)
        }

        for future in as_completed(future_to_entry):
            entry = future_to_entry[future]
            try:
                result = future.result()
            except Exception as e:
                result = {"id": entry["id"], "bpm": None, "transient_map_path": None, "error": str(e)}

            results.append(result)
            if result["error"]:
                errors += 1
            else:
                analyzed += 1

            if args.verbose:
                status = "OK" if not result["error"] else f"ERR: {result['error']}"
                suno_id = entry.get("suno_id", "")
                print(f"  [{analyzed + errors}/{total}] {suno_id[:12]}... -> {status}")

            if args.verbose and (analyzed + errors) % 10 == 0:
                elapsed = time.time() - start_time
                done = analyzed + errors
                rate = done / elapsed if elapsed > 0 else 0
                eta = (total - done) / rate if rate > 0 else 0
                print(f"  Progress: {analyzed} done, {errors} errors, {rate:.1f} files/s, ETA {eta:.0f}s")

    elapsed = time.time() - start_time
    print(f"\nDone in {elapsed:.1f}s: {analyzed} analyzed, {errors} errors")

    with open(args.output_json, "w") as f:
        json.dump(results, f, separators=(",", ":"))

    print(f"Results written to {args.output_json}")


if __name__ == "__main__":
    main()

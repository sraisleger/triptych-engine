#!/usr/bin/env python3
"""
Analyze a single audio file. Outputs BPM and transient map path as JSON to stdout.

Usage: python analyze_one.py /path/to/audio.mp3 /path/to/output_map.json
"""

import json
import sys
import types
from pathlib import Path

# Stub missing C extensions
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
lzma_stub.FORMAT_AUTO = 0; lzma_stub.FORMAT_XZ = 1; lzma_stub.FORMAT_ALONE = 2; lzma_stub.FORMAT_RAW = 3
lzma_stub.CHECK_NONE = 0; lzma_stub.CHECK_CRC32 = 1; lzma_stub.CHECK_CRC64 = 4; lzma_stub.CHECK_SHA256 = 8
lzma_stub.CHECK_ID_MAX = 15; lzma_stub.CHECK_UNKNOWN = 16
sys.modules["_lzma"] = lzma_stub

import numpy as np
import librosa
from scipy.signal import butter, sosfiltfilt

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


def detect_time_signature(beat_times, tempo_val):
    """
    Infer time signature from beat spacing patterns.
    
    4/4: beats group in 4s, downbeat every 4 beats
    6/8: beats group in 3s (dotted quarter pulse) or 6s (eighth notes)
    
    librosa often reports 6/8 tempo as the eighth-note rate (~170+ BPM),
    when the perceived tempo is half that (~85 BPM).
    
    Returns: {"signature": "4/4"|"6/8"|"3/4"|"unknown", "confidence": float, "perceived_bpm": float}
    """
    if len(beat_times) < 8:
        return {"signature": "unknown", "confidence": 0.0, "perceived_bpm": tempo_val}
    
    intervals = np.diff(beat_times)
    median_interval = np.median(intervals)
    
    # Normalize intervals to beat units
    normalized = intervals / median_interval
    
    # Check for 3-beat grouping (6/8 or 3/4):
    # In 6/8, beats come in groups of 3 with the first being the downbeat.
    # The pattern repeats every 3 beats: strong-weak-weak
    # Check autocorrelation at lag 3 vs lag 4
    if len(normalized) >= 12:
        # Build a strength profile from onset envelope aligned to beats
        # Simple approach: look at interval variance within groups of 3 vs 4
        group_3_var = []
        group_4_var = []
        for i in range(0, len(intervals) - 3, 1):
            group_3 = intervals[i:i+3]
            group_3_var.append(np.std(group_3) / median_interval)
        for i in range(0, len(intervals) - 4, 1):
            group_4 = intervals[i:i+4]
            group_4_var.append(np.std(group_4) / median_interval)
        
        mean_3_var = np.mean(group_3_var) if group_3_var else 1.0
        mean_4_var = np.mean(group_4_var) if group_4_var else 1.0
        
        # Lower variance = better grouping fit
        # 6/8 detection: high BPM + 3-beat grouping fits better
        if tempo_val > 150 and mean_3_var < mean_4_var * 0.85:
            perceived = tempo_val / 2.0 if tempo_val > 140 else tempo_val / 1.5
            confidence = min(1.0, (mean_4_var - mean_3_var) / mean_4_var + 0.3)
            return {"signature": "6/8", "confidence": float(confidence), "perceived_bpm": float(perceived)}
        
        # 3/4 detection: moderate BPM + 3-beat grouping
        if tempo_val <= 150 and mean_3_var < mean_4_var * 0.80:
            confidence = min(1.0, (mean_4_var - mean_3_var) / mean_4_var + 0.2)
            return {"signature": "3/4", "confidence": float(confidence), "perceived_bpm": float(tempo_val)}
    
    # High BPM heuristic: if BPM > 160, likely 6/8 detected as doubled eighth notes
    if tempo_val > 160:
        return {"signature": "6/8", "confidence": 0.5, "perceived_bpm": float(tempo_val / 2.0)}
    
    # Default: 4/4
    return {"signature": "4/4", "confidence": 0.8, "perceived_bpm": float(tempo_val)}


def main():
    if len(sys.argv) < 3:
        print(json.dumps({"error": "usage: analyze_one.py <audio_path> <output_map_path>"}))
        sys.exit(1)

    audio_path = sys.argv[1]
    map_path = sys.argv[2]

    try:
        y, sr = librosa.load(audio_path, sr=None, mono=True)
        if len(y) == 0:
            print(json.dumps({"error": "empty audio"}))
            sys.exit(1)
        tmap = generate_transient_map(y, sr)
        ts_info = detect_time_signature(tmap["beat_times"], tmap["bpm"])
        tmap["time_signature"] = ts_info["signature"]
        tmap["time_signature_confidence"] = ts_info["confidence"]
        tmap["perceived_bpm"] = ts_info["perceived_bpm"]
        Path(map_path).parent.mkdir(parents=True, exist_ok=True)
        with open(map_path, "w") as f:
            json.dump(tmap, f, separators=(",", ":"))
        print(json.dumps({
            "bpm": tmap["bpm"],
            "time_signature": ts_info["signature"],
            "perceived_bpm": ts_info["perceived_bpm"],
            "transient_map_path": map_path,
            "error": None
        }))
    except Exception as e:
        print(json.dumps({"bpm": None, "transient_map_path": None, "error": str(e)}))


if __name__ == "__main__":
    main()

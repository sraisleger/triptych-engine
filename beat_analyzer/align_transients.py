#!/usr/bin/env python3
"""
TransientAligner — cross-correlates onset envelopes at section boundaries.
Two-stage: coarse (onset envelope, ±5s, ~100ms res) then fine (low-band, ±150ms).

Usage: python3 align_transients.py <transient_map_a> <transient_map_b> <start_a> <start_b> <output_json>

Output JSON: { "offset_ms": int, "correlation": float, "coarse_peak_lag": float, "fine_peak_lag": float }
"""

import json
import sys
import numpy as np


WINDOW_COARSE = 5.0       # ±5 seconds
WINDOW_FINE = 0.150       # ±150ms
SAMPLE_RATE_FINE = 1000   # 1ms resolution for fine stage
ONSET_HZ = 10             # 10Hz onset envelope


def load_transient_map(path):
    with open(path) as f:
        return json.load(f)


def extract_onset_envelope(tmap, center_time, window=WINDOW_COARSE, hz=ONSET_HZ):
    """Extract onset envelope around center_time at given Hz."""
    band_stats = tmap.get("band_stats", [])
    if not band_stats:
        return None

    # Sum onset strengths across all bands as a simple envelope
    # Each band_stat has: onset_times, onset_strengths, mean_strength, etc.
    n_samples = int(window * 2 * hz)
    envelope = np.zeros(n_samples)
    start = center_time - window
    end = center_time + window

    for band in band_stats:
        times = np.array(band.get("onset_times", []))
        strengths = np.array(band.get("onset_strengths", []))
        if len(times) == 0 or len(strengths) == 0:
            continue
        # Filter to window
        mask = (times >= start) & (times <= end)
        if not mask.any():
            continue
        t_win = times[mask]
        s_win = strengths[mask]
        # Resample to regular grid
        grid = np.linspace(start, end, n_samples, endpoint=False)
        dt = 1.0 / hz
        for i, g in enumerate(grid):
            # Find onsets within dt of this grid point
            close = (t_win >= g) & (t_win < g + dt)
            if close.any():
                envelope[i] += s_win[close].sum()

    # Normalize
    if envelope.max() > 0:
        envelope = envelope / envelope.max()

    return envelope


def extract_beat_density(tmap, center_time, window=WINDOW_COARSE, hz=ONSET_HZ):
    """Extract beat density as fallback when onset strengths are sparse."""
    beat_times = np.array(tmap.get("beat_times", []))
    if len(beat_times) == 0:
        return None

    n_samples = int(window * 2 * hz)
    start = center_time - window
    end = center_time + window
    grid = np.linspace(start, end, n_samples, endpoint=False)
    dt = 1.0 / hz
    envelope = np.zeros(n_samples)

    for i, g in enumerate(grid):
        close = (beat_times >= g) & (beat_times < g + dt)
        envelope[i] = close.sum()

    if envelope.max() > 0:
        envelope = envelope / envelope.max()

    return envelope


def cross_correlate(a, b):
    """Normalized cross-correlation, returns (best_lag_samples, best_correlation, second_best)."""
    n = len(a)
    if n == 0 or len(b) != n:
        return 0, 0.0, 0.0

    a_norm = a - a.mean()
    b_norm = b - b.mean()
    a_std = a_norm.std()
    b_std = b_norm.std()

    if a_std < 1e-10 or b_std < 1e-10:
        return 0, 0.0, 0.0

    # Full cross-correlation via FFT
    corr = np.correlate(a_norm, b_norm, mode="full")
    corr = corr / (n * a_std * b_std)

    # The peak is at index n-1+lag
    center = n - 1
    # Find best and second-best peaks
    sorted_idx = np.argsort(corr)[::-1]
    best_idx = sorted_idx[0]
    best_corr = corr[best_idx]
    best_lag = best_idx - center

    # Second best (excluding neighbors of best)
    second_best = 0.0
    for idx in sorted_idx[1:]:
        if abs(idx - best_idx) > 3:  # Exclude ±3 samples around best
            second_best = corr[idx]
            break

    return best_lag, float(best_corr), float(second_best)


def coarse_align(tmap_a, tmap_b, start_a, start_b):
    """Stage 1: cross-correlate onset envelopes over ±5s."""
    env_a = extract_onset_envelope(tmap_a, start_a)
    if env_a is None or env_a.max() < 1e-6:
        env_a = extract_beat_density(tmap_a, start_a)

    env_b = extract_onset_envelope(tmap_b, start_b)
    if env_b is None or env_b.max() < 1e-6:
        env_b = extract_beat_density(tmap_b, start_b)

    if env_a is None or env_b is None:
        return 0.0, 0.0, 0.0

    lag_samples, corr, second = cross_correlate(env_a, env_b)
    lag_seconds = lag_samples / ONSET_HZ

    return lag_seconds, corr, second


def fine_align(tmap_a, tmap_b, start_a, start_b, coarse_lag):
    """Stage 2: fine alignment using beat timing around coarse peak."""
    # Use beat times directly — find beats near the boundary in each take
    # and compute best offset by matching beat patterns
    beats_a = np.array(tmap_a.get("beat_times", []))
    beats_b = np.array(tmap_b.get("beat_times", []))

    if len(beats_a) == 0 or len(beats_b) == 0:
        return coarse_lag, 0.0

    # Adjusted center for take B
    adjusted_b = start_b + coarse_lag

    # Extract beats in ±150ms window
    window = WINDOW_FINE
    a_near = beats_a[(beats_a >= start_a - window) & (beats_a <= start_a + window)]
    b_near = beats_b[(beats_b >= adjusted_b - window) & (beats_b <= adjusted_b + window)]

    if len(a_near) == 0 or len(b_near) == 0:
        return coarse_lag, 0.0

    # Build fine-grained onset signals at 1ms resolution
    n = int(window * 2 * SAMPLE_RATE_FINE)
    sig_a = np.zeros(n)
    sig_b = np.zeros(n)
    dt = 1.0 / SAMPLE_RATE_FINE
    grid_start_a = start_a - window
    grid_start_b = adjusted_b - window

    for beat in a_near:
        idx = int((beat - grid_start_a) / dt)
        if 0 <= idx < n:
            sig_a[idx] = 1.0

    for beat in b_near:
        idx = int((beat - grid_start_b) / dt)
        if 0 <= idx < n:
            sig_b[idx] = 1.0

    # Smooth with gaussian kernel
    sigma = 5  # 5ms smoothing
    kernel = np.exp(-np.arange(-3*sigma, 3*sigma+1)**2 / (2*sigma**2))
    kernel = kernel / kernel.sum()
    sig_a = np.convolve(sig_a, kernel, mode="same")
    sig_b = np.convolve(sig_b, kernel, mode="same")

    lag_samples, corr, second = cross_correlate(sig_a, sig_b)
    fine_lag = lag_samples / SAMPLE_RATE_FINE

    return fine_lag, corr


def main():
    if len(sys.argv) < 6:
        print(json.dumps({"error": "usage: align_transients.py <map_a> <map_b> <start_a> <start_b> <output>"}))
        sys.exit(1)

    map_a_path = sys.argv[1]
    map_b_path = sys.argv[2]
    start_a = float(sys.argv[3])
    start_b = float(sys.argv[4])
    output_path = sys.argv[5]

    tmap_a = load_transient_map(map_a_path)
    tmap_b = load_transient_map(map_b_path)

    # Stage 1: Coarse
    coarse_lag, coarse_corr, coarse_second = coarse_align(tmap_a, tmap_b, start_a, start_b)

    # Ambiguity check: peak must clear 1.4x second-best
    correlation = coarse_corr
    if coarse_second > 0 and coarse_corr < coarse_second * 1.4:
        correlation = None  # Ambiguous

    # Stage 2: Fine
    fine_lag, fine_corr = fine_align(tmap_a, tmap_b, start_a, start_b, coarse_lag)

    # Combined offset: coarse + fine correction
    total_lag = coarse_lag + fine_lag
    offset_ms = int(round(total_lag * 1000))

    # Use fine correlation if available, else coarse
    final_corr = fine_corr if fine_corr > 0 else coarse_corr

    # Re-check ambiguity with final correlation
    if correlation is None:
        final_corr = None

    result = {
        "offset_ms": offset_ms,
        "correlation": final_corr,
        "coarse_peak_lag": round(coarse_lag, 4),
        "fine_peak_lag": round(fine_lag, 4),
        "coarse_correlation": round(coarse_corr, 4) if coarse_corr else 0.0,
    }

    with open(output_path, "w") as f:
        json.dump(result, f, indent=2)

    print(json.dumps(result))


if __name__ == "__main__":
    main()

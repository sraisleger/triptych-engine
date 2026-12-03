# 2026-06-14  FastAPI entry point for the beat analysis sidecar.

import json
from pathlib import Path

from fastapi import FastAPI

from analyzer import analyze
from models import AnalyzeRequest, AnalysisResult

app = FastAPI(title="Beat Analyzer Sidecar")

# Simple file-based cache so repeated requests are cheap
CACHE_DIR = Path(__file__).parent / "cache"
CACHE_DIR.mkdir(exist_ok=True)


def _cache_key(file_path: str) -> Path:
    import hashlib
    digest = hashlib.sha1(file_path.encode()).hexdigest()
    return CACHE_DIR / f"{digest}.json"


@app.post("/analyze", response_model=AnalysisResult)
def analyze_audio(req: AnalyzeRequest):
    cache_path = _cache_key(req.file_path)
    if cache_path.exists():
        return json.loads(cache_path.read_text())

    result = analyze(req.file_path)
    cache_path.write_text(json.dumps(result))
    return result


@app.get("/health")
def health():
    return {"status": "ok"}

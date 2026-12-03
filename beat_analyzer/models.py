# 2026-06-14  Pydantic models for the beat analysis sidecar API.

from pydantic import BaseModel


class AnalyzeRequest(BaseModel):
    file_path: str


class Region(BaseModel):
    start: float
    end: float
    kind: str


class Segment(BaseModel):
    start: float
    end: float
    bpm: float
    confidence: float


class FillRegion(BaseModel):
    start: float
    end: float
    kind: str = "fill"


class AnalysisResult(BaseModel):
    duration: float
    regions: list[Region]
    segments: list[Segment]
    beats: list[float]
    fills: list[FillRegion]
    waveform: list[float]
    pattern_hash: str | None = None

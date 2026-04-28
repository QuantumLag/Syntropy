from pydantic import BaseModel, Field
from typing import Any, Dict, Optional


class PriorityBreakdown(BaseModel):
    severity: int = Field(..., ge=0, le=10)
    urgency: int = Field(..., ge=0, le=10)
    vulnerability: int = Field(..., ge=0, le=10)


class NGOResponse(BaseModel):
    location: str
    category: str
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    raw_transcription: str
    context: str = ""
    field_observations: Dict[str, Any] = Field(default_factory=dict)

    un_cluster: Optional[str] = None
    gap_analysis: Optional[str] = None
    certainty: Optional[int] = Field(default=None, ge=0, le=10)
    priority_breakdown: Optional[PriorityBreakdown] = None
    priority_score: float = Field(default=0.0)


class Volunteer(BaseModel):
    name: str
    specialty: str
    location: str
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    available_assets: list[str] = Field(default_factory=list)
    experience_level: Optional[str] = None


class Incident(BaseModel):
    id: str
    un_cluster: Optional[str] = None
    gap_analysis: Optional[str] = None
    location: str
    latitude: Optional[float] = None
    longitude: Optional[float] = None
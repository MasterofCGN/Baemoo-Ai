from __future__ import annotations

from datetime import datetime, timezone
from enum import Enum, IntEnum
from typing import Any
from pydantic import BaseModel, ConfigDict, Field, HttpUrl


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class RiskLevel(IntEnum):
    R0 = 0  # read-only, within granted scope
    R1 = 1  # reversible/idempotent or isolated
    R2 = 2  # external side effect or metered resource
    R3 = 3  # irreversible or high impact


class ExecutionStatus(str, Enum):
    COMPLETE = "complete"
    PARTIAL = "partial"
    BLOCKED = "blocked"
    FAILED = "failed"
    CANCELLED = "cancelled"


class FactoryJobType(str, Enum):
    RESEARCH = "research"
    DATA_INGESTION = "data_ingestion"
    DATA_QUALITY = "data_quality"
    MODEL_IMPORT = "model_import"
    MODEL_FINE_TUNE = "model_fine_tune"
    MODEL_EVALUATION = "model_evaluation"
    AGENT_BUILD = "agent_build"
    APPLICATION_BUILD = "application_build"
    DEPLOYMENT = "deployment"


class DispatchGoal(StrictModel):
    objective: str = Field(min_length=1, max_length=4000)
    definition_of_done: list[str] = Field(min_length=1, max_length=40)


class ExecutionWorld(StrictModel):
    references: list[str] = Field(default_factory=list, max_length=100)
    as_of: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    constraints: list[str] = Field(default_factory=list, max_length=100)
    data_classification: str = Field(default="internal", max_length=40)


class ExecutorSelection(StrictModel):
    provider: str = Field(min_length=1, max_length=100)
    model: str = Field(min_length=1, max_length=200)
    effort: str = Field(default="standard", max_length=40)
    max_cost_usd: float = Field(default=0, ge=0, le=100000)


class ToolGrant(StrictModel):
    tool_id: str = Field(min_length=1, max_length=160)
    operations: list[str] = Field(min_length=1, max_length=100)
    resources: list[str] = Field(default_factory=list, max_length=100)
    max_risk: RiskLevel = RiskLevel.R0
    max_calls: int = Field(default=1, ge=1, le=10000)
    tenant_id: str = Field(min_length=1, max_length=160)
    expires_at: datetime | None = None


class ReturnContract(StrictModel):
    status_enum: list[ExecutionStatus] = Field(
        default_factory=lambda: list(ExecutionStatus),
        min_length=1,
    )
    required_fields: list[str] = Field(
        default_factory=lambda: ["summary", "artifacts", "evidence", "checks", "limitations"],
        min_length=1,
    )


class ExecutionLifecycle(StrictModel):
    deadline: datetime | None = None
    idempotency_key: str = Field(min_length=8, max_length=200)
    owner: str = Field(min_length=1, max_length=160)
    on_cancel: str = Field(default="terminate_and_cleanup", max_length=80)


class DispatchEnvelope(StrictModel):
    schema_version: str = "1.0"
    dispatch_id: str = Field(min_length=8, max_length=160)
    parent_execution_id: str | None = None
    tenant_id: str = Field(min_length=1, max_length=160)
    project_id: str = Field(min_length=1, max_length=160)
    goal: DispatchGoal
    world: ExecutionWorld
    executor: ExecutorSelection
    grants: list[ToolGrant] = Field(default_factory=list, max_length=100)
    return_contract: ReturnContract = Field(default_factory=ReturnContract)
    lifecycle: ExecutionLifecycle


class ArtifactReference(StrictModel):
    uri: str = Field(min_length=1, max_length=2000)
    artifact_type: str = Field(min_length=1, max_length=100)
    version: str = Field(min_length=1, max_length=160)
    sha256: str | None = Field(default=None, pattern=r"^[a-fA-F0-9]{64}$")


class EvidenceReference(StrictModel):
    source: str = Field(min_length=1, max_length=2000)
    retrieved_at: datetime
    published_at: datetime | None = None
    claim: str = Field(min_length=1, max_length=4000)
    limitation: str | None = Field(default=None, max_length=2000)


class CheckResult(StrictModel):
    check_id: str = Field(min_length=1, max_length=160)
    method: str = Field(pattern=r"^(deterministic|model|panel|human)$")
    passed: bool
    evidence_ref: str | None = None
    details: str | None = Field(default=None, max_length=4000)


class AgentReturn(StrictModel):
    dispatch_id: str = Field(min_length=8, max_length=160)
    status: ExecutionStatus
    summary: str = Field(min_length=1, max_length=8000)
    artifacts: list[ArtifactReference] = Field(default_factory=list, max_length=500)
    evidence: list[EvidenceReference] = Field(default_factory=list, max_length=1000)
    checks: list[CheckResult] = Field(default_factory=list, max_length=1000)
    limitations: list[str] = Field(default_factory=list, max_length=200)
    usage: dict[str, Any] = Field(default_factory=dict)
    approval_requests: list[dict[str, Any]] = Field(default_factory=list, max_length=100)
    next_actions: list[str] = Field(default_factory=list, max_length=100)


class FactoryJobSpec(StrictModel):
    job_id: str = Field(min_length=8, max_length=160)
    tenant_id: str = Field(min_length=1, max_length=160)
    project_id: str = Field(min_length=1, max_length=160)
    job_type: FactoryJobType
    objective: str = Field(min_length=1, max_length=4000)
    input_artifact_refs: list[str] = Field(default_factory=list, max_length=500)
    output_schema_version: str = "1.0"
    max_cost_usd: float = Field(default=0, ge=0, le=100000)
    approved_cost_usd: float = Field(default=0, ge=0, le=100000)
    requires_human_promotion: bool = True

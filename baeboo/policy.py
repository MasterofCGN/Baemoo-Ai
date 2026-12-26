from __future__ import annotations

import hashlib
import json
from datetime import datetime, timezone
from pydantic import BaseModel, ConfigDict, Field

from .contracts import RiskLevel, ToolGrant


class ApprovalReceipt(BaseModel):
    model_config = ConfigDict(extra="forbid")
    approval_id: str = Field(min_length=1, max_length=160)
    tenant_id: str = Field(min_length=1, max_length=160)
    action_digest: str = Field(pattern=r"^[a-fA-F0-9]{64}$")
    approved: bool
    expires_at: datetime


class PolicyDecision(BaseModel):
    model_config = ConfigDict(extra="forbid")
    allowed: bool
    code: str
    reason: str
    action_digest: str


def action_digest(
    tenant_id: str,
    tool_id: str,
    operation: str,
    resource: str,
    risk: RiskLevel,
    estimated_cost_usd: float,
) -> str:
    canonical = {
        "tenant_id": tenant_id,
        "tool_id": tool_id,
        "operation": operation,
        "resource": resource,
        "risk": int(risk),
        "estimated_cost_usd": round(float(estimated_cost_usd), 8),
    }
    encoded = json.dumps(canonical, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(encoded).hexdigest()


def _resource_allowed(resource: str, scopes: list[str]) -> bool:
    if not scopes:
        return False
    for scope in scopes:
        if scope == resource:
            return True
        if scope.endswith("/**"):
            prefix = scope[:-2]
            if resource == prefix.rstrip("/") or resource.startswith(prefix):
                return True
    return False


def evaluate_tool_call(
    *,
    grant: ToolGrant,
    tenant_id: str,
    tool_id: str,
    operation: str,
    resource: str,
    risk: RiskLevel,
    estimated_cost_usd: float = 0.0,
    approved_budget_usd: float = 0.0,
    approval: ApprovalReceipt | None = None,
    calls_used: int = 0,
    now: datetime | None = None,
) -> PolicyDecision:
    """Evaluate one proposed tool action. Callers must load grants/approvals from trusted storage."""
    instant = now or datetime.now(timezone.utc)
    digest = action_digest(tenant_id, tool_id, operation, resource, risk, estimated_cost_usd)

    def deny(code: str, reason: str) -> PolicyDecision:
        return PolicyDecision(allowed=False, code=code, reason=reason, action_digest=digest)

    if grant.tenant_id != tenant_id:
        return deny("TENANT_MISMATCH", "Tool grant belongs to a different tenant.")
    if grant.tool_id != tool_id:
        return deny("TOOL_NOT_GRANTED", "Tool is not included in the capability grant.")
    if operation not in grant.operations and "*" not in grant.operations:
        return deny("OPERATION_NOT_GRANTED", "Operation is not included in the capability grant.")
    if not _resource_allowed(resource, grant.resources):
        return deny("RESOURCE_OUT_OF_SCOPE", "Resource is outside the capability grant.")
    if risk > grant.max_risk:
        return deny("RISK_TOO_HIGH", "Requested risk exceeds the grant's maximum risk.")
    if calls_used >= grant.max_calls:
        return deny("CALL_LIMIT_REACHED", "The capability grant call limit has been reached.")
    if grant.expires_at is not None:
        expiry = grant.expires_at
        if expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
        if instant >= expiry:
            return deny("GRANT_EXPIRED", "The capability grant has expired.")
    if estimated_cost_usd < 0 or approved_budget_usd < 0:
        return deny("INVALID_BUDGET", "Cost and approved budget must be non-negative.")
    if estimated_cost_usd > approved_budget_usd:
        return deny("BUDGET_EXCEEDED", "Estimated cost exceeds the approved budget.")
    if risk == RiskLevel.R3:
        if approval is None or not approval.approved:
            return deny("HUMAN_APPROVAL_REQUIRED", "R3 actions require a matching human approval before execution.")
        approval_expiry = approval.expires_at
        if approval_expiry.tzinfo is None:
            approval_expiry = approval_expiry.replace(tzinfo=timezone.utc)
        if approval.tenant_id != tenant_id or approval.action_digest != digest or instant >= approval_expiry:
            return deny("APPROVAL_MISMATCH", "Approval does not match this tenant/action or has expired.")

    return PolicyDecision(
        allowed=True,
        code="ALLOWED",
        reason="Action is within the granted scope and policy limits.",
        action_digest=digest,
    )

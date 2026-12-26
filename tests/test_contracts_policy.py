from __future__ import annotations

import unittest
from datetime import datetime, timedelta, timezone
from pydantic import ValidationError

from baeboo.contracts import (
    AgentReturn,
    DispatchEnvelope,
    DispatchGoal,
    ExecutionLifecycle,
    ExecutionStatus,
    ExecutionWorld,
    ExecutorSelection,
    RiskLevel,
    ToolGrant,
)
from baeboo.policy import ApprovalReceipt, action_digest, evaluate_tool_call


def sample_grant(**overrides):
    values = {
        "tool_id": "repo.read",
        "operations": ["read_file"],
        "resources": ["repo/docs/**"],
        "max_risk": RiskLevel.R1,
        "max_calls": 3,
        "tenant_id": "tenant-1",
    }
    values.update(overrides)
    return ToolGrant(**values)


class ContractTests(unittest.TestCase):
    def test_dispatch_envelope_requires_explicit_executor_and_lifecycle(self):
        envelope = DispatchEnvelope(
            dispatch_id="dispatch-0001",
            tenant_id="tenant-1",
            project_id="project-1",
            goal=DispatchGoal(objective="Review docs", definition_of_done=["Return cited findings"]),
            world=ExecutionWorld(references=["artifact://docs/v1"]),
            executor=ExecutorSelection(provider="self-hosted", model="small-reviewer", max_cost_usd=0),
            lifecycle=ExecutionLifecycle(idempotency_key="idem-00000001", owner="orchestrator"),
        )
        self.assertEqual(envelope.executor.model, "small-reviewer")
        self.assertEqual(envelope.return_contract.status_enum[0], ExecutionStatus.COMPLETE)

    def test_dispatch_rejects_untyped_extra_fields(self):
        with self.assertRaises(ValidationError):
            DispatchEnvelope(
                dispatch_id="dispatch-0002",
                tenant_id="tenant-1",
                project_id="project-1",
                goal={"objective": "x", "definition_of_done": ["y"]},
                world={},
                executor={"provider": "p", "model": "m"},
                lifecycle={"idempotency_key": "idem-00000002", "owner": "orchestrator"},
                ambient_secret="must-not-pass-through",
            )

    def test_agent_return_has_explicit_status(self):
        returned = AgentReturn(
            dispatch_id="dispatch-0003",
            status=ExecutionStatus.BLOCKED,
            summary="Blocked pending approval",
            approval_requests=[{"operation": "deploy"}],
        )
        self.assertEqual(returned.status, ExecutionStatus.BLOCKED)


class PolicyTests(unittest.TestCase):
    def test_granted_tool_operation_and_resource_are_allowed(self):
        result = evaluate_tool_call(
            grant=sample_grant(),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/architecture.md",
            risk=RiskLevel.R0,
        )
        self.assertTrue(result.allowed)

    def test_wrong_tenant_is_denied(self):
        result = evaluate_tool_call(
            grant=sample_grant(),
            tenant_id="tenant-2",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/architecture.md",
            risk=RiskLevel.R0,
        )
        self.assertEqual(result.code, "TENANT_MISMATCH")

    def test_resource_escape_is_denied(self):
        result = evaluate_tool_call(
            grant=sample_grant(),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/secrets/token.txt",
            risk=RiskLevel.R0,
        )
        self.assertEqual(result.code, "RESOURCE_OUT_OF_SCOPE")

    def test_operation_and_risk_must_be_granted(self):
        operation = evaluate_tool_call(
            grant=sample_grant(),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="delete_file",
            resource="repo/docs/architecture.md",
            risk=RiskLevel.R0,
        )
        risk = evaluate_tool_call(
            grant=sample_grant(max_risk=RiskLevel.R0),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/architecture.md",
            risk=RiskLevel.R1,
        )
        self.assertEqual(operation.code, "OPERATION_NOT_GRANTED")
        self.assertEqual(risk.code, "RISK_TOO_HIGH")

    def test_budget_is_enforced_before_execution(self):
        result = evaluate_tool_call(
            grant=sample_grant(max_risk=RiskLevel.R2),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/architecture.md",
            risk=RiskLevel.R2,
            estimated_cost_usd=1.25,
            approved_budget_usd=1.00,
        )
        self.assertEqual(result.code, "BUDGET_EXCEEDED")

    def test_r3_requires_action_bound_human_approval(self):
        args = dict(
            grant=sample_grant(max_risk=RiskLevel.R3),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/architecture.md",
            risk=RiskLevel.R3,
        )
        denied = evaluate_tool_call(**args)
        self.assertEqual(denied.code, "HUMAN_APPROVAL_REQUIRED")
        digest = action_digest(
            "tenant-1", "repo.read", "read_file", "repo/docs/architecture.md",
            RiskLevel.R3, 0,
        )
        approval = ApprovalReceipt(
            approval_id="approval-1",
            tenant_id="tenant-1",
            action_digest=digest,
            approved=True,
            expires_at=datetime.now(timezone.utc) + timedelta(minutes=5),
        )
        allowed = evaluate_tool_call(**args, approval=approval)
        self.assertTrue(allowed.allowed)

    def test_call_limit_and_expiration_are_enforced(self):
        exhausted = evaluate_tool_call(
            grant=sample_grant(max_calls=2),
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/a.md",
            risk=RiskLevel.R0,
            calls_used=2,
        )
        expired_grant = sample_grant(expires_at=datetime.now(timezone.utc) - timedelta(seconds=1))
        expired = evaluate_tool_call(
            grant=expired_grant,
            tenant_id="tenant-1",
            tool_id="repo.read",
            operation="read_file",
            resource="repo/docs/a.md",
            risk=RiskLevel.R0,
        )
        self.assertEqual(exhausted.code, "CALL_LIMIT_REACHED")
        self.assertEqual(expired.code, "GRANT_EXPIRED")


if __name__ == "__main__":
    unittest.main()

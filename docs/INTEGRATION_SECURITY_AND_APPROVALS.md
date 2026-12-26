# CGN AI System — Integration Approval Matrix

This policy converts the platform's autonomy goal into executable action boundaries.

| Action | Default class | Default policy |
|---|---|---|
| Read public documentation | R0 | Allowed with provenance and rate limits |
| Read connected private repo/workspace | R0/R1 | Only within granted account/project scope |
| Create staged file in task workspace | R1 | Allowed with sandbox and audit |
| Create feature branch/non-production PR | R1 | Allowed when repository and scope are clear |
| Modify default branch | R3 | Approval before merge |
| Save owner-supplied API key | R2 | Explicit connection flow; encrypt and redact |
| Call paid inference provider | R2 | Approved project/model budget required |
| Start cloud GPU training | R2 | Show estimated/maximum cost; ask approval |
| Enable public deployment/custom domain | R3 | Approval before public exposure |
| Send message or publish content | R2/R3 | Per-action confirmation unless a narrow policy allows it |
| Delete database/dataset/model/account | R3 | Preview, backup and confirm immediately before action |
| Rotate/revoke credentials or change IAM | R3 | Confirm before execution and provide recovery plan |
| Install third-party plugin/MCP server | R2 | Review manifest, permissions, origin, license and obtain approval |
| Promote model/agent to production | R3 | Independent evaluation, reviewer sign-off and human approval |

## Mandatory approval record
Actor and tenant; target system/resource; exact proposed operation and diff/preview; side-effect class; estimated and maximum spend; granted scopes and expiry; rollback/compensation plan; approver/timestamp/decision; result and evidence.

Approval is specific to the operation shown. Changing target, scope, amount, deployment environment or artifact invalidates the old approval.

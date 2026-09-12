# SageLMS - Agent Operational Guidelines & Rules

## 1. AWS Execution Workflow
All AWS-related design, configuration, and infrastructure tasks must strictly adhere to the 4-step pipeline:

```
[Antigravity / Planning] ──> [MCP AWS Doc] ──> [MCP AWS CLI] ──> [Implementation]
```

1. **Step 1 - Planning & Architectural Review (`Anti`):**
   - Understand requirements against existing architecture (`c:\sagelms\infra\aws\opentofu\`, microservices catalog).
   - Formulate clear, well-scoped Implementation Plans before taking modifying actions.

2. **Step 2 - Documentation Verification (`MCP AWS Doc`):**
   - Consult official AWS documentation via the `aws-documentation` MCP server (`search_documentation`, `read_documentation`, `read_sections`).
   - Validate API parameters, deprecation notices, limits, and AWS Well-Architected Framework best practices.

3. **Step 3 - Syntax & Resource Validation (`MCP AWS CLI`):**
   - Inspect command syntax and available options via `aws_cli_help`.
   - Verify existing cloud states and configurations via `aws_cli_pipeline` (or terminal) before writing changes.

4. **Step 4 - Implementation & Execution (`Làm`):**
   - Apply changes via OpenTofu IaC or application code according to the approved plan.

---

## 2. AWS Resource Creation & Safety Rules

> [!CAUTION]
> **Zero Unapproved Cloud Resources**: Creating arbitrary, stray, or unrelated resources on AWS is STRICTLY PROHIBITED.

- **Strict Plan-Only Provisioning:**
  - Cloud resources may **ONLY** be created if they are explicitly specified and approved in the Implementation Plan.
  - Never provision testing/scratch resources directly in the live AWS environment (`ap-southeast-1`, Account `900069968619`) unless explicitly requested and approved by the user.

- **Infrastructure as Code (IaC) Mandate:**
  - **Do NOT manually create AWS resources** via AWS CLI or Console that are managed by OpenTofu.
  - All infrastructure additions or modifications must be codified in `infra/aws/opentofu/` modules and environment configurations.

- **Cost & Security Guardrails:**
  - Default to minimal resource tiers (e.g., Fargate `0.25 vCPU / 0.5 GB RAM`, RDS `db.t4g.micro`).
  - Enforce encryption at rest (KMS) and transit (TLS 1.2+).
  - Respect existing cost optimization schedules (`scripts/aws/manage-cost.ps1`).

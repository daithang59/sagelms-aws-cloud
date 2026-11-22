// Diagram 05: Multi-Layer Troubleshooting Triage Map (8 Mock Cases)
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, frame, grid, icon, box, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("network");

const symptoms = frame("sym", "Incoming Incident Symptoms", { dir: "col", gap: 14, fill: "#FEF2F2", stroke: "#DC2626" }, [
  box("s_503", "M1: API 503 after green CD\nM6: 5xx live but 0 SNS email", { w: 195, h: 48, fill: "#FFFFFF", stroke: "#DC2626" }),
  box("s_boot", "M2: ECS task stopped\nbefore app logs appear", { w: 195, h: 48, fill: "#FFFFFF", stroke: "#D97706" }),
  box("s_auth", "M3: Login OK → /me 403\nM7: Redis PONG but API fails", { w: 195, h: 48, fill: "#FFFFFF", stroke: "#2563EB" }),
  box("s_data", "M4: Read PDF OK, Upload Denied\nM5: Course → RDS timeout", { w: 195, h: 48, fill: "#FFFFFF", stroke: "#16A34A" }),
  box("s_ai", "M8: Only AI Tutor 502\nOther LMS features OK", { w: 195, h: 48, fill: "#FFFFFF", stroke: "#7C3AED" }),
]);

const triageLayers = frame("layers", "Triage Layers — Isolate Exact Failure Boundary", { dir: "col", gap: 14, fill: "#F8FAFC", stroke: "#334155" }, [
  grid("l_edge", null, "Layer 1: Edge, ALB & Monitoring (M1 · M6)", { cols: 3, gap: 12, pad: 10 }, [
    icon("t_alb", "application_load_balancer", "ALB Target Health\n(port 8080 · /actuator/health)"),
    icon("t_cw", "cloudwatch_2", "CloudWatch Dimensions\n(ARN suffix vs full ARN bug!)"),
    icon("t_sns", "sns", "SNS Subscription\n(PendingConfirmation?)"),
  ]),
  grid("l_ctrl", null, "Layer 2: ECS Control Plane & Boot (M2)", { cols: 3, gap: 12, pad: 10 }, [
    icon("t_ecs", "ecs_task", "describe-tasks\nstoppedReason / Exit 137"),
    icon("t_sm", "secrets_manager", "Execution Role\nGetSecretValue + kms:Decrypt"),
    icon("t_ecr", "ecr", "VPC Endpoints\necr.api/dkr + S3 GW EP"),
  ]),
  grid("l_app", null, "Layer 3: Gateway, Auth & Redis (M3 · M7)", { cols: 3, gap: 12, pad: 10 }, [
    icon("t_gw", "ecs_service", "Gateway Filter Chain\nX-Gateway-Secret match?"),
    icon("t_sc", "ecs_service_connect", "Service Connect\nsagelms.local DNS"),
    icon("t_red", "elasticache_for_redis", "Redis Env & Fail-Closed\nREDIS_HOST / onErrorResume"),
  ]),
  grid("l_data", null, "Layer 4: Storage, DB & External Egress (M4 · M5 · M8)", { cols: 3, gap: 12, pad: 10 }, [
    icon("t_s3", "s3", "Content Task Role\nPutObject + kms:GenerateDataKey"),
    icon("t_rds", "rds_instance", "RDS SG :5432\nSG-to-SG + DB subnet RT"),
    icon("t_nat", "nat_gateway", "NAT GW (AZ-a) + Gemini Key\nEgress 443 + GOOGLE_API_KEY"),
  ]),
]);

const verifyCol = frame("ver", "Root-Cause Fix & Dual Verify", { dir: "col", gap: 16, fill: "#F0FDF4", stroke: "#16A34A" }, [
  box("v1", "1. Patch IaC / Code\n(OpenTofu / Gateway / IAM)\nNever hotfix console-only", { w: 180, h: 62, fill: "#FFFFFF", stroke: "#16A34A" }),
  box("v2", "2. Control-Plane Verify\nDigest match · Target Healthy\nAlarm OK · 0 Stopped tasks", { w: 180, h: 62, fill: "#FFFFFF", stroke: "#16A34A" }),
  box("v3", "3. Data-Plane Verify\ncurl /api/v1/... (200)\nCheck CloudWatch log + X-Correlation-Id", { w: 180, h: 62, fill: "#FFFFFF", stroke: "#16A34A" }),
]);

const tree = phantom("root", "", { dir: "row", gap: 76, align: "center", header: 0, pad: 10 }, [
  symptoms,
  triageLayers,
  verifyCol,
]);

renderTree(d, tree, [40, 80]);
d.title("SageLMS Multi-Layer Troubleshooting Triage Map (Mock 1 – Mock 8)");

d.link("s_503", "l_edge", "Check TG + Alarm");
d.link("s_boot", "l_ctrl", "Check stoppedReason");
d.link("s_auth", "l_app", "Check Headers + Redis");
d.link("s_data", "l_data", "Check IAM + SG");
d.link("s_ai", "l_data", "Check NAT + Secret", { dash: true });
d.link("layers", "ver", "Fix & Dual Verify", { step: 1 });

const res = d.validate();
console.log("VALIDATE 05:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../05-troubleshooting-triage-decision-map.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("05 Troubleshooting Triage Map"));

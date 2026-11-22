// Diagram 02: End-to-End Request Anatomy — POST /api/v1/content/files & Gateway Filter Chain
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, frame, grid, icon, box, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("sequence");

const clientCol = frame("entry", "Client & Edge", { dir: "col", gap: 36, fill: "#FFFFFF", stroke: "#6C8EBF" }, [
  icon("user", "users", "Instructor Browser\n(Bearer JWT + PDF)"),
  icon("alb", "application_load_balancer", "ALB Listener 443\nRule: /api/* → GW :8080"),
]);

const gwFrame = frame("gw_chain", "Spring Cloud Gateway (port 8080 · Reactive Filter Chain)", { dir: "col", gap: 28, fill: "#FFFFFF", stroke: "#2563EB" }, [
  grid("gw_filters", null, "Ordered GlobalFilters + Security", { cols: 3, gap: 12, pad: 10 }, [
    box("f1", "1. CorrelationIdFilter\n(order -2)\nX-Correlation-Id", { w: 145, h: 52, fill: "#FFFFFF", stroke: "#3B82F6" }),
    box("f2", "2. Spring Security\nHMAC-SHA256 JWT\nVerify Signature", { w: 145, h: 52, fill: "#FFFFFF", stroke: "#3B82F6" }),
    box("f3", "3. JwtBlacklistFilter\n(order -1)\nRedis blacklist:{jti}", { w: 145, h: 52, fill: "#FFFFFF", stroke: "#D97706" }),
    box("f4", "4. UserContextHeader\n(order -1)\nStrip+Set X-User-*\n+ X-Gateway-Secret", { w: 145, h: 60, fill: "#FFFFFF", stroke: "#3B82F6" }),
    box("f5", "5. RbacFilter\n(order 0)\nCheck roles claim", { w: 145, h: 60, fill: "#FFFFFF", stroke: "#3B82F6" }),
    box("f6", "6. RateLimitFilter\n(order 1)\nrate:{id}:{min} (30/m)", { w: 145, h: 60, fill: "#FFFFFF", stroke: "#D97706" }),
  ]),
  icon("redis", "elasticache_for_redis", "ElastiCache Redis :6379 (No onErrorResume → Fail-Closed 500 if down)"),
]);

const contentFrame = frame("content_svc", "content-service (ECS Fargate :8083 · ecs-content-task-role)", { dir: "col", gap: 34, fill: "#FFFFFF", stroke: "#16A34A" }, [
  icon("sc", "ecs_service_connect", "Service Connect Envoy\nhttp://content-service:8083"),
  box("gw_only", "GatewayOnlyFilter\nVerify X-Gateway-Secret\n(403 if mismatch)", { w: 175, h: 54, fill: "#FFFFFF", stroke: "#16A34A" }),
  box("ctrl", "ContentFileController\nCheck X-User-Roles\n→ S3FileStorageService", { w: 175, h: 54, fill: "#FFFFFF", stroke: "#16A34A" }),
]);

const storageCol = frame("aws_store", "AWS Storage, Crypto & Telemetry", { dir: "col", gap: 38, fill: "#FFFFFF", stroke: "#7AA116" }, [
  icon("s3", "s3", "S3 Materials Bucket\nkey: content/{uuid}.pdf"),
  icon("kms", "key_management_service", "KMS CMK (SSE-KMS)\nGenerateDataKey + Encrypt"),
  icon("cw", "cloudwatch_logs", "CloudWatch Logs\n/ecs/sagelms-dev/content-service"),
]);

const tree = phantom("root", "", { dir: "row", gap: 60, align: "center", header: 0, pad: 10 }, [
  clientCol,
  gwFrame,
  contentFrame,
  storageCol,
]);

renderTree(d, tree, [40, 80]);
d.title("End-to-End Request Anatomy — POST /api/v1/content/files (PDF Upload)");

d.link("user", "alb", "POST /api/v1/content/files", { step: 1 });
d.link("alb", "gw_chain", "Forward :8080", { step: 2 });
d.link("gw_filters", "redis", "hasKey + incr/expire", { step: 3 });
d.link("gw_chain", "content_svc", "Route + X-Gateway-Secret", { step: 4 });
d.link("sc", "gw_only", "localhost :8083", { step: 5 });
d.link("gw_only", "ctrl", "Authorized", { step: 6 });
d.link("content_svc", "s3", "PutObject (S3 GW EP)", { step: 7 });
d.link("s3", "kms", "SSE-KMS Encrypt", { step: 8 });
d.link("content_svc", "cw", "Structured logs", { dash: true });

const res = d.validate();
console.log("VALIDATE 02:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../02-e2e-content-upload-gateway-chain.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("02 E2E Content Upload & Gateway Chain"));

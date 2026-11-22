// Diagram 01: SageLMS AWS VPC 3-Tier & Hybrid Egress Topology (10.20.0.0/16, ap-southeast-1)
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, group, frame, grid, icon, box, band, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("network");

const edgeLeft = frame("edge", "External Entry & AI API", { dir: "col", gap: 18, fill: "#FFFFFF", stroke: "#6C8EBF" }, [
  icon("users", "users", "Students / Instructors"),
  icon("acm", "certificate_manager_3", "ACM TLS Cert (443)"),
  box("gemini", "Google Gemini API\n(HTTPS 443 via NAT)", { w: 150, h: 52, fill: "#FFF2CC", stroke: "#D6B656", bold: true }),
]);

const azA = group("az_a", "group_availability_zone", "AZ: ap-southeast-1a", { dir: "col", gap: 16 }, [
  group("pub_a", "group_subnet", "Public Subnet 10.20.1.0/24 (251 IPs)", { dir: "row", gap: 20 }, [
    icon("alb_a", "application_load_balancer", "ALB Node (80/443)"),
    icon("nat_a", "nat_gateway", "Single NAT GW (dev)"),
  ]),
  group("app_a", "group_subnet", "Private App Subnet 10.20.11.0/24", { dir: "col", gap: 12 }, [
    grid("ecs_a", null, "ECS Fargate Tasks (awsvpc)", { cols: 2, gap: 12, pad: 10 }, [
      icon("web_a", "fargate", "web (8080 · 0.25/0.5G)"),
      icon("gw_a", "fargate", "gateway (8080 · 0.5/1G)"),
      icon("auth_a", "ecs_service", "auth (8081) · course (8082)"),
      icon("ai_a", "ecs_service", "ai-tutor (8087 · FastAPI)"),
    ]),
  ]),
  group("data_a", "group_subnet", "Private Data Subnet 10.20.21.0/24", { dir: "row", gap: 20 }, [
    icon("rds_a", "rds_instance", "RDS PostgreSQL 16\ndb.t4g.micro (Single-AZ)"),
    icon("redis_a", "elasticache_for_redis", "ElastiCache Redis 7.1\ncache.t4g.micro (6379)"),
  ]),
]);

const azB = group("az_b", "group_availability_zone", "AZ: ap-southeast-1b", { dir: "col", gap: 16 }, [
  group("pub_b", "group_subnet", "Public Subnet 10.20.2.0/24 (251 IPs)", { dir: "row", gap: 20 }, [
    icon("alb_b", "application_load_balancer", "ALB Node (80/443)"),
    icon("nat_b", "nat_gateway", "NAT Slot AZ-b\n(Off: single_nat=true)"),
    icon("igw_b", "internet_gateway", "IGW (Public RT)"),
  ]),
  group("app_b", "group_subnet", "Private App Subnet 10.20.12.0/24", { dir: "col", gap: 12 }, [
    grid("ecs_b", null, "ECS Fargate & Service Connect", { cols: 2, gap: 12, pad: 10 }, [
      icon("content_b", "ecs_service", "content (8083 · S3/KMS)"),
      icon("assess_b", "ecs_service", "assessment (8085) · challenge (8086)"),
      icon("sc_b", "ecs_service_connect", "Service Connect (sagelms.local)"),
      icon("vpce_b", "endpoint", "4 Interface Endpoints\n(ecr.api/dkr · secrets · logs)"),
    ]),
  ]),
  group("data_b", "group_subnet", "Private Data Subnet 10.20.22.0/24", { dir: "row", gap: 20 }, [
    box("db_standby_note", "DB & Cache Subnet Group\nAZ-b standby slot ready\n(Multi-AZ = false in dev)", { w: 190, h: 64, fill: "#F5F5F5", stroke: "#999999" }),
  ]),
]);

const vpc = group("vpc", "group_vpc", "VPC: sagelms-dev-vpc (10.20.0.0/16 · Hybrid Egress)", { dir: "row", gap: 24 }, [
  azA,
  azB,
]);

const regionalServices = band("managed", "AWS Regional Managed Services (Outside VPC · via PrivateLink & S3 Gateway Endpoint)", [
  icon("ecr", "ecr", "ECR (9 Repos)"),
  icon("s3", "s3", "S3 Materials Bucket"),
  icon("kms", "key_management_service", "KMS CMK (SSE-KMS)"),
  icon("sm", "secrets_manager", "Secrets Manager (5)"),
  icon("cw", "cloudwatch_logs", "CloudWatch Logs & Alarms"),
  icon("sns", "sns", "SNS Alert Email"),
]);

const cloud = group("aws", "group_aws_cloud_alt", "AWS Cloud (Account 900069968619)", { dir: "col", gap: 22 }, [
  group("region", "group_region", "Region: ap-southeast-1 (Singapore)", { dir: "col", gap: 20 }, [
    vpc,
    regionalServices,
  ]),
]);

const tree = phantom("root", "", { dir: "row", gap: 38, align: "center", header: 0, pad: 10 }, [
  edgeLeft,
  cloud,
]);

renderTree(d, tree, [40, 80]);
d.title("SageLMS AWS VPC 3-Tier & Hybrid Egress Topology (10.20.0.0/16 · dev)");

d.link("users", "pub_a", "HTTPS 443 / HTTP 80", { step: 1 });
d.link("acm", "pub_a", "TLS cert", { dash: true });
d.link("pub_a", "ecs_a", "ALB → Web/GW :8080", { step: 2 });
d.link("ecs_a", "ecs_b", "Service Connect (HTTP)", { step: 3 });
d.link("ecs_a", "data_a", "PG :5432 · Redis :6379", { step: 4 });
d.link("ecs_b", "data_a", "SQL :5432", { dash: true });
d.link("app_b", "managed", "PrivateLink + S3 GW EP", { step: 5 });
d.link("app_a", "gemini", "NAT → Gemini (443)", { dash: true });
d.link("cw", "sns", "5xx/CPU/RDS alarm", { dash: true });

const res = d.validate();
console.log("VALIDATE 01:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../01-aws-vpc-3tier-hybrid-egress.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("01 AWS VPC 3-Tier Hybrid Egress"));

// Diagram 06: Production Readiness Blueprint (Upgrades Over Current Dev Baseline)
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, group, frame, grid, icon, box, band, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("network");

const edgeProd = frame("edge_prod", "Production Edge Defense", { dir: "col", gap: 34, fill: "#FFFFFF", stroke: "#DD344C" }, [
  icon("r53", "route_53", "Route 53 DNS"),
  icon("cf", "cloudfront", "CloudFront CDN"),
  icon("waf", "waf", "AWS WAF\n(Rate + Managed Rules)"),
  icon("acm_p", "certificate_manager_3", "ACM TLS 1.2+"),
]);

const az1 = group("p_az1", "group_availability_zone", "AZ: ap-southeast-1a", { dir: "col", gap: 14 }, [
  group("p_pub1", "group_subnet", "Public Subnet 10.20.1.0/24", { dir: "row", gap: 18 }, [
    icon("p_alb1", "application_load_balancer", "ALB (Deletion Prot.)"),
    icon("p_nat1", "nat_gateway", "NAT GW AZ-a (HA)"),
  ]),
  group("p_app1", "group_subnet", "Private App Subnet 10.20.11.0/24", { dir: "col", gap: 10 }, [
    grid("p_ecs1", null, "ECS Fargate (desired ≥ 2 · Circuit Breaker)", { cols: 2, gap: 12, pad: 10 }, [
      icon("p_gw1", "fargate", "Gateway (1 vCPU/2G)\n+ AutoScaling"),
      icon("p_svc1", "ecs_service", "Microservices (≥2)\nImmutable @sha256"),
    ]),
  ]),
  group("p_data1", "group_subnet", "Private Data Subnet 10.20.21.0/24", { dir: "row", gap: 18 }, [
    icon("p_rds1", "rds_multi_az", "RDS PG 16 Primary\nforce_ssl=1 · DelProt"),
    icon("p_red1", "elasticache_for_redis", "Redis Primary\nTLS + AUTH"),
  ]),
]);

const az2 = group("p_az2", "group_availability_zone", "AZ: ap-southeast-1b", { dir: "col", gap: 14 }, [
  group("p_pub2", "group_subnet", "Public Subnet 10.20.2.0/24", { dir: "row", gap: 18 }, [
    icon("p_alb2", "application_load_balancer", "ALB Node AZ-b"),
    icon("p_nat2", "nat_gateway", "NAT GW AZ-b (No SPOF)"),
  ]),
  group("p_app2", "group_subnet", "Private App Subnet 10.20.12.0/24", { dir: "col", gap: 10 }, [
    grid("p_ecs2", null, "ECS Fargate Replica (minHealthy 100%)", { cols: 2, gap: 12, pad: 10 }, [
      icon("p_gw2", "fargate", "Gateway Standby/Active\nGraceful Shutdown"),
      icon("p_svc2", "ecs_service", "Microservices Replica\n-XX:MaxRAMPercentage"),
    ]),
  ]),
  group("p_data2", "group_subnet", "Private Data Subnet 10.20.22.0/24", { dir: "row", gap: 18 }, [
    icon("p_rds2", "rds_multi_az", "RDS Multi-AZ Standby\nSync Replication"),
    icon("p_red2", "elasticache_for_redis", "Redis Replica\nAuto Failover"),
  ]),
]);

const prodVpc = group("p_vpc", "group_vpc", "Production VPC (Multi-AZ HA · Zero Single-AZ SPOF)", { dir: "row", gap: 22 }, [
  az1,
  az2,
]);

const prodOps = band("p_ops", "Production Observability, Security & FinOps Guardrails", [
  icon("p_cw", "cloudwatch_2", "CW Alarms (Fixed ARN Suffix)"),
  icon("p_xray", "xray", "OpenTelemetry / X-Ray"),
  icon("p_s3", "s3", "S3 Versioned + KMS"),
  icon("p_evb", "eventbridge_scheduler", "EventBridge FinOps\n(Non-Prod Scale-to-0)"),
  icon("p_asg", "application_auto_scaling", "Fargate + Spot Mix"),
]);

const prodCloud = group("p_cloud", "group_aws_cloud_alt", "AWS Production Target Blueprint (ap-southeast-1)", { dir: "col", gap: 20 }, [
  group("p_reg", "group_region", "Region: ap-southeast-1", { dir: "col", gap: 18 }, [
    prodVpc,
    prodOps,
  ]),
]);

const tree = phantom("root", "", { dir: "row", gap: 36, align: "center", header: 0, pad: 10 }, [
  edgeProd,
  prodCloud,
]);

renderTree(d, tree, [40, 80]);
d.title("SageLMS Production Readiness Blueprint — Multi-AZ HA, Zero-Downtime & Security");

d.link("r53", "cf", "DNS", { step: 1 });
d.link("cf", "waf", "Inspect", { step: 2 });
d.link("waf", "p_pub1", "HTTPS 443", { step: 3 });
d.link("p_pub1", "p_app1", "Route AZ-a", { step: 4 });
d.link("p_pub2", "p_app2", "Route AZ-b", { dash: true });
d.link("p_app1", "p_data1", "TLS SQL + Redis", { step: 5 });
d.link("p_rds1", "p_rds2", "Sync HA", { dash: true });
d.link("p_red1", "p_red2", "Async Repl.", { dash: true });
d.link("p_vpc", "p_ops", "Traces · Logs · Metrics", { dash: true });

const res = d.validate();
console.log("VALIDATE 06:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../06-production-target-blueprint.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("06 Production Target Blueprint"));

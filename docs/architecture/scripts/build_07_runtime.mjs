// Diagram 07: Fargate Task Internals — awsvpc ENI Capacity, 512Mi JVM + Envoy Sidecar & Exit 137/143
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, group, frame, grid, icon, box, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("network");

const ipMath = frame("subnet_math", "1. Subnet IP & ENI Capacity Math (/24 = 251 Usable IPs)", { dir: "col", gap: 14, fill: "#EFF6FF", stroke: "#2563EB" }, [
  box("aws_res", "AWS Reserved: 5 IPs / subnet\n(.0 net · .1 router · .2 DNS · .3 spare · .255 bcast)\n→ 256 - 5 = 251 usable IPs per /24", { w: 265, h: 64, fill: "#FFFFFF", stroke: "#2563EB" }),
  box("eni_roll", "Rolling Deploy Surge (max_percent = 200%):\n9 services × 2 tasks = 18 ENIs (app subnets)\n+ 8 ENIs (4 Interface VPC Endpoints × 2 AZ)\n+ ALB / NAT / RDS / Redis ENIs → Fits comfortably", { w: 265, h: 76, fill: "#FFFFFF", stroke: "#2563EB" }),
]);

const taskInternals = frame("fargate_task", "2. Inside One ECS Fargate Task (awsvpc · 0.25 vCPU / 512 MiB)", { dir: "col", gap: 14, fill: "#FFF7ED", stroke: "#EA580C" }, [
  icon("fg_icon", "fargate", "Shared Task ENI (1 Private IP) + Linux cgroups Limit (512 MiB)"),
  grid("containers", null, "Containers Sharing 512 MiB Memory Budget", { cols: 2, gap: 12, pad: 10 }, [
    box("app_jvm", "App Container (Spring Boot)\nJVM Heap + Metaspace + Threads\n+ Direct Buffers (~320-380 MiB)\nNeed: -XX:MaxRAMPercentage=65", { w: 205, h: 78, fill: "#FFFFFF", stroke: "#EA580C" }),
    box("envoy_sc", "ECS Service Connect Sidecar\n(Envoy Proxy · sagelms.local)\nIntercepts outbound DNS/HTTP\nUses ~50-90 MiB RAM overhead", { w: 205, h: 78, fill: "#FFFFFF", stroke: "#D97706" }),
  ]),
]);

const signals = frame("sig_box", "3. Linux Signals & Exit Codes on Fargate", { dir: "col", gap: 14, fill: "#FEF2F2", stroke: "#DC2626" }, [
  box("exit_137", "Exit Code 137 (128 + 9 SIGKILL)\n• Kernel OOMKiller (cgroup > 512 MiB)\n• Or stopTimeout expired after SIGTERM\nFix: Raise RAM / tune JVM heap", { w: 245, h: 74, fill: "#FFFFFF", stroke: "#DC2626" }),
  box("exit_143", "Exit Code 143 (128 + 15 SIGTERM)\n• Normal ECS rolling deploy / scale-in\n• ALB deregistration_delay drains inflight\nFix: server.shutdown=graceful in Spring", { w: 245, h: 74, fill: "#F0FDF4", stroke: "#16A34A" }),
]);

const tree = phantom("root", "", { dir: "row", gap: 70, align: "center", header: 0, pad: 10 }, [
  ipMath,
  taskInternals,
  signals,
]);

renderTree(d, tree, [40, 80]);
d.title("ECS Fargate Runtime Internals — ENI Capacity Math, 512 MiB Budget & Exit 137/143");

d.link("subnet_math", "fargate_task", "1 ENI / Task", { step: 1 });
d.link("fargate_task", "sig_box", "cgroup OOM / SIGTERM", { step: 2 });

const res = d.validate();
console.log("VALIDATE 07:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../07-fargate-capacity-jvm-internals.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("07 Fargate Runtime Internals"));

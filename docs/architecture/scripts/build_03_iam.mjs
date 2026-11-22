// Diagram 03: IAM, GitHub Actions OIDC & Least-Privilege Runtime Separation
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, group, frame, grid, icon, box, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("hierarchy");

const ciSide = frame("ci_oidc", "CI/CD Identity (Keyless OIDC · Zero Static Keys)", { dir: "col", gap: 40, fill: "#FFFFFF", stroke: "#181717" }, [
  icon("gh", "github", "GitHub Actions\ncd-aws.yml · infra-plan-aws.yml\n(id-token: write)"),
  icon("oidc", "identity_and_access_management", "IAM OIDC Provider\ntoken.actions.githubusercontent.com"),
  icon("sts", "sts", "AWS STS\nAssumeRoleWithWebIdentity\n(sub: repo:{owner}/{repo}:*)"),
]);

const rolesCol = group("iam_roles", "group_aws_cloud_alt", "AWS IAM Roles — Strict Boundary Separation", { dir: "col", gap: 18 }, [
  frame("r_deploy", "1. Deploy Role (sagelms-dev-github-deploy-role)", { dir: "row", gap: 18, fill: "#FEF2F2", stroke: "#DC2626" }, [
    icon("role_dep", "role", "github-deploy-role"),
    box("p_dep", "ECR Push/Pull (9 repos)\nECS UpdateService & Describe\niam:PassRole → 3 ECS roles only", { w: 230, h: 58, fill: "#FFFFFF", stroke: "#DC2626" }),
  ]),
  frame("r_exec", "2. Task Execution Role (Control Plane — Startup)", { dir: "row", gap: 18, fill: "#FFFBEB", stroke: "#D97706" }, [
    icon("role_exec", "role", "ecs-task-execution-role"),
    box("p_exec", "Pull ECR images via VPC EP\nsecretsmanager:GetSecretValue (5)\nkms:Decrypt + CloudWatch Logs", { w: 230, h: 58, fill: "#FFFFFF", stroke: "#D97706" }),
  ]),
  frame("r_content", "3. Content Task Role (Runtime — ONLY content-service)", { dir: "row", gap: 18, fill: "#F0FDF4", stroke: "#16A34A" }, [
    icon("role_cnt", "role", "ecs-content-task-role"),
    box("p_cnt", "S3 Get/Put/DeleteObject (bucket/*)\nS3 ListBucket (materials bucket)\nKMS Encrypt/Decrypt/GenerateDataKey", { w: 230, h: 58, fill: "#FFFFFF", stroke: "#16A34A" }),
  ]),
  frame("r_default", "4. Default Task Role (8 Services — Zero AWS API Perms)", { dir: "row", gap: 18, fill: "#F8FAFC", stroke: "#64748B" }, [
    icon("role_def", "role", "ecs-default-task-role"),
    box("p_def", "web, gateway, auth, course,\nprogress, assessment, challenge,\nai-tutor → NO S3 / NO KMS access", { w: 230, h: 58, fill: "#FFFFFF", stroke: "#64748B" }),
  ]),
]);

const targetsCol = grid("aws_targets", null, "Protected AWS Resources", { cols: 2, gap: 14, pad: 12 }, [
  icon("ecr", "ecr", "Amazon ECR\n(9 repos)"),
  icon("ecs", "ecs", "ECS Cluster\n(sagelms-dev-ecs)"),
  icon("sm", "secrets_manager", "Secrets Manager\n(db/jwt/gw/int/gemini)"),
  icon("cw", "cloudwatch_logs", "CloudWatch Logs\n(/ecs/sagelms-dev/*)"),
  icon("s3", "s3", "S3 Materials\n(content/*.pdf)"),
  icon("kms", "key_management_service", "KMS CMK\n(Envelope Crypto)"),
]);

const tree = phantom("root", "", { dir: "row", gap: 36, align: "center", header: 0, pad: 10 }, [
  ciSide,
  rolesCol,
  targetsCol,
]);

renderTree(d, tree, [40, 80]);
d.title("SageLMS IAM Architecture — GitHub OIDC vs Execution Role vs Task Role");

d.link("gh", "oidc", "Signed OIDC JWT", { step: 1 });
d.link("oidc", "sts", "Verify aud & sub", { step: 2 });
d.link("sts", "r_deploy", "Temp STS creds", { step: 3 });
d.link("r_deploy", "ecr", "Push image");
d.link("r_deploy", "ecs", "Update service");
d.link("r_exec", "sm", "Inject secrets at boot");
d.link("r_exec", "cw", "Ship container logs", { dash: true });
d.link("r_content", "s3", "Put/GetObject");
d.link("r_content", "kms", "SSE-KMS keys", { dash: true });

const res = d.validate();
console.log("VALIDATE 03:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../03-iam-oidc-secrets-boundary.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("03 IAM OIDC & Secrets Boundary"));

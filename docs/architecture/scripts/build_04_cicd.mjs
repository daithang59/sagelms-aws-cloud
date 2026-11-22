// Diagram 04: DevSecOps CI/CD & OpenTofu Lifecycle Pipeline
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { Diagram, group, stage, band, icon, box, endpoint, phantom, renderTree } from "drawio-ai-kit";

const d = new Diagram("pipeline");

const s1 = stage("st_pr", 0, "1. PR Gate (ci-pr.yml)", [
  icon("gh_pr", "github", "PR → main\n(paths-filter)"),
  box("gitleaks", "Gitleaks + Commitlint\n+ Branch Naming", { w: 150, h: 46, fill: "#FFFFFF", stroke: "#64748B" }),
  box("tests", "Maven (Java 17) · Vitest\nRuff + Pytest (Py 3.11)", { w: 150, h: 46, fill: "#FFFFFF", stroke: "#64748B" }),
  box("sec_pr", "Hadolint · Checkov IaC\nTrivy FS/Img · SonarCloud", { w: 150, h: 46, fill: "#FEF2F2", stroke: "#DC2626" }),
]);

const s2 = stage("st_iac", 1, "2. IaC (infra-plan-aws.yml)", [
  icon("tofu", "terraform", "OpenTofu 1.11.6\n(14 AWS Modules)"),
  icon("s3_state", "s3", "Bootstrap S3 State\n(Encrypted + Versioned)"),
  icon("ddb_lock", "dynamodb", "DynamoDB State Lock\n(Prevent Drift/Race)"),
  box("destroy_note", "Lifecycle: apply / destroy\nforce_delete (ECR) + force_destroy (S3)", { w: 165, h: 48, fill: "#FFFBEB", stroke: "#D97706" }),
]);

const s3 = stage("st_cd", 2, "3. Build & Push (cd-aws.yml)", [
  icon("oidc_cd", "identity_and_access_management", "GitHub OIDC\n(No AWS Keys)"),
  icon("docker_cd", "docker", "Docker Build Matrix\n(Changed Services Only)"),
  box("trivy_cd", "Trivy Image Scan\n(HIGH,CRITICAL · exit-code 0)", { w: 160, h: 46, fill: "#FEF3C7", stroke: "#D97706" }),
  icon("ecr_cd", "ecr", "Amazon ECR\nPush {sha} + :latest"),
]);

const s4 = stage("st_deploy", 3, "4. Rollout & Verify", [
  icon("ecs_cd", "ecs", "ECS Update Service\n(--force-new-deployment)"),
  icon("alb_cd", "application_load_balancer", "ALB Target Health\n+ wait services-stable"),
  box("smoke", "post-deploy-aws.yml\n/healthz & /actuator/health\n(GAP: || echo non-failing)", { w: 165, h: 52, fill: "#FEE2E2", stroke: "#DC2626" }),
  icon("cw_cd", "cloudwatch_2", "CloudWatch Alarms\n+ SNS Email Alerts"),
]);

const xcut = band("band_sec", "Observability · Secrets · Rollback Reality (Current Dev State: 0 Active AWS Resources via tofu destroy)", [
  icon("sm_b", "secrets_manager", "Secrets Manager (5)"),
  icon("kms_b", "key_management_service", "KMS CMK"),
  icon("sns_b", "sns", "SNS Topic"),
  box("tag_gap", "Rollback Trap: TaskDef uses :latest\n→ Upgrade to immutable @sha256 digest in Prod", { w: 260, h: 44, fill: "#FEE2E2", stroke: "#DC2626" }),
]);

const pipeGroup = group("pipe_wrap", "group_aws_cloud_alt", "SageLMS DevSecOps Delivery Pipeline", { dir: "col", gap: 26 }, [
  phantom("stages", "", { dir: "row", gap: 34, align: "top", header: 0 }, [s1, s2, s3, s4]),
  xcut,
]);

const tree = phantom("root", "", { dir: "row", gap: 32, align: "center", header: 0, pad: 10 }, [
  endpoint("dev", "DEVELOPER\n\nGit Push / PR\nConventional Commits"),
  pipeGroup,
]);

renderTree(d, tree, [40, 80]);
d.title("SageLMS DevSecOps CI/CD & OpenTofu Lifecycle Pipeline");

d.link("dev", "st_pr", "Open PR", { step: 1 });
d.link("st_pr", "st_iac", "IaC changes", { step: 2 });
d.link("st_pr", "st_cd", "Merge main", { step: 3 });
d.link("st_cd", "st_deploy", "ECR → ECS rollout", { step: 4 });
d.link("st_iac", "st_deploy", "Provision ECS/ALB", { dash: true, rail: "bottom" });

const res = d.validate();
console.log("VALIDATE 04:", JSON.stringify({ ok: res.ok, errors: res.errors, warnings: res.warnings, advice: res.audit.advice }));
const outPath = fileURLToPath(new URL("../04-devsecops-cicd-opentofu-pipeline.drawio", import.meta.url));
writeFileSync(outPath, d.mxfile("04 DevSecOps CI-CD & OpenTofu Pipeline"));

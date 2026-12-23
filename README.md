<!-- # Orders Service

A small Flask service with `GET /health` and `GET /orders`. See the assessment brief for your tasks.

## Quick start

Run the tests:

```bash
cd app
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
pytest
```

Start the local Jenkins (first build takes a few minutes):

```bash
docker compose -f jenkins/docker-compose.yml up -d --build
```

Then open http://localhost:8080. This Jenkins is for local use only.

---

Replace everything below with your write-up.

## How to run and deploy

## Decisions and trade-offs

## Issues found in the starter code

| Issue | Where | Why it matters | Fix |
| --- | --- | --- | --- |

## SLI and SLO

## Estimated monthly cost if left running

## What I would improve with more time

## AI prompts used -->


# DevOps Engineer - Hands-on Assignment

Containerized Python (Flask) service built, linted, tested, pushed to Amazon ECR via Jenkins, deployed to AWS EC2 via Terraform, and monitored with CloudWatch Logs and SNS alerting.

## 1. How to Run Locally and Deploy

### Local Docker Run

```powershell
docker build -t devops-test-app:local .
docker run -d --name devops-test-local -p 5000:5000 devops-test-app:local
curl.exe -i http://localhost:5000/health
curl.exe -i http://localhost:5000/orders
docker inspect --format='{{.State.Health.Status}}' devops-test-local
docker rm -f devops-test-local
```

*Note: On Windows PowerShell, `curl.exe` is used explicitly because `curl` is aliased to `Invoke-WebRequest`.*

### Local Jenkins CI Pipeline

```powershell
docker compose -f jenkins/docker-compose.yml up -d --build
```

1. Open `http://localhost:8080/manage/credentials/` and add a **Global** credential of kind **AWS Credentials** with ID `aws-ecr-creds`, using access keys for the dedicated `jenkins-ecr-pusher` IAM user (scoped to `devops-test-app` push actions only).
2. Create a Pipeline job (`devops-test-pipeline`) configured as **Pipeline script from SCM -> Git**, pointing to `https://github.com/ashjd1/Devops_test.git` on branch `*/main`.
3. Click **Build Now** to run `Checkout -> Lint & Unit Tests -> Build Image -> Push to ECR`.

### Deploy and Destroy on AWS (Terraform)

Run Terraform locally with an IAM identity that has EC2, IAM, CloudWatch, and SNS permissions (separate from the push-only Jenkins IAM user). Make sure the commit SHA passed to `image_tag` has already been pushed to ECR by Jenkins:

```powershell
$TAG = aws ecr describe-images --region ap-south-1 --repository-name devops-test-app --query 'sort_by(imageDetails,& imagePushedAt)[-1].imageTags[0]' --output text
aws ecr describe-images --region ap-south-1 --repository-name devops-test-app --image-ids imageTag=$TAG

cd terraform
terraform init
terraform apply -auto-approve -var="image_tag=$TAG" -var="alert_email=you@example.com" | Tee-Object -FilePath ../terraform-apply-output.txt

# Wait ~2 minutes for EC2 user_data, then verify live endpoints
curl.exe -i $(terraform output -raw app_url)
curl.exe -i $(terraform output -raw orders_url)

# Tear down after verification and recording
terraform destroy -auto-approve -var="image_tag=$TAG" -var="alert_email=you@example.com" | Tee-Object -FilePath ../terraform-destroy-output.txt
```

## 2. Key Decisions and Trade-offs

* **AWS SSM Session Manager instead of SSH:** Avoids exposing inbound port `22` publicly while keeping audited interactive access via IAM (`AmazonSSMManagedInstanceCore`).
* **IMDSv2 enforced (`http_tokens = "required"`, `http_put_response_hop_limit = 1`):** Host Docker authenticates with ECR via the instance profile, while containers cannot access instance metadata credentials through the default hop limit.
* **Separate IAM identities:** Jenkins uses `jenkins-ecr-pusher` scoped strictly to ECR push actions on `devops-test-app`; Terraform runs locally under a separate IAM user so CI cannot alter infrastructure.
* **`ecr:BatchGetImage` on the push policy:** Docker BuildKit checks existing manifests/layers before uploading, so `ecr:BatchGetImage` is granted alongside `ecr:BatchCheckLayerAvailability`, `ecr:InitiateLayerUpload`, `ecr:UploadLayerPart`, `ecr:CompleteLayerUpload`, and `ecr:PutImage` on the single repository ARN.
* **Docker `awslogs` driver instead of CloudWatch Agent:** Streams container logs directly to `/ec2/devops-test-app` with low memory overhead on `t3.micro`, paired with 7-day retention to limit storage costs.
* **Multi-stage `python:3.11.9-slim` + non-root user:** Pins the base image version for reproducible builds, excludes build/test artifacts from the runtime layer, and runs the app as `appuser`.
* **Pipeline hardening:** Uses an isolated `.venv` (avoiding PEP 668 system-pip errors), immutable `${GIT_COMMIT}` image tags, `timeout(15)`, `buildDiscarder(10)`, local `docker rmi`, and `deleteDir()` cleanup.

## 3. Assumptions

* AWS region `ap-south-1`, default VPC, and an existing private ECR repository named `devops-test-app` are used.
* An AWS Budget alert at `$5.00/month` is configured before provisioning.
* The Flask development server runs on HTTP port `5000` to match the starter repository; Gunicorn behind TLS would be used for production traffic.
* Jenkins runs locally in Docker, so builds are triggered manually rather than via GitHub webhooks. Automated EC2 redeployment from Jenkins is outside this core scope; Terraform deploys the exact SHA passed via `image_tag`.

## 4. Issues Found and Hardening Applied (Task 5)

| Area / File | Issue Identified | Why It Matters | Resolution Applied |
| :--- | :--- | :--- | :--- |
| `app/main.py` | Bound Flask to loopback (`127.0.0.1`) rather than all interfaces (observed live: internal `HEALTHCHECK` reported `healthy` while host port-forwarded `curl.exe` returned `Empty reply from server`) | Docker port forwarding and external EC2 traffic reach the container interface, not loopback, making the service unreachable despite passing container health checks | Bound Flask to `host="0.0.0.0"`, `port=5000`, and enforced `debug=False` |
| `Dockerfile` | Minimal starter file (139 bytes) lacked multi-stage separation, non-root execution, `.dockerignore`, and container `HEALTHCHECK` | Increases image size, runs processes as `root`, pulls dev/Git/Terraform files into the build context, and hides hung processes from container runtimes | Two-stage `python:3.11.9-slim` build, dedicated `appuser`, `.dockerignore`, and stdlib `HEALTHCHECK` against `/health` |
| `Jenkinsfile` | Partial declarative stub lacked isolated test execution, credential binding, immutable SHA tagging, timeout/retention limits, and post-build cleanup | Risks credential exposure in source control, mutable tags, stale workspace/image buildup, and hung builds | Added `.venv` + `flake8` + `pytest`, `${GIT_COMMIT}` tags, `withCredentials` (`aws-ecr-creds`), `timeout`/`buildDiscarder`, and `post` cleanup |
| `terraform/main.tf` and `terraform/iam.tf` | Partial Terraform stubs lacked parameterized variables/outputs, hardened networking/IMDSv2, least-privilege IAM, SSM access, and CloudWatch/SNS observability | Hardcoded values limit reuse, open SSH increases attack surface, IMDSv1 exposes host credentials to containers, and missing logs/alarms leave failures invisible | Added `variables.tf` and `outputs.tf`, app-port-only SG, SSM, IMDSv2 (`hop_limit = 1`), scoped ECR/Logs IAM policy, `awslogs`, `StatusCheckFailed` alarm, and SNS topic |
| IAM `jenkins-ecr-push-only` | Initial push-only policy omitted `ecr:BatchGetImage` | Docker BuildKit failed during `Push to ECR` when checking whether image manifests already existed | Added `ecr:BatchGetImage` scoped strictly to `devops-test-app` |

## 5. Observability - SLI and SLO

* **SLI:** Percentage of HTTP requests to `GET /health` and `GET /orders` returning a non-5xx status code over a rolling 5-minute window.
* **SLO:** `99.5%` availability over a 30-day rolling window (~3.6 hours/month error budget).
* **Alerting:** `StatusCheckFailed > 0` across 2 consecutive 60-second evaluation periods notifies the `devops-test-app-alerts` SNS email topic.

## 6. Estimated Monthly Cost (if Left Running)

* **EC2 `t3.micro`:** typically `$0/mo` within AWS Free Tier (~`$7.50-$8.50/mo` on-demand afterward, depending on region).
* **EBS `gp3` (8 GB):** ~`$0.64-$0.75/mo`.
* **ECR (single image), CloudWatch Logs (7-day retention, low traffic), and SNS email:** typically `$0-$1/mo`.
* **Estimated total:** ~`$0/mo` under Free Tier, or ~`$8-$10/mo` post-Free Tier.

## 7. What I Would Improve with More Time

* Store Terraform state remotely in Amazon S3 with state locking.
* Add a **Trivy** image scan stage in Jenkins failing on `CRITICAL` CVEs before pushing to ECR.
* Automate deployment on every green build via AWS SSM Run Command or Amazon ECS (EC2 launch type).
* Serve the app with **Gunicorn** behind an Application Load Balancer with ACM TLS (HTTPS) and place compute in private subnets.
* Export structured JSON logs and HTTP latency/error metrics to measure the SLI/SLO directly rather than relying only on EC2 status checks.

## 8. AI Assistance and Prompts Used

Used Gemini as a pairing assistant for scaffolding, IAM/security hardening, root-cause debugging, and documentation review (grouped by engineering task; credentials and minor CLI/syntax lookups omitted):

* **Container hardening & runtime debugging:** Draft a multi-stage `python:3.11.9-slim` `Dockerfile` with a non-root user, `.dockerignore`, and stdlib `HEALTHCHECK`; diagnose why host port-forwarded requests returned `Empty reply from server` while the internal health check reported `healthy` (root cause: Flask bound to `127.0.0.1` instead of `0.0.0.0`).
* **CI pipeline design (`Jenkinsfile`):** Structure a declarative pipeline with an isolated Python `.venv`, `flake8`, `pytest`, immutable `${GIT_COMMIT}` image tags, `withCredentials` (`aws-ecr-creds`), `timeout`/`buildDiscarder`, and `post` workspace and image cleanup.
* **Least-privilege IAM scoping:** Define a repository-scoped ECR push policy for a dedicated `jenkins-ecr-pusher` user (isolated from Terraform deployment credentials) and diagnose the `ecr:BatchGetImage` authorization failure triggered by Docker BuildKit manifest pre-checks.
* **Terraform IaC & EC2 security baseline:** Split Terraform into `variables.tf`, `iam.tf`, `main.tf`, and `outputs.tf` using an Amazon Linux 2023 `t3.micro` in the default VPC, app-port-only ingress, SSM Session Manager replacing SSH, IMDSv2 (`http_put_response_hop_limit = 1`), and scoped instance-role access for ECR pull and CloudWatch Logs.
* **Observability & SLO design:** Configure the Docker `awslogs` driver with 7-day retention, a `StatusCheckFailed` CloudWatch alarm notifying an SNS email topic, and a `99.5%` 30-day availability SLO.
* **Deployment & state troubleshooting:** Clean up orphaned AWS resources causing `EntityAlreadyExists` conflicts against a fresh Terraform state, and resolve an `ImageNotFoundException` where `user_data` referenced an unpushed commit SHA rather than the latest tag in ECR.
* **Documentation & walkthrough:** Structure the `README.md` (trade-offs, starter code findings, cost estimate, and production improvements) and outline a ≤5-minute demo script.

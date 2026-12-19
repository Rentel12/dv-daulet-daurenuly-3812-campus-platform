# Dorm repairs

A shared maintenance queue for residence halls. A student reports a fault with a location and description. The API stores requests in PostgreSQL and puts attachments in S3. Use synthetic examples only. This classroom service has public write access and no authentication. Keep it offline outside the demo.

[Course template](https://github.com/weeebdev-edu/css4003-final-project) · [Grafana panels](monitoring/dorm.json) · [Docker and AWS demo • 04m00s](docs/demo.mp4) · [Cloud demo plan](docs/demo.md) · [Actions](../../actions)

~~~mermaid
flowchart LR
  A[Browser] -->|HTTP 80| T[Traefik]
  subgraph VPC 10.130.0.0/16
    subgraph Public subnet 10.130.1.0/24 • one k3s node
      T --> S[Service] --> W[FastAPI × 2–5]
      W -->|app_rw| P[(PostgreSQL + PVC)]
      G[Grafana] -->|app_ro| P
      G --> M[Prometheus] --> W
      G --> L[Loki]
      X[Alloy] --> L
    end
    B[Private subnet 10.130.2.0/24 • reserved]
  end
  W --> U[S3 attachments]
  P -->|pg_dump via host cron| D[S3 backups]
  C[GitHub Actions] --> E[ECR]
  C --> R[SSM Run Command]
  R --> T
~~~

## Local development

Use Python 3.12 and Docker Compose v2. From a clean checkout run

~~~sh
python ops/local.py
docker compose config -q
docker compose up -d --build
bash ops/healthcheck.sh http://localhost:8000
docker compose --profile monitoring up -d
docker compose images
~~~

Open [the queue](http://localhost:8000), [OpenAPI](http://localhost:8000/docs) and [local Grafana](http://localhost:3000). The generator refuses to replace .env. Use the generated Grafana password locally. Stop with `docker compose --profile monitoring down`. Compose uses a development database owner. The restricted SQL roles are installed on k3s. To run tests in a virtual environment install requirements-dev.txt and run `python -m pytest -q`.

## Learner Lab deployment

1. Start the AWS Academy session. Verify the remaining credits, the account with `aws sts get-caller-identity` and region us-east-1. Use only the temporary lab profile. Set a budget notification if permitted. The lab account must allow LabInstanceProfile, t3.large, S3, ECR, Secrets Manager and SSM. Stop on any denied permission.
2. Use Terraform 1.12.x. Run `terraform -chdir=infra init`, `terraform -chdir=infra plan`, inspect the plan, then `terraform -chdir=infra apply`. No mandatory variables. The region, CIDR and resource prefix are fixed in main.tf. Keep state private. The public subnet has the internet route. The private subnet has only the VPC route. PostgreSQL is inside the cluster network on the single public-subnet node. No public DB port, SSH, NAT gateway or paid load balancer.
3. Map outputs node, bucket, registry and secret to Actions variables NODE, BUCKET, REGISTRY and SECRET_NAME. The url output is the demo URL. Wait for SSM Online and `cloud-init status --wait`. Keep the three short-lived AWS session values in protected GitHub environments lab and prod only. Refresh them after a lab restart. The lab cannot create an OIDC role. Require a reviewer for prod, restrict lab to main and prod to protected release tags.
4. Require PRs and the verify check on main, forbid force pushes. Merge only after checks pass. Main publishes the SHA. A vX.Y.Z tag on the reviewed commit adds an immutable release tag after approval. The job uses SSM to execute the checked-in scripts and imports the ECR image into containerd. The kubelet uses that local image. Re-run the deployment after replacing the node. Never run untrusted PR code with lab credentials.
5. Verify the URL, run the [exercises](docs/demo.md), save evidence, then repeat plan with -detailed-exitcode (expect 0). A new AMI can cause a diff. Preserve a dump outside the lab before cleanup. After confirming the precise account and identifiers, empty only this project’s bucket and ECR repository, review `terraform -chdir=infra plan -destroy` and run `terraform -chdir=infra destroy`. Reapply, update outputs, deploy and verify again. The local-path PVC is lost when replacing the VM. A fresh apply creates an empty database. Restore archived data separately.

## Verified release on a temporary node

Set repository variable LAB_RUN to enabled and provide LAB_PROFILE as a temporary Actions secret only during a supervised Academy session. This mode takes precedence over a persistent NODE. Merging to main deploys the scanned SHA image to lab. Pushing a vX.Y.Z tag requires approval in prod before creating an isolated stack. Both paths verify the ECR digest and the running SHA. The deployment job destroys its own resources even when a test fails. Check the cleanup log before deleting LAB_PROFILE and LAB_RUN. Never use long-lived access keys.

## Incident response

On the VM use sudo and set `export N=dv-daulet-daurenuly-3812-repairs`. Check `ss -lnt`, `journalctl -u k3s -n 60`, `kubectl -n "$N" get pods,events`, `kubectl -n "$N" logs deploy/"$N" --tail=60` and `curl -i http://localhost/readyz`. A live process with failing readiness suggests SQL or S3. Check PVC binding, the SQL role, IMDSv2 and bucket access before restarting.

Rollback with `kubectl -n "$N" rollout undo deployment/"$N"`. Check rollout status and /info. This reverts the pod template only. Redeploy the previous commit for matching configuration. Rotate only rw by editing the existing JSON in Secrets Manager, retaining the other fields, then rerun the deploy job. Use at least 15 characters, upper and lower case, a digit and one of ! _ @ . - . Use generated secrets. Rotation may interrupt new database connections until the restart.

The service is a single-node teaching deployment. The node role is shared by workloads with IMDS access. Do not run untrusted workloads. A short lab session can miss the UTC cron window. Run the backup manually before shutdown. The captioned demo shows actual response data, including request dorm-demo-3812, captured on 16 December 2026. Both Compose services reported healthy. The Alpine image measured 249,026,861 bytes on Docker Desktop and runs as UID/GID 10001. See [passing CI](../../actions/runs/49721102386), [first AWS run](../../actions/runs/49721845678), [cleanup](../../actions/runs/49722221662) and [second AWS run](../../actions/runs/49722720949).

## Scoped lab exceptions and disposable runs

Trivy AWS-0104 is scoped to one outbound rule. Only HTTPS to public destinations is allowed for rotating registry, package mirror and AWS API addresses. A managed egress proxy would add another paid dependency. The private data bucket uses terraform_data and the AWS CLI because the AWS Academy organization denies the object lock read during provider refresh. Use an authenticated AWS CLI v2 with the same profile as Terraform. Lifecycle and public access settings remain native Terraform resources. Use S3-managed encryption (explicit AES256 on dumps) because the classroom role does not establish a customer-managed key lifecycle. For sensitive records require a dedicated KMS key and private egress. All other HIGH and CRITICAL findings block verify.

The optional Learner Lab verification workflow requires an owner dispatch on main and a temporary LAB_PROFILE secret in the AWS CLI default-profile format. It checks the assumed role, uses a unique drill_id suffix and allows removal of nonempty buckets and repositories only for that disposable stack. Never supply drill_id to persistent deployments. Check the destroy step and the lab console after any interruption. Remove LAB_PROFILE afterwards.

## Playback guide and budget

Download [the MP4](docs/demo.mp4) if the GitHub preview is unavailable. At 00:00 check the container identity and health. At 02:48 the replay switches to [AWS run 49724260281](../../actions/runs/49724260281). At 03:12 compare requested CPU with the HPA samples. The controller moves from two to four replicas. At 03:24 the exporter outage moves from pending to firing. At 03:36 inspect the Loki event. At 03:48 verify teardown. These are selected outputs from the run at cb8f1a2.

For [AWS Pricing Calculator](https://calculator.aws/#/createCalculator/ec2-enhancement), choose US East (N. Virginia), Linux, shared tenancy, one on-demand t3.large, 35 GB gp3, baseline IOPS and throughput. Allow one public IPv4 and a single Secrets Manager secret. This worksheet assumes 720 hours for monthly prorating.

| Component | USD per month | Four hours in USD |
| --- | ---: | ---: |
| EC2 at 0.0832 per hour | 59.904 | 0.3328 |
| IPv4 at 0.005 per hour | 3.60 | 0.0200 |
| gp3 at 0.08 per GB-month | 2.80 | 0.0156 |
| Secret | 0.40 | 0.0022 |
| Subtotal | 66.704 | 0.3706 |

The subtotal excludes requests, transfer, S3, ECR, excess CPU credits and taxes. Check the lab meter after billing catches up. The rebuild removed 13 Terraform resources, including the VM, network, project bucket, registry and secret. Secrets may remain scheduled for deletion.

# Changelog

The first three milestones were tagged on 16 December 2026 using the original merge commits. They describe the development sequence, not three production deployments.

## 0.4.0

- Verify ECR digests and the running commit during supervised deployments from main and production tags.
- Compare all item rows after deliberate loss in an isolated recovery database.
- Add AWS workflow playback and an itemized budget to the demo guide.

## [0.3.0](../../releases/tag/v0.3.0) · cb8f1a2

- [PR 6](../../pull/6) added a [local video](docs/demo.mp4) based on a Docker Compose session.
- [PR 8](../../pull/8) extended the disposable AWS exercise with a deployment change, undo, HTTP probes, credential rotation, controlled CPU load and queries to Prometheus and Loki.
- Live results must be read from Actions. A missing monitoring result is not proof of a healthy service.

## [0.2.0](../../releases/tag/v0.2.0) · 2fea167

- [PR 4](../../pull/4) replaced the unsupported bucket refresh operation with a Terraform-managed CLI create step.
- [AWS verification](../../actions/runs/49722720949) created 13 resources, obtained a clean plan, published the SHA image, verified readiness, tested SQL permissions, restored one row from S3 and destroyed 13 resources.

## [0.1.0](../../releases/tag/v0.1.0) · 25f99ba

- [PR 2](../../pull/2) adapted the [course template](https://github.com/weeebdev-edu/css4003-final-project) for residence maintenance.
- Added container hardening, Terraform, k3s, monitoring, CI gates and role-specific PostgreSQL access.
- The initial AWS provider read failed on the lab’s S3 organization policy. The [cleanup job](../../actions/runs/49722221662) verified removal. Use a newer version in Learner Lab.

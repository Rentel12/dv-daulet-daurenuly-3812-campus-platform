# Sync from Secrets Manager

Accepted for the lab implementation.

Terraform creates only a container for the secret. A root SSM deployment generates the first version and uses temporary files in /run. Each workload gets its own subset. The app mounts files and reloads on rollout. This avoids operating an additional controller but requires explicit rotation.

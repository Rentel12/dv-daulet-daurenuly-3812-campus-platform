# Loki and Alloy

Accepted for the lab implementation.

One Alloy deployment reads pod logs via the Kubernetes API. Loki retains 72 hours on a small volume to cover demonstrations without filling the node. Parse request_id at query time to keep label cardinality bounded.

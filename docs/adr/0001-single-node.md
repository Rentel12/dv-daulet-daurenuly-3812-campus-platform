# One k3s server

Accepted for the lab implementation.

The variant requires one server. Traefik and Metrics Server ship with k3s. Two replicas permit rolling updates. Node loss stops both replicas and requires recovery from S3.

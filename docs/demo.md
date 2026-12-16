# Four-minute demo and evidence checklist

Use an SSM shell as root in /opt/repairs/<SHA>. Set N=dv-daulet-daurenuly-3812-repairs, P=dv-daulet-daurenuly-3812, URL and BUCKET from Terraform. Keep credentials out of the recording.

**00:00–00:45.** Open the queue and report a broken lamp. Read /info. Show the GitHub SHA, pipeline gates and ECR image size. From the laptop try Test-NetConnection on the node IP at 5432, then compare HTTP 80. Show the headless PG service and the NetworkPolicy.

**00:45–01:40.** Run bash ops/verify.sh "$URL" and show HPA and PVC. During a controlled test against your own lab URL run a bounded load locally on the node and watch the HPA in a second shell.

~~~bash
kubectl -n "$N" get hpa -w
# Separate shell
seq 1 6 | xargs -P6 -I{} timeout 100 bash -c 'while curl -fsS http://localhost/info >/dev/null; do :; done'
~~~

**01:40–02:30.** Show a rollout and undo under continuous requests. In another shell run a loop for 150 iterations, count failed responses and report the actual count. Record ready replicas and the image before and after.

~~~bash
for i in {1..150}; do curl -fsS http://localhost/readyz >/dev/null || echo FAIL; sleep 1; done | grep -c FAIL
kubectl -n "$N" rollout history deploy/"$N"
kubectl -n "$N" rollout undo deploy/"$N"
kubectl -n "$N" rollout status deploy/"$N"
~~~

**02:30–03:20.** Run the backup, restore only into drill, truncate drill.items and restore drill again. Compare IDs and row counts with campus. The production role checks roll back even if an unexpected privilege exists.

~~~bash
bash ops/backup.sh "$BUCKET"
bash ops/restore.sh "$BUCKET" drill
kubectl -n "$N" exec "$P-pg-0" -- psql -U admin -d drill -c 'TRUNCATE items' -c 'SELECT count(*) FROM items'
bash ops/restore.sh "$BUCKET" drill
~~~

**03:20–04:00.** Forward Grafana privately via SSM and a node-side kubectl port-forward of the Grafana service to 3000. Open [Operations](http://localhost:3000/d/dorm) and Explore. Query `{namespace="dv-daulet-daurenuly-3812-repairs",container="web"} | json | request_id="dorm-demo-3812"`. Inspect RED and PostgreSQL. For a controlled alert drill, scale only the exporter to zero and restore it to one immediately after observing PostgresUnavailable. Allow time for missing series and the one-minute hold. This alert can also mean exporter failure. Verify pg_up returns to 1.

Record the video link after capture. Save separate proof for secret rotation, branch protection, a blocked PR and its fix, three releases, the clean plan and destroy/reapply. Never show the contents of Secrets, .env, Terraform state or session credentials.

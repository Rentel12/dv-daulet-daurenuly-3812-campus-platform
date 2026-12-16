# PostgreSQL ownership

Accepted for the lab implementation.

A StatefulSet and local-path PVC keep data through pod restarts. The admin owns items and its sequence. app_rw only writes data and app_ro reads it. pg_monitor adds visibility into statistics for the exporter. An extra VM would increase lab cost.

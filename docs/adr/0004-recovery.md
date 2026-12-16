# Daily custom-format dumps

Accepted for the lab implementation.

A UTC host cron job streams a consistent pg_dump, checks the archive directory and uploads to an S3 prefix with 14-day expiry. A separate drill database tests recovery without deleting live requests. A missed session increases the intended 24-hour recovery point.

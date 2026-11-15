#!/bin/sh
# A failed dump must never be logged as a successful backup.
set -eu
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-7}"
case "$RETENTION_DAYS" in ''|*[!0-9]*) echo 'BACKUP_RETENTION_DAYS must be an integer' >&2; exit 1;; esac
mkdir -p /backups
RAW=/backups/.incomplete.sql
PART=/backups/.incomplete.sql.gz
trap 'rm -f "$RAW" "$PART"' EXIT HUP INT TERM
while true; do
  STAMP=$(date -u +%Y%m%d_%H%M%S)
  FILE="/backups/sarathy_${STAMP}.sql.gz"
  if MYSQL_PWD="${MARIADB_ROOT_PASSWORD}" mariadb-dump -h mariadb -u root --single-transaction --all-databases > "$RAW" && gzip -c "$RAW" > "$PART"; then
    mv "$PART" "$FILE"
    echo "[backup] $(date -Iseconds) dump complete: $FILE"
    find /backups -name 'sarathy_*.sql.gz' -mtime "+${RETENTION_DAYS}" -delete
  else
    echo '[backup] DUMP FAILED — check database connectivity and credentials' >&2
  fi
  rm -f "$RAW" "$PART"
  sleep 86400
done

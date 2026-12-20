#!/bin/sh
# Same image runs three roles: web, worker and beat.
set -e

role="${1:-web}"

case "$role" in
  web)
    if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
      echo "Applying database migrations"
      django-admin migrate --noinput
    fi
    echo "Collecting static files"
    django-admin collectstatic --noinput --verbosity 0
    exec gunicorn banking_system.asgi:application -c /app/gunicorn.conf.py
    ;;
  worker)
    exec celery -A banking_system worker --loglevel "${LOG_LEVEL:-INFO}"
    ;;
  beat)
    exec celery -A banking_system beat --loglevel "${LOG_LEVEL:-INFO}"
    ;;
  *)
    exec "$@"
    ;;
esac

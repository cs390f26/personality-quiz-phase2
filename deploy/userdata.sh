#!/bin/bash
set -euo pipefail

exec > >(tee -a /var/log/personality-quiz-userdata.log) 2>&1

APP_DIR=/home/ec2-user/personality-quiz-monolith
: "${GITHUB_USERNAME:?GITHUB_USERNAME is required}"
: "${DB_HOST:?DB_HOST is required}"
: "${DB_SECRET_ARN:?DB_SECRET_ARN is required}"

echo "Installing application prerequisites."
dnf install -y git python3.12

echo "Cloning the application repository."
runuser -u ec2-user -- git clone --depth 1 \
    "https://github.com/${GITHUB_USERNAME}/personality-quiz-phase2.git" \
    "$APP_DIR"

echo "Installing the application and Python dependencies."
runuser -u ec2-user -- bash -e -c '
    cd /home/ec2-user/personality-quiz-monolith
    python3.12 -m venv .venv
    .venv/bin/pip install --upgrade pip
    .venv/bin/pip install -r requirements.txt
    .venv/bin/pip install -e .
'

echo "Retrieving database credentials from Secrets Manager."
umask 077
APP_DIR="$APP_DIR" \
DB_HOST="$DB_HOST" \
DB_SECRET_ARN="$DB_SECRET_ARN" \
"$APP_DIR/.venv/bin/python" - <<'PY'
import json
import os
import pwd
from pathlib import Path

import boto3

secret_response = boto3.client("secretsmanager").get_secret_value(
    SecretId=os.environ["DB_SECRET_ARN"]
)
credentials = json.loads(secret_response["SecretString"])
username = credentials.get("username")
password = credentials.get("password")
if not isinstance(username, str) or not username:
    raise RuntimeError("The database secret has no username.")
if not isinstance(password, str) or not password:
    raise RuntimeError("The database secret has no password.")

env_path = Path(os.environ["APP_DIR"]) / ".env"
env_values = {
    "DB_HOST": os.environ["DB_HOST"],
    "DB_PORT": "3306",
    "DB_NAME": "personality_quiz",
    "DB_USER": username,
    "DB_PASSWORD": password,
}
descriptor = os.open(env_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(descriptor, "w", encoding="utf-8") as env_file:
    for key, value in env_values.items():
        env_file.write(f"{key}={value}\n")

ec2_user = pwd.getpwnam("ec2-user")
os.chown(env_path, ec2_user.pw_uid, ec2_user.pw_gid)
PY

echo "Waiting for RDS to accept connections."
(
    cd "$APP_DIR"
    "$APP_DIR/.venv/bin/python" - <<'PY'
import time

import mysql.connector

from personality_quiz.settings import ensure_settings

settings = ensure_settings()
last_error = None
for attempt in range(30):
    try:
        connection = mysql.connector.connect(
            host=settings["DB_HOST"],
            port=int(settings["DB_PORT"]),
            user=settings["DB_USER"],
            password=settings["DB_PASSWORD"],
            database=settings["DB_NAME"],
            connection_timeout=5,
        )
    except mysql.connector.Error as exc:
        last_error = exc
        if attempt < 29:
            print(f"RDS is not ready yet; retry {attempt + 1}/30.")
            time.sleep(10)
    else:
        connection.close()
        print("RDS connection is ready.")
        break
else:
    raise SystemExit(f"RDS did not become available: {last_error}")
PY
)

echo "Creating database tables and loading sample data."
runuser -u ec2-user -- bash -e -c '
    cd /home/ec2-user/personality-quiz-monolith
    .venv/bin/python scripts/create_tables.py
    .venv/bin/python scripts/seed.py
'

echo "Installing and starting the application service."
install -o root -g root -m 0644 \
    "$APP_DIR/deploy/personality_quiz.service" \
    /etc/systemd/system/personality_quiz.service
systemctl daemon-reload
systemctl enable --now personality_quiz.service

echo "Checking application health."
for attempt in {1..30}; do
    if curl --fail --silent http://127.0.0.1/health >/dev/null; then
        echo "Personality Quiz is responding on port 80."
        exit 0
    fi
    sleep 2
done

systemctl status personality_quiz.service --no-pager || true
echo "Application health check failed." >&2
exit 1

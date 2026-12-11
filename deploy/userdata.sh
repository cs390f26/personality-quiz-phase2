#!/bin/bash
set -euo pipefail

APP_DIR=/home/ec2-user/personality-quiz-monolith
: "${GITHUB_USERNAME:?GITHUB_USERNAME is required}"
: "${DB_HOST:?DB_HOST is required}"
: "${DB_SECRET_ARN:?DB_SECRET_ARN is required}"

dnf install -y git python3.12
runuser -u ec2-user -- git clone \
    "https://github.com/${GITHUB_USERNAME}/personality-quiz-phase2.git" \
    "$APP_DIR"

runuser -u ec2-user -- bash -e -c '
    cd /home/ec2-user/personality-quiz-monolith
    python3.12 -m venv .venv
    .venv/bin/pip install --upgrade pip
    .venv/bin/pip install -r requirements.txt
    .venv/bin/pip install -e .
'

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

secret = boto3.client("secretsmanager").get_secret_value(
    SecretId=os.environ["DB_SECRET_ARN"]
)
credentials = json.loads(secret["SecretString"])

env_path = Path(os.environ["APP_DIR"]) / ".env"
env_values = {
    "DB_HOST": os.environ["DB_HOST"],
    "DB_PORT": "3306",
    "DB_NAME": "personality_quiz",
    "DB_USER": credentials["username"],
    "DB_PASSWORD": credentials["password"],
}
descriptor = os.open(env_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(descriptor, "w", encoding="utf-8") as env_file:
    for key, value in env_values.items():
        env_file.write(f"{key}={value}\n")
ec2_user = pwd.getpwnam("ec2-user")
os.chown(env_path, ec2_user.pw_uid, ec2_user.pw_gid)
PY

runuser -u ec2-user -- bash -e -c '
    cd /home/ec2-user/personality-quiz-monolith
    .venv/bin/python scripts/create_tables.py
    .venv/bin/python scripts/seed.py
'

install -o root -g root -m 0644 \
    "$APP_DIR/deploy/personality_quiz.service" \
    /etc/systemd/system/personality_quiz.service
systemctl daemon-reload
systemctl enable --now personality_quiz.service

#!/bin/bash
set -euo pipefail

APP_DIR=/home/ec2-user/personality-quiz-monolith
GITHUB_USERNAME=${GITHUB_USERNAME:-cs390f26}

echo "Installing the application."
dnf install -y git python3.12
runuser -u ec2-user -- git clone --branch main --depth 1 \
    "https://github.com/${GITHUB_USERNAME}/personality-quiz-phase2.git" "$APP_DIR"

cd "$APP_DIR"
runuser -u ec2-user -- python3.12 -m venv .venv
runuser -u ec2-user -- .venv/bin/pip install -r requirements.txt -e .

if [[ -n "${DB_SECRET_ARN:-}" ]]; then
    echo "Configuring RDS."
    : "${DB_HOST:?Set DB_HOST to the RDS endpoint}"
    : "${AWS_DEFAULT_REGION:?Set AWS_DEFAULT_REGION to the RDS region}"
    DB_PORT=${DB_PORT:-3306}
    database_auth=$(printf 'DB_SECRET_ARN=%s\nAWS_DEFAULT_REGION=%s' \
        "$DB_SECRET_ARN" "$AWS_DEFAULT_REGION")
else
    echo "Configuring local MariaDB."
    dnf install -y mariadb105-server
    systemctl enable --now mariadb
    for attempt in {1..30}; do
        if mysqladmin --protocol=socket ping --silent; then
            break
        fi
        sleep 2
    done
    mysqladmin --protocol=socket ping --silent

    password=$(openssl rand -hex 16)
    mysql --protocol=socket --user=root <<SQL
CREATE DATABASE IF NOT EXISTS personality_quiz;
CREATE USER IF NOT EXISTS 'quiz_app'@'127.0.0.1' IDENTIFIED BY '$password';
ALTER USER 'quiz_app'@'127.0.0.1' IDENTIFIED BY '$password';
GRANT ALL PRIVILEGES ON personality_quiz.* TO 'quiz_app'@'127.0.0.1';
SQL
    DB_HOST=127.0.0.1
    DB_PORT=3306
    database_auth=$(printf 'DB_USER=quiz_app\nDB_PASSWORD=%s' "$password")
fi

runuser -u ec2-user -- bash -c 'umask 077; cat > .env' <<ENV
DB_HOST=$DB_HOST
DB_PORT=$DB_PORT
DB_NAME=personality_quiz
$database_auth
ENV

echo "Creating the quiz tables and loading sample data."
runuser -u ec2-user -- .venv/bin/python scripts/create_tables.py
runuser -u ec2-user -- .venv/bin/python scripts/seed.py

echo "Starting the application."
install -m 0644 deploy/personality_quiz.service /etc/systemd/system/personality_quiz.service
systemctl daemon-reload
systemctl enable --now personality_quiz.service

for attempt in {1..30}; do
    if curl -fsS --max-time 3 http://127.0.0.1/health >/dev/null 2>&1; then
        echo "Personality Quiz is ready on port 80."
        exit 0
    fi
    sleep 2
done

journalctl -u personality_quiz.service --no-pager -n 30
echo "Personality Quiz failed its health check." >&2
exit 1

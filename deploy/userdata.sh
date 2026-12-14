#!/bin/bash
set -euo pipefail

# This script is intended to be run as EC2 user data on an Amazon Linux 2023 instance.
APP_DIR=/home/ec2-user/personality-quiz-phase2
# Default to the cs390f26 GitHub username if GITHUB_USERNAME is not set in the environment.
GITHUB_USERNAME=${GITHUB_USERNAME:-cs390f26}

echo "Installing the application."
# Install dependencies
dnf install -y git python3.12
runuser -u ec2-user -- git clone --branch main --depth 1 \
    "https://github.com/${GITHUB_USERNAME}/personality-quiz-phase2.git" "$APP_DIR"

cd "$APP_DIR"
# Create a virtual environment and install the application dependencies.
runuser -u ec2-user -- python3.12 -m venv .venv
runuser -u ec2-user -- .venv/bin/pip install -r requirements.txt -e .

# Configure the database.
if [[ -n "${DB_SECRET_ARN:-}" ]]; then # If DB_SECRET_ARN is set, use RDS; otherwise, install MariaDB locally.
    echo "Configuring RDS."
    : "${DB_HOST:?Set DB_HOST to the RDS endpoint}"
    : "${AWS_DEFAULT_REGION:?Set AWS_DEFAULT_REGION to the RDS region}"
    DB_PORT=${DB_PORT:-3306} # Default to the standard MySQL port if not set.
    database_auth=$(printf 'DB_SECRET_ARN=%s\nAWS_DEFAULT_REGION=%s' \
        "$DB_SECRET_ARN" "$AWS_DEFAULT_REGION")
else
    echo "Configuring local MariaDB."
    dnf install -y mariadb105-server
    systemctl enable --now mariadb 
    for attempt in {1..30}; do # Wait for the database to be ready.
        if mysqladmin --protocol=socket ping --silent; then
            break
        fi
        sleep 2 # Wait 2 seconds before retrying.
    done
    mysqladmin --protocol=socket ping --silent
    password=$(openssl rand -hex 16) # Generate a random password for the database user.
    mysql --protocol=socket --user=root <<SQL # Configure the database and user.
CREATE DATABASE IF NOT EXISTS personality_quiz;
CREATE USER IF NOT EXISTS 'quiz_app'@'127.0.0.1' IDENTIFIED BY '$password';
ALTER USER 'quiz_app'@'127.0.0.1' IDENTIFIED BY '$password';
GRANT ALL PRIVILEGES ON personality_quiz.* TO 'quiz_app'@'127.0.0.1';
SQL
    DB_HOST=127.0.0.1
    DB_PORT=3306
    database_auth=$(printf 'DB_USER=quiz_app\nDB_PASSWORD=%s' "$password")
fi

# Create the .env file for the application.
runuser -u ec2-user -- bash -c 'umask 077; cat > .env' <<ENV
DB_HOST=$DB_HOST
DB_PORT=$DB_PORT
DB_NAME=personality_quiz
$database_auth
ENV

# Initialize the database.
echo "Checking quiz database setup."
runuser -u ec2-user -- .venv/bin/python -m scripts.initialize_db

# Start the application as a systemd service.
echo "Starting the application."
install -m 0644 deploy/personality_quiz.service /etc/systemd/system/personality_quiz.service
systemctl daemon-reload
systemctl enable --now personality_quiz.service

# Wait for the application to be ready.
for attempt in {1..30}; do 
    if curl -fsS --max-time 3 http://127.0.0.1/health >/dev/null 2>&1; then
        echo "Personality Quiz is ready on port 80."
        exit 0
    fi
    sleep 2 # Wait 2 seconds before retrying.
done

# Application failed to start within the expected time frame. 
journalctl -u personality_quiz.service --no-pager -n 30 # Print the last 30 lines of the service logs for debugging.
echo "Personality Quiz failed its health check." >&2
exit 1

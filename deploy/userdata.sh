#!/bin/bash
#Paste the contents of this file into the user data field
#under 'Advanced Details' while launching an EC2 instance.

# Exit on error, undefined variable, or failure in a pipeline.
set -euo pipefail

# User data runs as root and generates a unique application database password.
APP_DIR=/home/ec2-user/personality-quiz-monolith

# Install Git, Python, and the local MySQL-compatible database server.
yum install -y git python3.12 mariadb105-server
systemctl enable --now mariadb

# Wait up to one minute for MariaDB to accept local connections.
for attempt in {1..30}; do
    if mysqladmin --protocol=socket ping --silent; then
        break
    fi
    sleep 2
done
mysqladmin --protocol=socket ping --silent

# Clone this repository and cd into the app directory.
GITHUB_USERNAME=${GITHUB_USERNAME:-cs390f26}
runuser -u ec2-user -- git clone \
    "https://github.com/${GITHUB_USERNAME}/personality-quiz-phase2.git" \
    "$APP_DIR"

#create a virtual environment, upgrade + install the necesary packages
runuser -u ec2-user -- bash -e -c '
    cd /home/ec2-user/personality-quiz-monolith
    python3.12 -m venv .venv
    .venv/bin/pip install --upgrade pip
    .venv/bin/pip install -r requirements.txt
    .venv/bin/pip install -e .
'

# Generate a unique password for this instance's application database account.
PASSWORD=$(openssl rand -hex 16)

# Create the database and application account for TCP connections.
mysql --protocol=socket --user=root <<SQL
CREATE DATABASE IF NOT EXISTS personality_quiz;

CREATE USER IF NOT EXISTS 'quiz_app'@'127.0.0.1'
IDENTIFIED BY '${PASSWORD}';

ALTER USER 'quiz_app'@'127.0.0.1'
IDENTIFIED BY '${PASSWORD}';

GRANT ALL PRIVILEGES ON personality_quiz.*
TO 'quiz_app'@'127.0.0.1';

FLUSH PRIVILEGES;
SQL

# Store the same credential for the application, readable only by its owner.
(
    umask 077
    cat > "$APP_DIR/.env" <<EOF
DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=personality_quiz
DB_USER=quiz_app
DB_PASSWORD=$PASSWORD
EOF
)
chown ec2-user:ec2-user "$APP_DIR/.env"
chmod 600 "$APP_DIR/.env"

# Create the tables and populate them with sample quiz data.
runuser -u ec2-user -- bash -e -c '
    cd /home/ec2-user/personality-quiz-monolith
    .venv/bin/python scripts/create_tables.py
    .venv/bin/python scripts/seed.py
'

# Install and enable the systemd service for the application.
install -o root -g root -m 0644 \
    "$APP_DIR/deploy/personality_quiz.service" \
    /etc/systemd/system/personality_quiz.service
systemctl daemon-reload
systemctl enable --now personality_quiz.service
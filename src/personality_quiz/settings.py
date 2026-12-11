"""Load database settings for local MySQL/MariaDB or RDS."""

import json
import os
from functools import lru_cache

import boto3
from botocore.exceptions import BotoCoreError, ClientError
from dotenv import load_dotenv

REQUIRED_SETTINGS = (
    "DB_HOST",
    "DB_PORT",
    "DB_NAME",
    "DB_USER",
    "DB_PASSWORD",
)


@lru_cache(maxsize=1)
def _read_database_secret(secret_arn: str, region: str | None) -> tuple[str, str]:
    """Fetch credentials once per process using the EC2 instance profile."""
    try:
        client = boto3.client("secretsmanager", region_name=region)
        secret = client.get_secret_value(SecretId=secret_arn)
    except (BotoCoreError, ClientError) as exc:
        raise RuntimeError(f"Could not read the database secret: {exc}") from exc

    try:
        credentials = json.loads(secret["SecretString"])
        username = credentials["username"]
        password = credentials["password"]
    except (KeyError, TypeError, ValueError):
        raise RuntimeError("The database secret must contain a username and password.") from None
    if not all(isinstance(value, str) and value for value in (username, password)):
        raise RuntimeError("The database secret must contain a username and password.")
    return username, password


def ensure_settings() -> dict[str, str]:
    """Return the database settings, resolving credentials from a secret when configured."""
    load_dotenv()
    settings = {name: os.environ.get(name, "") for name in REQUIRED_SETTINGS}

    if secret_arn := os.environ.get("DB_SECRET_ARN"):
        settings["DB_USER"], settings["DB_PASSWORD"] = _read_database_secret(
            secret_arn, os.environ.get("AWS_DEFAULT_REGION")
        )

    missing = [name for name, value in settings.items() if not value]
    if missing:
        raise RuntimeError(
            "Missing required settings in the environment / .env: "
            + ", ".join(missing)
        )

    return settings

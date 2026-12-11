import json
import os
from unittest.mock import Mock

import pytest
from botocore.exceptions import ClientError

from personality_quiz import settings


SECRET_ARN = "arn:aws:secretsmanager:us-east-1:123456789012:secret:quiz-abcdef"


@pytest.fixture
def endpoint(monkeypatch):
    monkeypatch.setattr(settings, "load_dotenv", lambda: None)
    for key in (*settings.REQUIRED_SETTINGS, "DB_SECRET_ARN", "AWS_DEFAULT_REGION"):
        monkeypatch.delenv(key, raising=False)

    endpoint = {
        "DB_HOST": "127.0.0.1",
        "DB_PORT": "3306",
        "DB_NAME": "personality_quiz",
    }
    for key, value in endpoint.items():
        monkeypatch.setenv(key, value)
    settings._read_database_secret.cache_clear()
    yield endpoint
    settings._read_database_secret.cache_clear()


def test_local_settings_use_configured_password(endpoint, monkeypatch):
    monkeypatch.setenv("DB_USER", "quiz_app")
    monkeypatch.setenv("DB_PASSWORD", "local-password")
    client = Mock()
    monkeypatch.setattr(settings.boto3, "client", client)

    assert settings.ensure_settings() == {
        **endpoint,
        "DB_USER": "quiz_app",
        "DB_PASSWORD": "local-password",
    }
    client.assert_not_called()


def test_rds_settings_use_secret_in_the_configured_region(endpoint, monkeypatch):
    monkeypatch.setenv("DB_HOST", "quiz.example.rds.amazonaws.com")
    monkeypatch.setenv("DB_SECRET_ARN", SECRET_ARN)
    monkeypatch.setenv("AWS_DEFAULT_REGION", "us-east-1")
    client = Mock()
    client.return_value.get_secret_value.return_value = {
        "SecretString": json.dumps({"username": "quiz_app", "password": "generated"})
    }
    monkeypatch.setattr(settings.boto3, "client", client)
    expected = {
        **endpoint,
        "DB_HOST": "quiz.example.rds.amazonaws.com",
        "DB_USER": "quiz_app",
        "DB_PASSWORD": "generated",
    }

    assert settings.ensure_settings() == expected
    assert settings.ensure_settings() == expected
    client.assert_called_once_with("secretsmanager", region_name="us-east-1")
    client.return_value.get_secret_value.assert_called_once_with(SecretId=SECRET_ARN)
    assert "DB_PASSWORD" not in os.environ


@pytest.mark.parametrize(
    "secret_string",
    ["invalid json", "{}", '{"username":"quiz_app","password":""}'],
)
def test_rds_rejects_malformed_secret(endpoint, monkeypatch, secret_string):
    monkeypatch.setenv("DB_SECRET_ARN", SECRET_ARN)
    client = Mock()
    client.return_value.get_secret_value.return_value = {"SecretString": secret_string}
    monkeypatch.setattr(settings.boto3, "client", client)

    with pytest.raises(RuntimeError, match="must contain a username and password"):
        settings.ensure_settings()


def test_rds_reports_secret_permission_error(endpoint, monkeypatch):
    monkeypatch.setenv("DB_SECRET_ARN", SECRET_ARN)
    client = Mock()
    client.return_value.get_secret_value.side_effect = ClientError(
        {"Error": {"Code": "AccessDeniedException", "Message": "Access denied"}},
        "GetSecretValue",
    )
    monkeypatch.setattr(settings.boto3, "client", client)

    with pytest.raises(RuntimeError, match="Could not read the database secret: .*AccessDenied"):
        settings.ensure_settings()

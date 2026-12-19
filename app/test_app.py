import pytest
import socket

from app import app

@pytest.fixture
def client():
    app.config["TESTING"] = True

    with app.test_client() as client:
        yield client


def test_home_status_code(client):
    response = client.get("/")

    assert response.status_code == 200


def test_home_message(client):
    response = client.get("/")
    data = response.get_json()

    assert data["message"] == "Welcome to AWS EKS Gitops Platform"

def test_home_hostname(client):
    response = client.get("/")
    data = response.get_json()

    assert data["hostname"] == socket.gethostname()

def test_home_version(client, monkeypatch):
    monkeypatch.setenv("APP_VERSION", "2.0.0")

    response = client.get("/")
    data = response.get_json()

    assert data["version"] == "2.0.0"


def test_home_environment(client, monkeypatch):
    monkeypatch.setenv("APP_ENV", "production")

    response = client.get("/")
    data = response.get_json()

    assert data["environment"] == "production"

def test_health_endpoint(client):
    response = client.get("/health")
    data = response.get_json()

    assert response.status_code == 200
    assert data["status"] == "healthy"

def test_readiness_endpoint(client):
    response = client.get("/ready")
    data = response.get_json()

    assert response.status_code == 200
    assert data["status"] == "ready"

def test_invalid_endpoint(client):
    response = client.get("/invalid")

    assert response.status_code == 404

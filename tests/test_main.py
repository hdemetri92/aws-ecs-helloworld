from fastapi.testclient import TestClient

from python_service.main import app

client = TestClient(app)


def test_hello_api() -> None:
    response = client.get("/api/hello")

    assert response.status_code == 200
    assert response.json() == {
        "message": "Hello, world!",
        "application": "Hello SaaS",
    }


def test_frontend_is_served_by_the_application() -> None:
    response = client.get("/")

    assert response.status_code == 200
    assert "Welcome to the hello world landing page!" in response.text


def test_frontend_stylesheet_is_served_by_the_application() -> None:
    response = client.get("/styles.css")

    assert response.status_code == 200
    assert ".welcome-card" in response.text


def test_health_check() -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}

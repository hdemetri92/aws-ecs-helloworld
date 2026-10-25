from pathlib import Path

from fastapi.testclient import TestClient

from python_service.main import app

client = TestClient(app)
FRONTEND_DIR = Path(__file__).resolve().parents[1] / "frontend"


def test_hello_api() -> None:
    response = client.get("/api/hello")

    assert response.status_code == 200
    assert response.json() == {
        "message": "Hello, world!",
        "application": "Hello SaaS",
    }


def test_frontend_files_are_published_separately() -> None:
    html = (FRONTEND_DIR / "index.html").read_text()
    css = (FRONTEND_DIR / "styles.css").read_text()

    assert "Welcome to the hello world landing page!" in html
    assert 'href="/styles.css"' in html
    assert 'fetch("/api/hello")' in html
    assert ".welcome-card" in css


def test_api_does_not_serve_frontend() -> None:
    response = client.get("/")

    assert response.status_code == 404


def test_health_check() -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}

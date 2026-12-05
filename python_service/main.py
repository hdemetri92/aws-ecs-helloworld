import logging
from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

app = FastAPI(title="Hello SaaS", version="0.1.0")
frontend_dir = Path(__file__).resolve().parents[1] / "frontend"


@app.get("/api/hello")
def hello() -> dict[str, str]:
    return {"message": "Hello, world!", "application": "Hello SaaS"}


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


if frontend_dir.is_dir():
    app.mount("/", StaticFiles(directory=frontend_dir, html=True), name="frontend")
else:
    logging.getLogger(__name__).error(
        "Frontend assets are missing from the application image: %s",
        frontend_dir,
    )

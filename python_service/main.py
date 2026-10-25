from fastapi import FastAPI

app = FastAPI(title="Hello SaaS", version="0.1.0")


@app.get("/api/hello")
def hello() -> dict[str, str]:
    return {"message": "Hello, world!", "application": "Hello SaaS"}


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}

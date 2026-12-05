# Application and Frontend

The application consists of a static frontend and a small FastAPI backend.
The frontend is served by the FastAPI container behind the ALB. CloudFront and
the private S3 frontend origin remain optional for AWS accounts approved to
create distributions.

## Python service

The service entry point is
[`python_service/main.py`](../python_service/main.py). It exposes:

| Route | Purpose |
| --- | --- |
| `GET /api/hello` | Returns a hello-world JSON response |
| `GET /health` | ECS/ALB health check |
| `GET /` and static files | Serves the frontend when its files are packaged |

FastAPI runs under Uvicorn in the container and does not currently connect to
the optional PostgreSQL database.

## Static frontend

The frontend lives in [`frontend/`](../frontend). The app serves these files
from the container, so `/` and `/styles.css` share the ALB hostname with
`/api/hello`. When CloudFront is enabled, it can instead serve the frontend
from the private S3 bucket and forward API requests to the ALB. The page's
button calls the same-origin `/api/hello` endpoint.

## Local development

Requires Python 3.12 or newer:

```sh
python -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
uvicorn python_service.main:app --reload
```

Visit `http://localhost:8000/` for the frontend and
`http://localhost:8000/docs` for the generated API documentation.

## Tests and container

Tests live in [`tests/`](../tests) and cover the frontend, hello endpoint, and
health check. Run them with:

```sh
pytest
```

The root [`Dockerfile`](../Dockerfile) installs runtime dependencies, copies
`python_service/`, and starts Uvicorn as a non-root user. The frontend must
also be copied into the image (`COPY frontend ./frontend`); without it, the
service logs the missing asset directory and returns 404 for `/`. Adding that
copy causes the deployment workflow to rebuild the application image.

```sh
docker build -t hello-saas .
docker run --rm -p 8000:8000 hello-saas
```

GitHub Actions runs the tests and builds the container when the Python service,
tests, Dockerfile, or Python dependencies change. See the
[deployment workflows guide](./deployment-workflows.md) for the deployment
sequence and path filters.

## Current scope

This is a hello-world service, not a complete SaaS application. It has no
authentication, persistence, or application-level database integration. The
optional RDS resource is an infrastructure example only.

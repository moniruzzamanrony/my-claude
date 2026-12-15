# FastAPI (Python, uv)

## Questions (one round)

- API type: **REST JSON API** (default) / also server-rendered pages (then the design
  workflow applies) / WebSockets.
- Database: **none** (default) / PostgreSQL / SQLite / other. If chosen: SQLAlchemy 2.x
  (typed ORM) + Alembic; sync or async, matching the driver.
- Authentication: **none** (default) / OAuth2 password + JWT / external IdP (OIDC).
- Background processing: **none** (default) / FastAPI `BackgroundTasks` (small jobs) / a
  task queue (only if requested).
- Python version: the newest stable version supported by FastAPI and available through `uv`.

## Versions

`uv --version`; `uv python list` to see available interpreters. Look up FastAPI's current
version and supported Pythons on PyPI or in its docs. Let `uv add` resolve and lock versions.

## Initialization

```bash
uv init --package --python <3.x> <name>      # src layout + build backend
cd <name>
uv add "fastapi[standard]" pydantic-settings
uv add --dev pytest ruff mypy                 # httpx for TestClient comes with fastapi[standard]
# with DB:   uv add sqlalchemy alembic <driver>; uv run alembic init migrations
```

Run `uv init --help` first if a flag is rejected. Commit `uv.lock` and `.python-version`.

## Structure

```
src/<pkg>/
├── __init__.py
├── main.py                 # create_app(): FastAPI(), include routers, exception handlers, lifespan
├── core/
│   ├── config.py           # Settings(BaseSettings), get_settings() cached dependency
│   ├── errors.py           # domain exceptions + handlers → consistent JSON error body
│   └── logging.py          # logging setup (stdlib; structured only if requested)
├── api/
│   ├── router.py           # aggregates feature routers under /api/v1
│   └── health.py           # GET /health
├── features/<feature>/
│   ├── router.py           # APIRouter: HTTP only
│   ├── schemas.py          # Pydantic request/response models
│   ├── service.py          # business logic, typed, no FastAPI imports
│   └── repository.py       # data access (only with DB)
└── db/                     # session.py, base.py (only with DB)
tests/
├── conftest.py             # app + TestClient fixtures, settings override
└── features/test_<feature>.py
```

## Rules

- Routers stay thin. Services contain logic and never import FastAPI. Use dependency
  injection (`Depends`) for settings, DB sessions and services.
- Separate Pydantic schemas for input and output; never return ORM objects directly
  (`response_model` / return-type annotations).
- `async def` only when the call chain is async end to end (async driver / client);
  otherwise plain `def` (FastAPI runs it in a threadpool). Never block inside `async def`.
- Settings come only from `pydantic-settings`, read from env / `.env`. No `os.getenv`
  scattered around.
- Centralized exception handlers give one error shape (e.g. `{"error": {"code", "message"}}`)
  or RFC 9457 problem+json. Use one shape consistently.
- Full type hints; `mypy` on `src` (strict-leaning config in `pyproject.toml`).
- DB: schema changes only through Alembic migrations; one session per request through a
  dependency.

## Tooling (pyproject.toml)

- Ruff: `line-length = 100`, `target-version` from `requires-python`; lint
  `select = ["E", "F", "I", "B", "UP", "N", "SIM", "S"]` (relax `S101` in tests);
  `ruff format` as the formatter.
- Pytest: `testpaths = ["tests"]`, `pythonpath = ["src"]` (if needed), `addopts = "-ra"`.
- Mypy: `strict = true` for `src`, with a plugin for Pydantic.

## Commands

| Purpose | Command |
|---|---|
| Run (dev) | `uv run fastapi dev src/<pkg>/main.py` |
| Run (prod-like) | `uv run fastapi run src/<pkg>/main.py` |
| Format / check | `uv run ruff format .` / `uv run ruff format --check .` |
| Lint | `uv run ruff check .` |
| Types | `uv run mypy src` |
| Test | `uv run pytest` |
| Migrations | `uv run alembic revision --autogenerate -m "…"` / `uv run alembic upgrade head` |
| Smoke | `curl -sf localhost:8000/health` |

## Starter

`create_app()`, Settings, error handlers, `/health`, and one small real router from the
requirements (or `/api/v1/info` from settings if no domain exists yet), with service unit
tests and a `TestClient` API test.

## References

- FastAPI, bigger applications: https://fastapi.tiangolo.com/tutorial/bigger-applications/
- Settings and env vars: https://fastapi.tiangolo.com/advanced/settings/
- Dependencies: https://fastapi.tiangolo.com/tutorial/dependencies/
- Handling errors: https://fastapi.tiangolo.com/tutorial/handling-errors/
- Testing: https://fastapi.tiangolo.com/tutorial/testing/
- Async: https://fastapi.tiangolo.com/async/
- FastAPI CLI: https://fastapi.tiangolo.com/fastapi-cli/
- uv projects: https://docs.astral.sh/uv/guides/projects/
- Ruff: https://docs.astral.sh/ruff/
- Pydantic Settings: https://docs.pydantic.dev/latest/concepts/pydantic_settings/
- SQLAlchemy 2.0: https://docs.sqlalchemy.org/en/20/
- Alembic: https://alembic.sqlalchemy.org/

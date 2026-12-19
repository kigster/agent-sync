---
name: python-conventions
description: "Python conventions: modern Python 3.13+ with type hints everywhere, async for I/O, uv for environments, a justfile to drive the project, Pydantic data classes, PydanticAI for AI code, tests in a separate tests/ folder, and Alembic or yoyo-migrations for schema changes. Use when writing or reviewing Python, or setting up a Python project."
---

# Python

- 4-space indentation.
- Target Python 3.13 or newer and use its features: `match`, the `type` statement, PEP 695 generics, `X | None`.
- Type-hint every function signature, attribute and module-level variable.
- Run I/O-bound work concurrently with `asyncio`, or threads where a library has no async API.
- Create the environment with `uv venv` and manage dependencies with `uv`. A `justfile` drives setup, tests, lint and every other project command.
- Data classes are Pydantic models. AI code uses PydanticAI.
- Tests live in `tests/`, outside the package, so the shipped package leaves them out.
- Schema changes: Alembic when the project uses an ORM. Otherwise [yoyo-migrations](https://ollycope.com/software/yoyo/latest/), with file names that start with a timestamp to the second (`20261219141018_add_users.py`).

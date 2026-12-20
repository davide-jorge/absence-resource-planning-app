# Absence Resource Planning App

A full-stack web application for managing employee holiday: employees request leave, the accountant approves it, and accounting always knows the exact balances. Built as the end-of-semester project for Business Esbjerg.

## Tech stack

| Area | Choice |
|---|---|
| Client | React + TypeScript (Vite), React Router, API client generated with `swagger-typescript-api` |
| Server | .NET Web API, NSwag/OpenAPI, linq2db, server-side validation, GUID keys |
| Database | PostgreSQL on Neon, schema in `db/schema.sql` |
| Security | JWT bearer, Argon2id password hashing, role policies (planned for M3) |
| Tests | xUnit (unit + integration with Testcontainers), Playwright (E2E) |
| Delivery | Docker, Docker Compose, fly.io, GitHub Actions |

## Project layout

```
client/                    React app (+ Dockerfile, nginx.conf, fly.toml)
server/
  Api/                     endpoints, DI wiring, OpenAPI
  Service/                 business logic (pure calculators in Calculation/)
  Infrastructure/          linq2db generated code, repositories
  Security/                password hashing, tokens
  Tests/UnitTests/         xUnit
  Tests/IntegrationTests/  WebApplicationFactory + Testcontainers
  Dockerfile, fly.toml
Tests/e2e/                 Playwright
db/schema.sql, seed.sql    database source of truth and seed data
compose.yaml
```

Dependencies point one way: `Api → Service → Infrastructure`. The calculators in `Service/Calculation` use no database types, so they are unit-tested without a database.

## GitHub workflow

Work is tracked in a GitHub **Project** (Kanban) with **Issues** grouped in **Milestones** (M0 … M10). Each issue gets its own **branch** (`feat/<issue>-name`) and a **pull request** (`Closes #n`). `main` is protected: a PR and passing **GitHub Actions** checks are required. **Actions** build and test the server and client on every push and PR, and deploy to Fly on pushes to `main`.

**Code reviews (solo project).** GitHub does not let an author approve their own PR, so required approvals are set to 0. Each PR is self-reviewed in *Files changed* with inline comments and a checklist (tests first, server-side validation, no secrets). Risky PRs (authentication, ledger, approvals) are reviewed by a classmate or teacher.
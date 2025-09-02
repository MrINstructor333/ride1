# Ride App MVP – Architecture Overview

This document maps your MVP requirements to a pragmatic, scalable architecture and concrete components to build now. It’s intentionally simple first, but ready to grow.

## Goals
- Meet the MVP flows for Rider, Driver, and Admin.
- Keep costs low (OSM stack), support TZ-friendly payments.
- Design for real-time (WebSockets), geospatial (PostGIS), and reliability.

## System Diagram (Logical)
- Mobile Apps (Flutter)
  - Rider App (Mode A)
  - Driver App (Mode B)
  - Shared core: auth, networking, notifications
- Backend (Django)
  - Django REST Framework (HTTP APIs)
  - Django Channels (WebSockets)
  - Celery (async tasks)
  - Redis (pub/sub + Celery broker)
  - PostgreSQL + PostGIS (geo)
- Services
  - Map & Routing: OSRM (ETA, routes) + Nominatim (geocoding)
  - Payments: Flutterwave or Selcom (Mobile Money + Cards)
  - Push: FCM

## Data Flow (Happy Path)
1) Rider sends GPS → Backend queries PostGIS for drivers within 50 m.
2) Rider requests ride → Backend picks best driver and emits an offer (WS push).
3) Driver accepts → Backend confirms to rider; both track ETA via WS.
4) Trip start/end → Final fare computed (driver rate + platform fees).
5) Payment captured (for MM/Card) or marked as paid (Cash) → Receipts.
6) Ratings, wallet accruals (Phase 2), analytics events.

## Tech Choices & Rationale
- Flutter: one codebase for Rider & Driver → low cost, fast iteration.
- DRF: fast to ship robust JSON APIs; Channels adds WS without switching stack.
- PostGIS: accurate distance queries (ST_DWithin), indexable & proven.
- Redis: pub/sub for real-time driver locations; also Celery broker.
- OSRM/Nominatim: free, self-hostable; good enough for MVP.
- Payments: Flutterwave/Selcom cover TZ Mobile Money; webhook-driven.

## Repositories
- mono-repo structure (recommendation):
```
ride1/
  app/        # Flutter app(s)
  backend/    # Django project
  infra/      # Docker compose, deployment scripts
  docs/       # Architecture, API, DB, backlog
```

Current repo holds the Flutter template; we’ll add `backend/` and `infra/` progressively.

## Non-Functional Considerations
- Security: JWT auth, HTTPS-only, rate limiting, object-level permissions.
- Observability: structured logs, request IDs, error tracking.
- Reliability: idempotent endpoints, retries on webhooks, location queueing.
- Privacy: minimal PII, KYC access controls, masked phone numbers (later).

## Minimal First Slice (End-to-End)
- Rider: Map + request ride (cash only), see assigned driver.
- Driver: Toggle online, receive/accept request, start/end trip.
- Backend: Auth (OTP mock), nearby drivers, match/cascade, trip lifecycle.
- No payments yet; add after E2E works.

---

## Next
- See `API_SPEC.md` for concrete endpoints and payloads.
- See `DATABASE_DESIGN.md` for tables and indexes.
- See `BACKLOG.md` for the milestone plan.

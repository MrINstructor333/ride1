# Ride App MVP – Backlog & Milestones

## Milestone 0: Repo Setup (today)
- [x] Document architecture, API, DB, backlog (this docs/)
- [ ] Create backend skeleton (Django + DRF + Channels)
- [ ] Docker compose for DB (Postgres + PostGIS) and Redis
- [ ] Simple healthcheck endpoint and WS echo

## Milestone 1: Core Auth & Profiles
- [ ] Phone-based OTP auth (dev: mock OTP 123456)
- [ ] JWT issuance
- [ ] Rider/Driver profile endpoints
- [ ] Driver KYC upload (store in S3/MinIO or local dev)
- [ ] Admin approval flow (basic UI later)

## Milestone 2: Location & Nearby
- [ ] Driver location update endpoint + WS broadcast
- [ ] Rider nearby drivers API with 50m rule (configurable)
- [ ] GPS accuracy validation
- [ ] Map UI in Flutter for both modes

## Milestone 3: Matching & Ride Lifecycle
- [ ] Request ride API (fallback radius expansion)
- [ ] Offer to nearest driver, cascade on timeout/decline
- [ ] Accept/decline + trip start/end
- [ ] Simple pricing calc (driver rates + platform commission)
- [ ] Push notifications (basic FCM)

## Milestone 4: Payments (Phase 1)
- [ ] Cash flow (mark paid)
- [ ] Wire payment gateway stubs and webhook handling (no capture yet)

## Milestone 5: Admin Basics
- [ ] Config endpoints (fees, radius)
- [ ] KYC review
- [ ] Simple dashboards (later web UI)

## Milestone 6: Polish & Testing
- [ ] Ratings
- [ ] Receipts (email/SMS stub)
- [ ] Unit tests for pricing, distance, transitions, webhooks
- [ ] Integration test for happy path

## Stretch / Phase 2
- Wallets, MM/card capture, dispute mgmt, analytics dashboards, surge, SOS, pooling, fraud signals.

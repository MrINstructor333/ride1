# Ride App MVP – API Spec (DRF + Channels)

Base URL: https://api.example.com (dev: http://localhost:8000)
Auth: JWT (Bearer token)
WebSockets: wss://api.example.com/ws/

## Auth
- POST /auth/register { phone }
- POST /auth/verify-otp { phone, otp }
- POST /auth/login { phone, otp }
- POST /auth/refresh { refresh }

Response (login/register): { access, refresh, user: { id, role, phone, name } }

## Profiles
- GET/PUT /rider/profile
- GET/PUT /driver/profile
- POST /driver/kyc (multipart: id_front, id_back, license, selfie)
- POST /driver/vehicle (make, model, color, plate, year, images[])
- POST /driver/set-price { per_km, per_min, min_fare }

## Location
- POST /driver/update-location { lat, lng, accuracy, heading, speed }
  - rate limit: 1 req / 2s per driver
  - stores latest point; publishes to Redis pub/sub
- POST /rider/update-location { lat, lng, accuracy }

## Discovery & Matching
- GET /rider/nearby-drivers?lat=&lng=&radius=50
  - returns drivers within radius (requires accuracy <= 25 m, configurable)
- POST /rider/request-ride
  - { pickup: {lat,lng}, dest?: {lat,lng}, payment_method: 'cash'|'mm'|'card' }
  - validates at least 1 driver within 50 m, otherwise expands radius 75→100 m
- POST /ride/{id}/accept (driver)
- POST /ride/{id}/decline (driver)
- POST /ride/{id}/cancel (rider|driver)
- POST /ride/{id}/start (driver)
- POST /ride/{id}/end (driver) { distance_km, duration_min }

## Payments (MVP: Cash only, wire stubs for MM/Card)
- POST /payment/initiate { ride_id, method }
- POST /payment/webhook (gateway callback)

## Ratings
- POST /ride/{id}/rate { rating, comment }

## Admin (MVP)
- GET /admin/kyc/pending
- POST /admin/kyc/{id}/approve|reject
- GET /admin/config
- PUT /admin/config { commission_pct, min_fare, max_fare, radius_default }

---

## WebSocket Channels
- /ws/location
  - Driver sends: { type: 'driver_location', driver_id, lat, lng, accuracy }
  - Rider receives: { type: 'nearby', drivers: [{id, lat, lng}] }
- /ws/ride/{id}
  - Events: requested, offered, accepted, enroute, started, ended, paid, canceled

---

## Response Shapes (selected)

Ride:
{
  id, status: 'requested'|'offered'|'accepted'|'started'|'ended'|'canceled',
  rider: { id, name, rating },
  driver?: { id, name, rating, vehicle: { make, model, plate } },
  pickup: { lat, lng }, dest?: { lat, lng },
  pricing: {
    per_km, per_min, min_fare,
    estimate?: { distance_km, duration_min, driver_rate, platform_fees, total },
    final?:   { distance_km, duration_min, driver_rate, platform_fees, total }
  },
  payment: { method, status: 'pending'|'authorized'|'captured'|'cash' },
  created_at, updated_at
}

Nearby Drivers:
{
  drivers: [ { id, lat, lng, distance_m, rating } ],
  radius_used_m
}

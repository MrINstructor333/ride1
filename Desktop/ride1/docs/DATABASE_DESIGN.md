# Ride App MVP – Database Design (PostgreSQL + PostGIS)

Enable PostGIS extension.

## Tables
- users
  - id (pk), phone (unique), role ('rider'|'driver'|'admin'), name, rating_avg, rating_count, created_at
- auth_otps
  - id, phone, otp_hash, expires_at, used
- drivers
  - user_id (fk), status ('pending'|'approved'|'rejected'), kyc_status, online (bool), per_km, per_min, min_fare
- vehicles
  - id, driver_id (fk), make, model, plate, color, year, images[]
- driver_locations
  - driver_id (pk, fk), geom geography(Point,4326), accuracy_m, heading, speed, updated_at
  - index: GIST(geom)
- riders
  - user_id (fk)
- rides
  - id, rider_id, driver_id?, status, pickup geography(Point,4326), dest geography(Point,4326) NULL,
    payment_method, pricing_json, offer_expires_at, created_at, updated_at
  - index: GIST(pickup)
- ride_events
  - id, ride_id, type, payload_json, created_at
- ratings
  - id, ride_id, rater_id, ratee_id, rating int, comment text, created_at
- admin_configs
  - id=1, commission_pct, min_fare, max_fare, default_radius_m, gps_accuracy_max_m
- payments
  - id, ride_id, method, gateway, ext_ref, status, amount, payload_json, created_at, updated_at

## Key Queries
- Nearby Drivers (50 m):
  SELECT d.driver_id, ST_Distance(d.geom, ST_MakePoint(:lng,:lat)::geography) AS dist
  FROM driver_locations d
  JOIN drivers dr ON dr.user_id = d.driver_id AND dr.online = TRUE AND dr.status='approved'
  WHERE ST_DWithin(d.geom, ST_MakePoint(:lng,:lat)::geography, :radius_m)
  ORDER BY dist ASC
  LIMIT 20;

- Match Cascade: fetch top N; push offer to nearest; on timeout/decline, move next.

## Constraints & Rules
- Enforce min/max pricing via CHECK or app logic.
- driver_locations.updated_at for stale detection (>15s → considered offline for map).
- rides: status transitions via constraint/trigger or app-level validation.

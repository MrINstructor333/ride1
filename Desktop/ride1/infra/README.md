# Infra

Docker services for local dev:

1) PostGIS + Redis

Create `docker-compose.yml` with:

```
version: '3.9'
services:
  db:
    image: postgis/postgis:16-3.4
    environment:
      POSTGRES_DB: ride
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: kiburuta1
    ports:
      - '5432:5432'
    volumes:
      - pgdata:/var/lib/postgresql/data
  redis:
    image: redis:7-alpine
    ports:
      - '6379:6379'
volumes:
  pgdata:
```

Then run `docker compose up -d` and set env vars from `backend/.env.example`.

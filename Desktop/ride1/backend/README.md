# Backend (Django + DRF + Channels)

Quick start (dev):

1. Create venv and install deps
   - python -m venv .venv
   - .venv\Scripts\activate
   - pip install -r backend/requirements.txt

2. Run Django
   - cd backend
   - python manage.py migrate
   - python manage.py runserver 8000

3. Test
   - curl http://localhost:8000/health → {"status":"ok"}

WebSocket echo: ws://localhost:8000/ws/echo

For Postgres+Redis locally: see infra/docker-compose.yml

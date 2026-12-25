# The live server. `docker compose up -d` in the folder above uses it.
FROM python:3.13-slim

ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 PYTHONUTF8=1
WORKDIR /srv

COPY requirements.txt requirements-live.txt ./
RUN pip install --no-cache-dir -r requirements-live.txt

COPY . .
# Collected while building, with throw-away settings: nothing secret is baked in.
# The code is compiled now, so that a small host wakes up faster.
RUN SECRET_KEY=build DATABASE_URL=postgres://none/none python manage.py collectstatic --noinput \
 && useradd --system --uid 10001 play \
 && mkdir -p .data/media && chown -R play .data \
 && python -m compileall -q -x '/tests/' .
USER play

EXPOSE 8000
CMD ["uvicorn", "config.asgi:application", "--host", "0.0.0.0", "--port", "8000", \
     "--workers", "2", "--proxy-headers", "--forwarded-allow-ips", "*", "--ws-ping-interval", "30"]

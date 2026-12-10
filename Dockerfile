FROM python:3.11-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Pull in Debian security fixes released after the base image was published.
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && rm -rf /var/lib/apt/lists/*

# Unprivileged user the app runs as (fixed UID so volume ownership is stable).
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app

WORKDIR /app

# requirements.txt is a pinned lock file with hashes (generated from requirements.in).
# pip/setuptools/wheel are only needed to install packages, not to run the app,
# and carry their own advisories, so they are removed afterwards.
COPY requirements.txt .
RUN pip install --upgrade "pip>=26.2" \
 && pip install --require-hashes -r requirements.txt \
 && pip uninstall -y setuptools wheel \
 && python -m pip uninstall -y pip

# Code stays owned by root (read-only for the app user); only the data and
# upload directories are writable.
COPY . .
RUN mkdir -p /data /app/uploads \
 && chown -R app:app /data /app/uploads

USER app

EXPOSE 8077

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8077/healthz', timeout=4)"]

CMD ["uvicorn", "server:app", \
     "--host", "0.0.0.0", \
     "--port", "8077", \
     "--root-path", "/toolkit-assistant", \
     "--proxy-headers", \
     "--forwarded-allow-ips=*"]

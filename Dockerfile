# 1. The web app
FROM debian:bookworm-slim AS web
RUN apt-get update && apt-get install -y --no-install-recommends git curl unzip xz-utils ca-certificates \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch 3.47.5 https://github.com/flutter/flutter.git /flutter
ENV PATH="/flutter/bin:${PATH}"
RUN flutter config --no-analytics && flutter precache --web
WORKDIR /src
COPY ngo_dashboard/pubspec.yaml ngo_dashboard/pubspec.lock ./
RUN flutter pub get
COPY ngo_dashboard/ ./
RUN flutter build web --no-web-resources-cdn --no-wasm-dry-run

# 2. The server
FROM python:3.13-slim
WORKDIR /srv
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app/ app/
COPY reference_data/ reference_data/
COPY uploads/ uploads/
COPY --from=web /src/build/web ngo_dashboard/build/web
ENV DATA_DIR=/data UPLOAD_DIR=/data/files APK_PATH=/data/syntropy.apk PYTHONUNBUFFERED=1
RUN useradd --uid 10001 syntropy && mkdir /data && chown syntropy /data
USER syntropy
VOLUME /data
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
    CMD python -c "import urllib.request as u; u.urlopen('http://127.0.0.1:8000/health', timeout=4)"
# One worker: sign-in limits and duplicate checks are kept in memory.
# Only Caddy can reach this port (see compose.yaml), so its forwarded addresses can be trusted.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--forwarded-allow-ips", "*", "--no-server-header"]

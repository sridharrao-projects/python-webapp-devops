# Stage 1: build the versioned wheel from source
FROM python:3.13-slim AS build
WORKDIR /src
RUN pip install --no-cache-dir build==1.6.1
COPY pyproject.toml README.md LICENSE ./
COPY banking_system ./banking_system
COPY accounts ./accounts
COPY core ./core
COPY transactions ./transactions
RUN python -m build --wheel --outdir /dist

# Stage 2: runtime image
FROM python:3.13-slim

ARG APP_VERSION=local
ARG GIT_SHA=unknown
LABEL org.opencontainers.image.title="banking-web" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${GIT_SHA}" \
      org.opencontainers.image.source="https://github.com/saadmk11/banking-system"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    DJANGO_SETTINGS_MODULE=banking_system.settings \
    DJANGO_STATIC_ROOT=/app/staticfiles \
    GIT_SHA=${GIT_SHA}

RUN useradd --create-home --uid 1000 app \
    && mkdir -p /app/staticfiles \
    && chown -R app:app /app
WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY --from=build /dist/*.whl /tmp/
RUN pip install --no-deps /tmp/*.whl && rm -f /tmp/*.whl

COPY docker/gunicorn.conf.py docker/entrypoint.sh ./
RUN chmod +x entrypoint.sh

USER app
EXPOSE 8000

ENTRYPOINT ["./entrypoint.sh"]
CMD ["web"]

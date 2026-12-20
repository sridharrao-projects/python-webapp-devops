FROM nginx:1.27-alpine

ARG APP_VERSION=local
ARG GIT_SHA=unknown
LABEL org.opencontainers.image.title="banking-nginx" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${GIT_SHA}"

COPY default.conf /etc/nginx/conf.d/default.conf

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1/nginx-health || exit 1

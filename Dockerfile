# syntax=docker/dockerfile:1

# Stage 1: Build Flutter Web release bundle
FROM ghcr.io/cirruslabs/flutter:stable AS build

ARG USE_MOCK_API=true
ARG API_BASE_URL=http://localhost:3000/api/v1

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release \
    --dart-define=USE_MOCK_API=${USE_MOCK_API} \
    --dart-define=API_BASE_URL=${API_BASE_URL}

# Stage 2: Serve static SPA via hardened Nginx
FROM nginx:1.27-alpine AS runtime

COPY nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -qO- http://127.0.0.1/healthz >/dev/null || exit 1

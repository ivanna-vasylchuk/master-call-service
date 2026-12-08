# Мобільний застосунок [Flutter, Dart] — web-збірка для демонстрації за посиланням
FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app
COPY . .
RUN flutter create --platforms=web --project-name master_service_app . && flutter pub get
ARG API_URL
RUN flutter build web --release --dart-define=API_URL=$API_URL

FROM nginx:alpine
COPY --from=build /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/templates/default.conf.template
ENV PORT=80
EXPOSE 80

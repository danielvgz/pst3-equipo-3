# syntax=docker/dockerfile:1
FROM node:22-alpine AS assets
WORKDIR /src
COPY package*.json ./
RUN if [ -f package-lock.json ]; then npm ci; else npm install; fi
COPY vite.config.js ./
COPY resources ./resources
RUN npm run build

FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --prefer-dist --no-interaction --no-progress --no-scripts --optimize-autoloader

FROM composer:2 AS vendor-dev
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --prefer-dist --no-interaction --no-progress --no-scripts --optimize-autoloader

FROM php:8.4-fpm-alpine AS app
RUN apk add --no-cache nginx supervisor icu-dev libpq-dev libzip-dev oniguruma-dev sqlite-libs libxml2 $PHPIZE_DEPS \
    && apk add --no-cache --virtual .php-build-deps libxml2-dev sqlite-dev \
    && docker-php-ext-install -j"$(nproc)" bcmath dom intl mbstring opcache pcntl pdo_pgsql pdo_sqlite xml xmlwriter \
    && apk del .php-build-deps $PHPIZE_DEPS \
    && mkdir -p /run/nginx /var/log/supervisor /var/www/html/storage/framework/cache /var/www/html/storage/framework/sessions /var/www/html/storage/framework/views /var/www/html/storage/logs /var/www/html/bootstrap/cache
WORKDIR /var/www/html
COPY . .
COPY --from=vendor /app/vendor ./vendor
COPY --from=assets /src/public/build ./public/build
COPY docker/php/entrypoint.sh /usr/local/bin/app-entrypoint
COPY docker/nginx/default.conf /etc/nginx/http.d/default.conf
COPY docker/supervisord.conf /etc/supervisord.conf
RUN rm -f bootstrap/cache/*.php \
    && php artisan package:discover --ansi \
    && chmod +x /usr/local/bin/app-entrypoint \
    && chown -R www-data:www-data storage bootstrap/cache
ENV APP_ENV=production
EXPOSE 9000 80
ENTRYPOINT ["app-entrypoint"]
CMD ["php-fpm", "-F"]

FROM app AS web
CMD ["nginx", "-g", "daemon off;"]

FROM app AS migrate
CMD ["php", "artisan", "migrate", "--force"]

FROM app AS queue
CMD ["php", "artisan", "queue:work", "database", "--sleep=3", "--tries=3", "--timeout=90"]

FROM app AS test
COPY --from=vendor-dev /app/vendor ./vendor
RUN rm -f bootstrap/cache/packages.php bootstrap/cache/services.php \
    && php artisan package:discover --ansi
ENV APP_ENV=testing
CMD ["php", "artisan", "test", "--compact"]

FROM test AS dev
ENV APP_ENV=local

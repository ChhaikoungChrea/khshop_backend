FROM php:8.2-fpm

RUN apt-get update && apt-get install -y \
    git \
    curl \
    unzip \
    nginx \
    libpq-dev \
    libzip-dev \
    && docker-php-ext-install \
    pdo_pgsql \
    pgsql \
    bcmath \
    zip \
    opcache \
    && rm -rf /var/lib/apt/lists/*

RUN PG_CONFIG_VERSION="$(pg_config --version | grep -oE '[0-9]+' | head -1)" \
    && echo "libpq/pg_config major version: ${PG_CONFIG_VERSION}" \
    && if [ "${PG_CONFIG_VERSION}" -lt 14 ]; then \
         echo "ERROR: libpq ${PG_CONFIG_VERSION} < 14 — Neon requires SNI support (libpq >= 14)"; \
         exit 1; \
       fi

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www

COPY . .

RUN composer install \
    --no-dev \
    --no-interaction \
    --prefer-dist \
    --optimize-autoloader

# Copy Nginx site config (remove default site to avoid port/conf conflicts)
RUN rm -f /etc/nginx/sites-enabled/default /etc/nginx/conf.d/default.conf
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Allow www-data to run nginx and write to Laravel + Nginx runtime folders
RUN chmod +x ./start.sh \
    && chown -R www-data:www-data \
       /var/www/storage \
       /var/www/bootstrap/cache \
       /var/lib/nginx \
       /var/log/nginx \
       /run

USER www-data

EXPOSE 10000

CMD ["./start.sh"]

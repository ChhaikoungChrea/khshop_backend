# PHP 8.2-FPM as required; Debian 13 (trixie) base ships libpq 17.x (>= 14),
# which includes the SNI support Neon needs for routing connections.
FROM php:8.2-fpm

# Install system dependencies and compile PostgreSQL + supporting extensions.
# - libpq-dev: PostgreSQL client library/headers (pulls libpq5 >= 14 → Neon SNI OK)
# - pdo_pgsql/pgsql: PHP drivers used by Laravel's pgsql connection
# - libzip-dev: required to build the zip extension (Composer/dist packages)
RUN apt-get update && apt-get install -y \
    git \
    curl \
    unzip \
    libpq-dev \
    libzip-dev \
    && docker-php-ext-install \
    pdo_pgsql \
    pgsql \
    bcmath \
    zip \
    opcache \
    && rm -rf /var/lib/apt/lists/*

# Fail the build early if libpq is too old for Neon SNI (requires Postgres >= 14).
RUN PG_CONFIG_VERSION="$(pg_config --version | grep -oE '[0-9]+' | head -1)" \
    && echo "libpq/pg_config major version: ${PG_CONFIG_VERSION}" \
    && if [ "${PG_CONFIG_VERSION}" -lt 14 ]; then \
         echo "ERROR: libpq ${PG_CONFIG_VERSION} < 14 — Neon requires SNI support (libpq >= 14)"; \
         exit 1; \
       fi

# Install Composer (official image binary; not application code).
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Set working directory
WORKDIR /var/www

# Copy Laravel source code.
# .env / vendor / etc. are excluded by .dockerignore so secrets never enter the image.
COPY . .

# Install PHP dependencies from composer.lock (reproducible, no-dev for runtime image).
RUN composer install \
    --no-dev \
    --no-interaction \
    --prefer-dist \
    --optimize-autoloader

# Set permissions on directories PHP must write at runtime.
RUN chown -R www-data:www-data \
    storage \
    bootstrap/cache

# Run PHP-FPM workers as www-data (least privilege).
USER www-data

# Expose PHP-FPM port
EXPOSE 9000

# Start PHP-FPM
CMD ["php-fpm"]

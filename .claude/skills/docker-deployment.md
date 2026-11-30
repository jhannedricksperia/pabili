---
name: docker-deployment
description: Docker deployment patterns - multi-stage builds, docker-compose, Kubernetes manifests, health checks, and production optimization
---

# Docker Deployment Skill

## Purpose
Complete Docker deployment implementation - multi-stage builds, docker-compose for development/production, Kubernetes manifests, health checks, security hardening, and production optimization.

## Multi-Stage Dockerfile

### Production Dockerfile
```dockerfile
# Dockerfile
# ============================================
# Stage 1: Base - Common dependencies
# ============================================
FROM php:8.2-fpm-alpine AS base

# Install system dependencies
RUN apk add --no-cache \
    nginx \
    supervisor \
    libpng-dev \
    libzip-dev \
    icu-dev \
    oniguruma-dev \
    postgresql-dev \
    linux-headers \
    $PHPIZE_DEPS \
    && docker-php-ext-install \
    pdo_mysql \
    pdo_pgsql \
    zip \
    intl \
    mbstring \
    bcmath \
    gd \
    opcache \
    pcntl \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && pecl install xdebug-3.3.0 \
    && docker-php-ext-enable xdebug

# Install Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Create non-root user
RUN addgroup -g 1000 -S appgroup && \
    adduser -u 1000 -S appuser -G appgroup

# ============================================
# Stage 2: Dependencies - Install PHP deps
# ============================================
FROM base AS dependencies

WORKDIR /var/www/html

# Copy composer files first for caching
COPY composer.json composer.lock ./

# Install PHP dependencies (production only)
RUN composer install \
    --no-dev \
    --no-interaction \
    --no-progress \
    --prefer-dist \
    --optimize-autoloader \
    --no-scripts \
    && composer clear-cache

# ============================================
# Stage 3: Build - Compile assets, run scripts
# ============================================
FROM dependencies AS build

# Copy source code
COPY . .

# Run composer scripts (optimize, etc.)
RUN composer run-script post-autoload-dump

# Build frontend assets (if using Vite/Webpack)
# RUN npm ci && npm run build

# Set permissions
RUN chown -R appuser:appgroup /var/www/html \
    && chmod -R 755 /var/www/html/storage /var/www/html/bootstrap/cache

# ============================================
# Stage 4: Production - Final image
# ============================================
FROM base AS production

WORKDIR /var/www/html

# Copy built application
COPY --from=build --chown=appuser:appgroup /var/www/html /var/www/html

# Copy configuration
COPY --chown=appuser:appgroup docker/production/supervisord.conf /etc/supervisor/conf.d/supervisord.conf
COPY --chown=appuser:appgroup docker/production/nginx.conf /etc/nginx/nginx.conf
COPY --chown=appuser:appgroup docker/production/php.ini /usr/local/etc/php/conf.d/99-custom.ini
COPY --chown=appuser:appgroup docker/production/php-fpm.conf /usr/local/etc/php-fpm.d/zz-custom.conf

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 \
    CMD curl -f http://localhost/health || exit 1

# Switch to non-root user
USER appuser

EXPOSE 8000

CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]
```

### Development Dockerfile
```dockerfile
# Dockerfile.dev
FROM php:8.2-fpm-alpine

# Install dev dependencies
RUN apk add --no-cache \
    nginx \
    supervisor \
    libpng-dev \
    libzip-dev \
    icu-dev \
    oniguruma-dev \
    postgresql-dev \
    $PHPIZE_DEPS \
    git \
    vim \
    curl \
    && docker-php-ext-install \
    pdo_mysql \
    pdo_pgsql \
    zip \
    intl \
    mbstring \
    bcmath \
    gd \
    opcache \
    pcntl \
    && pecl install redis xdebug-3.3.0 \
    && docker-php-ext-enable redis xdebug

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

RUN addgroup -g 1000 -S appgroup && \
    adduser -u 1000 -S appuser -G appgroup

WORKDIR /var/www/html

# Xdebug config
COPY docker/development/xdebug.ini /usr/local/etc/php/conf.d/xdebug.ini

# Nginx & Supervisor config
COPY docker/development/nginx.conf /etc/nginx/nginx.conf
COPY docker/development/supervisord.conf /etc/supervisor/conf.d/supervisord.conf

USER appuser

EXPOSE 8000

CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]
```

## Configuration Files

### Supervisor Configuration
```ini
# docker/production/supervisord.conf
[supervisord]
nodaemon=true
logfile=/var/log/supervisord.log
logfile_maxbytes=50MB
logfile_backups=10
pidfile=/var/run/supervisord.pid

[program:php-fpm]
command=php-fpm -F
autostart=true
autorestart=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
user=appuser

[program:nginx]
command=nginx -g "daemon off;"
autostart=true
autorestart=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0

[program:horizon]
command=php artisan horizon
autostart=true
autorestart=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
user=appuser
environment=APP_ENV=production

[program:reverb]
command=php artisan reverb:start --host=0.0.0.0 --port=8080
autostart=true
autorestart=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
user=appuser
```

### Nginx Configuration
```nginx
# docker/production/nginx.conf
user appuser;
worker_processes auto;
pid /var/run/nginx.pid;
error_log /var/log/nginx/error.log warn;

events {
    worker_connections 1024;
    use epoll;
    multi_accept on;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    # Logging
    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for" '
                    'rt=$request_time uct="$upstream_connect_time" '
                    'uht="$upstream_header_time" urt="$upstream_response_time"';
    
    access_log /var/log/nginx/access.log main;
    error_log /var/log/nginx/error.log warn;

    # Performance
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;
    client_max_body_size 10M;

    # Gzip
    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_types text/plain text/css text/xml text/javascript application/javascript application/xml+rss application/json;

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Content-Security-Policy "default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data:; connect-src 'self' wss: https:;" always;

    # Upstream
    upstream php_backend {
        server 127.0.0.1:9000;
        keepalive 32;
    }

    server {
        listen 8000;
        server_name localhost;
        root /var/www/html/public;
        index index.php index.html;

        # Static files caching
        location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2|ttf|eot)$ {
            expires 1y;
            add_header Cache-Control "public, immutable";
            access_log off;
        }

        # Main location
        location / {
            try_files $uri $uri/ /index.php?$query_string;
        }

        # PHP handling
        location ~ \.php$ {
            fastcgi_pass php_backend;
            fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
            include fastcgi_params;
            fastcgi_intercept_errors on;
            fastcgi_buffer_size 128k;
            fastcgi_buffers 256 16k;
            fastcgi_busy_buffers_size 256k;
            fastcgi_temp_file_write_size 256k;
            fastcgi_read_timeout 300;
        }

        # Health check
        location /health {
            access_log off;
            return 200 "healthy\n";
            add_header Content-Type text/plain;
        }

        # Deny sensitive files
        location ~ /\.(env|git|htaccess) {
            deny all;
        }
    }
}
```

### PHP Configuration
```ini
# docker/production/php.ini
memory_limit = 256M
max_execution_time = 60
max_input_time = 60
post_max_size = 10M
upload_max_filesize = 10M

; OPCache
opcache.enable = 1
opcache.enable_cli = 1
opcache.memory_consumption = 256
opcache.interned_strings_buffer = 16
opcache.max_accelerated_files = 20000
opcache.revalidate_freq = 0
opcache.validate_timestamps = 0
opcache.save_comments = 1
opcache.fast_shutdown = 1
opcache.jit = tracing
opcache.jit_buffer_size = 128M

; Error handling
display_errors = Off
display_startup_errors = Off
log_errors = On
error_log = /var/log/php_errors.log
error_reporting = E_ALL & ~E_DEPRECATED & ~E_STRICT

; Session
session.save_handler = redis
session.save_path = "tcp://redis:6379?auth=your_redis_password"
session.gc_maxlifetime = 7200
session.cookie_secure = 1
session.cookie_httponly = 1
session.cookie_samesite = "Lax"

; Security
expose_php = Off
allow_url_fopen = Off
allow_url_include = Off
```

### PHP-FPM Configuration
```ini
# docker/production/php-fpm.conf
[www]
user = appuser
group = appgroup
listen = 9000
listen.owner = appuser
listen.group = appgroup
listen.mode = 0660

pm = dynamic
pm.max_children = 50
pm.start_servers = 10
pm.min_spare_servers = 5
pm.max_spare_servers = 20
pm.max_requests = 500
pm.status_path = /fpm-status

request_terminate_timeout = 60s
request_slowlog_timeout = 10s
slowlog = /var/log/php-fpm-slow.log

php_admin_value[error_log] = /var/log/php-fpm-error.log
php_admin_flag[log_errors] = on

env[APP_ENV] = production
env[DATABASE_URL] = $DATABASE_URL
env[REDIS_URL] = $REDIS_URL
```

## Docker Compose

### Development
```yaml
# docker-compose.yml
version: '3.8'

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile.dev
    container_name: pabili-app
    ports:
      - "8000:8000"
    volumes:
      - .:/var/www/html
      - ./docker/development/supervisord.conf:/etc/supervisor/conf.d/supervisord.conf
      - ./docker/development/nginx.conf:/etc/nginx/nginx.conf
    environment:
      - APP_ENV=local
      - APP_DEBUG=true
      - DB_HOST=db
      - DB_PORT=3306
      - DB_DATABASE=pabili
      - DB_USERNAME=pabili
      - DB_PASSWORD=secret
      - REDIS_HOST=redis
      - REDIS_PORT=6379
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    networks:
      - pabili-network

  db:
    image: mysql:8.0
    container_name: pabili-db
    ports:
      - "3306:3306"
    environment:
      - MYSQL_DATABASE=pabili
      - MYSQL_USER=pabili
      - MYSQL_PASSWORD=secret
      - MYSQL_ROOT_PASSWORD=rootsecret
    volumes:
      - db-data:/var/lib/mysql
      - ./docker/mysql/init.sql:/docker-entrypoint-initdb.d/init.sql
    healthcheck:
      test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - pabili-network

  redis:
    image: redis:7-alpine
    container_name: pabili-redis
    ports:
      - "6379:6379"
    command: redis-server --appendonly yes --requirepass secret
    volumes:
      - redis-data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - pabili-network

  mailpit:
    image: axllent/mailpit
    container_name: pabili-mailpit
    ports:
      - "1025:1025"
      - "8025:8025"
    networks:
      - pabili-network

  horizon:
    build:
      context: .
      dockerfile: Dockerfile.dev
    container_name: pabili-horizon
    command: php artisan horizon
    volumes:
      - .:/var/www/html
    environment:
      - APP_ENV=local
      - DB_HOST=db
      - REDIS_HOST=redis
    depends_on:
      - redis
    networks:
      - pabili-network

  scheduler:
    build:
      context: .
      dockerfile: Dockerfile.dev
    container_name: pabili-scheduler
    command: php artisan schedule:work
    volumes:
      - .:/var/www/html
    environment:
      - APP_ENV=local
    networks:
      - pabili-network

volumes:
  db-data:
  redis-data:

networks:
  pabili-network:
    driver: bridge
```

### Production
```yaml
# docker-compose.prod.yml
version: '3.8'

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
      target: production
    image: pabili-pos:latest
    container_name: pabili-app
    ports:
      - "8000:8000"
    environment:
      - APP_ENV=production
      - APP_DEBUG=false
      - APP_URL=https://pos.example.com
      - DB_HOST=db
      - DB_PORT=3306
      - DB_DATABASE=pabili
      - DB_USERNAME=${DB_USERNAME}
      - DB_PASSWORD=${DB_PASSWORD}
      - REDIS_HOST=redis
      - REDIS_PORT=6379
      - REDIS_PASSWORD=${REDIS_PASSWORD}
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '1'
          memory: 1G
      restart_policy:
        condition: on-failure
        delay: 5s
        max_attempts: 3
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    networks:
      - pabili-network
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"

  db:
    image: mysql:8.0
    container_name: pabili-db
    environment:
      - MYSQL_DATABASE=pabili
      - MYSQL_USER=${DB_USERNAME}
      - MYSQL_PASSWORD=${DB_PASSWORD}
      - MYSQL_ROOT_PASSWORD=${DB_ROOT_PASSWORD}
    volumes:
      - db-data:/var/lib/mysql
    command: >
      --innodb-buffer-pool-size=1G
      --max-connections=200
      --innodb-log-file-size=256M
    healthcheck:
      test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
      interval: 30s
      timeout: 10s
      retries: 3
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
    networks:
      - pabili-network
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"

  redis:
    image: redis:7-alpine
    container_name: pabili-redis
    command: redis-server --appendonly yes --requirepass ${REDIS_PASSWORD} --maxmemory 512mb --maxmemory-policy allkeys-lru
    volumes:
      - redis-data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "-a", "${REDIS_PASSWORD}", "ping"]
      interval: 30s
      timeout: 10s
      retries: 3
    deploy:
      resources:
        limits:
          memory: 1G
    networks:
      - pabili-network

  nginx-proxy:
    image: nginx:alpine
    container_name: pabili-nginx-proxy
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./docker/production/nginx-proxy.conf:/etc/nginx/nginx.conf:ro
      - ./ssl:/etc/nginx/ssl:ro
      - certbot-www:/var/www/certbot
      - certbot-etc:/etc/letsencrypt
    depends_on:
      - app
    networks:
      - pabili-network

  certbot:
    image: certbot/certbot
    container_name: pabili-certbot
    volumes:
      - certbot-www:/var/www/certbot
      - certbot-etc:/etc/letsencrypt
    entrypoint: "/bin/sh -c 'trap exit TERM; while :; do certbot renew; sleep 12h & wait $${!}; done'"

volumes:
  db-data:
  redis-data:
  certbot-www:
  certbot-etc:

networks:
  pabili-network:
    driver: bridge
```

## Kubernetes Manifests

### Namespace & ConfigMap
```yaml
# k8s/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: pabili
  labels:
    name: pabili
    environment: production
```

```yaml
# k8s/configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: pabili-config
  namespace: pabili
data:
  APP_ENV: "production"
  APP_DEBUG: "false"
  LOG_CHANNEL: "stderr"
  LOG_LEVEL: "info"
  CACHE_DRIVER: "redis"
  SESSION_DRIVER: "redis"
  QUEUE_CONNECTION: "redis"
  REDIS_HOST: "redis-master"
  REDIS_PORT: "6379"
  DB_HOST: "mysql"
  DB_PORT: "3306"
  DB_DATABASE: "pabili"
```

### Secrets
```yaml
# k8s/secrets.yaml
apiVersion: v1
kind: Secret
metadata:
  name: pabili-secrets
  namespace: pabili
type: Opaque
stringData:
  APP_KEY: "base64:YOUR_APP_KEY"
  DB_USERNAME: "pabili"
  DB_PASSWORD: "CHANGE_ME"
  DB_ROOT_PASSWORD: "CHANGE_ME"
  REDIS_PASSWORD: "CHANGE_ME"
  JWT_SECRET: "CHANGE_ME"
```

### Deployment
```yaml
# k8s/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: pabili-app
  namespace: pabili
  labels:
    app: pabili
    tier: frontend
spec:
  replicas: 3
  selector:
    matchLabels:
      app: pabili
      tier: frontend
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  template:
    metadata:
      labels:
        app: pabili
        tier: frontend
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "8000"
        prometheus.io/path: "/metrics"
    spec:
      securityContext:
        runAsUser: 1000
        runAsGroup: 1000
        fsGroup: 1000
      containers:
        - name: app
          image: pabili-pos:latest
          imagePullPolicy: Always
          ports:
            - containerPort: 8000
              name: http
          envFrom:
            - configMapRef:
                name: pabili-config
            - secretRef:
                name: pabili-secrets
          resources:
            requests:
              cpu: "500m"
              memory: "512Mi"
            limits:
              cpu: "1000m"
              memory: "1Gi"
          livenessProbe:
            httpGet:
              path: /health
              port: 8000
            initialDelaySeconds: 30
            periodSeconds: 30
            timeoutSeconds: 10
            failureThreshold: 3
          readinessProbe:
            httpGet:
              path: /health
              port: 8000
            initialDelaySeconds: 10
            periodSeconds: 10
            timeoutSeconds: 5
            failureThreshold: 3
          volumeMounts:
            - name: storage
              mountPath: /var/www/html/storage
            - name: bootstrap-cache
              mountPath: /var/www/html/bootstrap/cache
      volumes:
        - name: storage
          emptyDir: {}
        - name: bootstrap-cache
          emptyDir: {}
```

### Service
```yaml
# k8s/service.yaml
apiVersion: v1
kind: Service
metadata:
  name: pabili-app
  namespace: pabili
  labels:
    app: pabili
spec:
  type: ClusterIP
  ports:
    - port: 80
      targetPort: 8000
      protocol: TCP
      name: http
  selector:
    app: pabili
    tier: frontend
```

### Ingress
```yaml
# k8s/ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: pabili-ingress
  namespace: pabili
  annotations:
    kubernetes.io/ingress.class: nginx
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/rate-limit: "100"
    nginx.ingress.kubernetes.io/rate-limit-window: "1s"
    nginx.ingress.kubernetes.io/proxy-body-size: "10m"
    nginx.ingress.kubernetes.io/proxy-read-timeout: "300"
    nginx.ingress.kubernetes.io/proxy-send-timeout: "300"
spec:
  tls:
    - hosts:
        - pos.example.com
      secretName: pabili-tls
  rules:
    - host: pos.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: pabili-app
                port:
                  number: 80
```

### Horizontal Pod Autoscaler
```yaml
# k8s/hpa.yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: pabili-hpa
  namespace: pabili
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: pabili-app
  minReplicas: 3
  maxReplicas: 20
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70
    - type: Resource
      resource:
        name: memory
        target:
          type: Utilization
          averageUtilization: 80
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
        - type: Percent
          value: 10
          periodSeconds: 60
    scaleUp:
      stabilizationWindowSeconds: 0
      policies:
        - type: Percent
          value: 100
          periodSeconds: 15
        - type: Pods
          value: 4
          periodSeconds: 15
      selectPolicy: Max
```

## Build & Deploy Scripts

### Build Script
```bash
#!/bin/bash
# scripts/docker-build.sh

set -e

IMAGE_NAME="pabili-pos"
TAG="${1:-latest}"
REGISTRY="${2:-}"

echo "Building $IMAGE_NAME:$TAG"

# Build multi-platform
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --target production \
  -t $IMAGE_NAME:$TAG \
  -t $IMAGE_NAME:$(git rev-parse --short HEAD) \
  --push \
  .

if [ -n "$REGISTRY" ]; then
  docker tag $IMAGE_NAME:$TAG $REGISTRY/$IMAGE_NAME:$TAG
  docker tag $IMAGE_NAME:$(git rev-parse --short HEAD) $REGISTRY/$IMAGE_NAME:$(git rev-parse --short HEAD)
  docker push $REGISTRY/$IMAGE_NAME:$TAG
  docker push $REGISTRY/$IMAGE_NAME:$(git rev-parse --short HEAD)
fi

echo "Build complete!"
```

### Deploy Script
```bash
#!/bin/bash
# scripts/deploy.sh

set -e

ENVIRONMENT="${1:-staging}"
NAMESPACE="pabili"

echo "Deploying to $ENVIRONMENT..."

# Update image tag in deployment
kubectl set image deployment/pabili-app \
  app=$REGISTRY/pabili-pos:$VERSION \
  -n $NAMESPACE

# Wait for rollout
kubectl rollout status deployment/pabili-app -n $NAMESPACE --timeout=300s

# Verify health
kubectl get pods -n $NAMESPACE -l app=pabili

echo "Deployment complete!"
```

## Security Hardening

### Docker Security Scan
```yaml
# .github/workflows/docker-security.yml
name: Docker Security

on:
  push:
    branches: [main]
  schedule:
    - cron: '0 2 * * *'

jobs:
  scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Build Image
        run: docker build -t pabili-pos:${{ github.sha }} .
      
      - name: Run Trivy
        uses: aquasecurity/trivy-action@master
        with:
          image-ref: 'pabili-pos:${{ github.sha }}'
          format: 'sarif'
          output: 'trivy-results.sarif'
          severity: 'CRITICAL,HIGH'
      
      - name: Upload Results
        uses: github/codeql-action/upload-sarif@v2
        with:
          sarif_file: trivy-results.sarif
      
      - name: Run Hadolint
        uses: hadolint/hadolint-action@v3
        with:
          dockerfile: Dockerfile
          failure-threshold: error
```

### Runtime Security
```dockerfile
# Security hardening in Dockerfile
# Run as non-root
USER 1000:1000

# Read-only root filesystem
# Add to docker-compose: read_only: true
# Add tmpfs for writable directories:
# tmpfs:
#   - /var/www/html/storage
#   - /var/www/html/bootstrap/cache
#   - /tmp
#   - /var/run

# Drop capabilities
# security_opt:
#   - no-new-privileges:true
# cap_drop:
#   - ALL
# cap_add:
#   - CHOWN
#   - SETGID
#   - SETUID
```

## Monitoring

### Prometheus Metrics
```php
// monitoring/PrometheusMetrics.php
use Prometheus\CollectorRegistry;
use Prometheus\Storage\InMemory;
use Prometheus\RenderTextFormat;

class PrometheusMetrics
{
    private CollectorRegistry $registry;
    
    public function __construct()
    {
        $this->registry = new CollectorRegistry(new InMemory());
        
        $this->registry->registerCounter(
            'pabili', 'http_requests_total',
            'Total HTTP requests',
            ['method', 'route', 'status']
        );
        
        $this->registry->registerHistogram(
            'pabili', 'http_request_duration_seconds',
            'HTTP request duration',
            ['method', 'route'],
            [0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10]
        );
        
        $this->registry->registerGauge(
            'pabili', 'active_sales',
            'Currently active sales'
        );
    }
    
    public function incrementRequest(string $method, string $route, int $status): void
    {
        $this->registry->getCounter('pabili_http_requests_total')
            ->inc(['method' => $method, 'route' => $route, 'status' => (string)$status]);
    }
    
    public function observeDuration(string $method, string $route, float $seconds): void
    {
        $this->registry->getHistogram('pabili_http_request_duration_seconds')
            ->observe($seconds, ['method' => $method, 'route' => $route]);
    }
    
    public function render(): string
    {
        $renderer = new RenderTextFormat();
        return $renderer->render($this->registry->getMetricFamilySamples());
    }
}
```

### Health Check Endpoint
```php
// routes/api.php
Route::get('/health', function () {
    $checks = [
        'database' => checkDatabase(),
        'redis' => checkRedis(),
        'disk_space' => checkDiskSpace(),
        'queue' => checkQueue(),
    ];
    
    $healthy = collect($checks)->every(fn($v) => $v['healthy']);
    
    return response()->json([
        'status' => $healthy ? 'healthy' : 'unhealthy',
        'checks' => $checks,
        'timestamp' => now()->toISOString(),
    ], $healthy ? 200 : 503);
});

function checkDatabase(): array {
    try {
        DB::connection()->getPdo();
        return ['healthy' => true, 'latency_ms' => 0];
    } catch (\Throwable $e) {
        return ['healthy' => false, 'error' => $e->getMessage()];
    }
}

function checkRedis(): array {
    try {
        $start = microtime(true);
        Redis::ping();
        return ['healthy' => true, 'latency_ms' => round((microtime(true) - $start) * 1000, 2)];
    } catch (\Throwable $e) {
        return ['healthy' => false, 'error' => $e->getMessage()];
    }
}
```

## Useful Commands

```bash
# Build
docker build -t pabili-pos:local .
docker buildx build --platform linux/amd64,linux/arm64 -t pabili-pos:latest --push .

# Run locally
docker-compose up -d
docker-compose -f docker-compose.prod.yml up -d

# Logs
docker-compose logs -f app
docker logs -f pabili-app

# Shell access
docker-compose exec app bash
docker exec -it pabili-app bash

# Database
docker-compose exec db mysql -u pabili -p pabili

# Deploy to Kubernetes
kubectl apply -f k8s/
kubectl set image deployment/pabili-app app=pabili-pos:v1.2.3 -n pabili
kubectl rollout status deployment/pabili-app -n pabili

# Scale
kubectl scale deployment pabili-app --replicas=10 -n pabili

# Debug
kubectl describe pod -n pabili -l app=pabili
kubectl logs -n pabili -l app=pabili --tail=100 -f
```
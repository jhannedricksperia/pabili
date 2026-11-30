---
name: ci-cd-pipelines
description: CI/CD pipeline patterns - GitHub Actions, GitLab CI, deployment strategies, testing stages, and release automation
---

# CI/CD Pipelines Skill

## Purpose
Complete CI/CD implementation - GitHub Actions workflows, deployment strategies (blue-green, canary, rolling), testing stages, release automation, and pipeline optimization.

## GitHub Actions Workflows

### Main CI Pipeline
```yaml
# .github/workflows/ci.yml
name: Continuous Integration

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]
  schedule:
    - cron: '0 2 * * 1'  # Weekly Monday

env:
  REGISTRY: ghcr.io
  IMAGE_NAME: ${{ github.repository }}

jobs:
  # ============================================
  # CODE QUALITY
  # ============================================
  code-quality:
    name: Code Quality
    runs-on: ubuntu-latest
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup PHP
        uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
          extensions: mbstring, intl, pdo_mysql, redis, bcmath
          coverage: none
      
      - name: Cache Composer
        uses: actions/cache@v3
        with:
          path: vendor
          key: composer-${{ hashFiles('composer.lock') }}
      
      - name: Install Dependencies
        run: composer install --no-progress --prefer-dist --optimize-autoloader
      
      - name: Generate IDE Helper
        run: php artisan ide-helper:generate
      
      - name: PHPStan (Static Analysis)
        run: ./vendor/bin/phpstan analyse --level=5 --error-format=github --memory-limit=512M
        continue-on-error: false
      
      - name: Psalm (Static Analysis)
        run: ./vendor/bin/psalm --no-cache --show-info=false
        continue-on-error: false
      
      - name: Laravel Pint (Code Style)
        run: ./vendor/bin/pint --test
      
      - name: Check Composer Dependencies
        run: composer audit --no-dev --format=json > composer-audit.json || true
      
      - name: Upload Composer Audit
        uses: actions/upload-artifact@v3
        with:
          name: composer-audit
          path: composer-audit.json

  # ============================================
  # UNIT TESTS
  # ============================================
  unit-tests:
    name: Unit Tests
    runs-on: ubuntu-latest
    timeout-minutes: 20
    services:
      mysql:
        image: mysql:8.0
        env:
          MYSQL_DATABASE: pabili_test
          MYSQL_USER: test
          MYSQL_PASSWORD: test
          MYSQL_ROOT_PASSWORD: root
        ports: ['3306:3306']
        options: --health-cmd="mysqladmin ping" --health-interval=10s --health-timeout=5s --health-retries=3
      redis:
        image: redis:7-alpine
        ports: ['6379:6379']
        options: --health-cmd="redis-cli ping" --health-interval=10s --health-timeout=5s --health-retries=3
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup PHP
        uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
          extensions: mbstring, intl, pdo_mysql, redis, bcmath
          coverage: xdebug
      
      - name: Cache Composer
        uses: actions/cache@v3
        with:
          path: vendor
          key: composer-${{ hashFiles('composer.lock') }}
      
      - name: Install Dependencies
        run: composer install --no-progress --prefer-dist --optimize-autoloader
      
      - name: Prepare Laravel
        run: |
          cp .env.testing .env
          php artisan key:generate
          php artisan migrate --force --seed
      
      - name: Run Unit Tests
        run: ./vendor/bin/phpunit --testsuite=Unit --coverage-clover=coverage.xml --coverage-html=coverage
      
      - name: Upload Coverage
        uses: actions/upload-artifact@v3
        with:
          name: coverage-unit
          path: coverage/
          retention-days: 7
      
      - name: Check Coverage Threshold
        run: |
          COVERAGE=$(php -r "
            \$xml = simplexml_load_file('coverage.xml');
            \$metrics = \$xml->xpath('//metrics[@type=\"project\"]')[0];
            echo round((\$metrics['coveredlines'] / \$metrics['validlines']) * 100, 1);
          ")
          echo "Coverage: \$COVERAGE%"
          if (( \$(echo "\$COVERAGE < 80" | bc -l) )); then
            echo "Coverage below 80%"
            exit 1
          fi

  # ============================================
  # INTEGRATION TESTS
  # ============================================
  integration-tests:
    name: Integration Tests
    runs-on: ubuntu-latest
    timeout-minutes: 25
    services:
      mysql:
        image: mysql:8.0
        env:
          MYSQL_DATABASE: pabili_test
          MYSQL_USER: test
          MYSQL_PASSWORD: test
          MYSQL_ROOT_PASSWORD: root
        ports: ['3306:3306']
        options: --health-cmd="mysqladmin ping" --health-interval=10s --health-timeout=5s --health-retries=3
      redis:
        image: redis:7-alpine
        ports: ['6379:6379']
        options: --health-cmd="redis-cli ping" --health-interval=10s --health-timeout=5s --health-retries=3
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup PHP
        uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
          extensions: mbstring, intl, pdo_mysql, redis, bcmath
      
      - name: Cache Composer
        uses: actions/cache@v3
        with:
          path: vendor
          key: composer-${{ hashFiles('composer.lock') }}
      
      - name: Install Dependencies
        run: composer install --no-progress --prefer-dist --optimize-autoloader
      
      - name: Prepare Laravel
        run: |
          cp .env.testing .env
          php artisan key:generate
          php artisan migrate --force --seed
      
      - name: Run Integration Tests
        run: ./vendor/bin/phpunit --testsuite=Integration
      
      - name: Run Feature Tests
        run: ./vendor/bin/phpunit --testsuite=Feature

  # ============================================
  # FRONTEND TESTS
  # ============================================
  frontend-tests:
    name: Frontend Tests
    runs-on: ubuntu-latest
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
      
      - name: Install Dependencies
        run: npm ci
      
      - name: Run Lint
        run: npm run lint
      
      - name: Run Type Check
        run: npm run type-check
      
      - name: Run Unit Tests
        run: npm run test -- --run
      
      - name: Build
        run: npm run build
      
      - name: Upload Build
        uses: actions/upload-artifact@v3
        with:
          name: frontend-build
          path: dist/
          retention-days: 1

  # ============================================
  # E2E TESTS
  # ============================================
  e2e-tests:
    name: E2E Tests
    runs-on: ubuntu-latest
    timeout-minutes: 45
    needs: [code-quality, unit-tests, integration-tests, frontend-tests]
    if: github.event_name != 'pull_request' || github.event.pull_request.draft == false
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
      
      - name: Install Dependencies
        run: npm ci
      
      - name: Install Playwright
        run: npx playwright install --with-deps chromium
      
      - name: Download Frontend Build
        uses: actions/download-artifact@v3
        with:
          name: frontend-build
          path: dist/
      
      - name: Start Application
        run: |
          docker-compose -f docker-compose.test.yml up -d
          sleep 15
      
      - name: Run Playwright Tests
        run: npx playwright test --project=chromium
        env:
          PLAYWRIGHT_BASE_URL: http://localhost:8000
      
      - name: Upload Playwright Report
        uses: actions/upload-artifact@v3
        if: always()
        with:
          name: playwright-report
          path: playwright-report/
          retention-days: 7

  # ============================================
  # SECURITY SCANS
  # ============================================
  security:
    name: Security Scans
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      
      - name: Run Trivy (Container)
        uses: aquasecurity/trivy-action@master
        with:
          scan-type: 'fs'
          format: 'sarif'
          output: 'trivy-fs.sarif'
          severity: 'CRITICAL,HIGH'
      
      - name: Run TruffleHog (Secrets)
        uses: trufflesecurity/trufflehog@main
        with:
          path: ./
          base: main
          head: HEAD
      
      - name: Upload Trivy Results
        uses: github/codeql-action/upload-sarif@v2
        if: always()
        with:
          sarif_file: trivy-fs.sarif

  # ============================================
  # DOCKER BUILD
  # ============================================
  docker-build:
    name: Docker Build & Push
    runs-on: ubuntu-latest
    needs: [code-quality, unit-tests, integration-tests, frontend-tests, security]
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    permissions:
      contents: read
      packages: write
    steps:
      - uses: actions/checkout@v4
      
      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3
      
      - name: Login to GHCR
        uses: docker/login-action@v3
        with:
          registry: ${{ env.REGISTRY }}
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}
      
      - name: Extract Metadata
        id: meta
        uses: docker/metadata-action@v5
        with:
          images: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}
          tags: |
            type=ref,event=branch
            type=sha,prefix=
            type=raw,value=latest,enable={{is_default_branch}}
      
      - name: Build and Push
        uses: docker/build-push-action@v5
        with:
          context: .
          push: true
          tags: ${{ steps.meta.outputs.tags }}
          labels: ${{ steps.meta.outputs.labels }}
          cache-from: type=gha
          cache-to: type=gha,mode=max
          platforms: linux/amd64,linux/arm64

  # ============================================
  # NOTIFY
  # ============================================
  notify:
    name: Notify
    runs-on: ubuntu-latest
    needs: [code-quality, unit-tests, integration-tests, frontend-tests, e2e-tests, security, docker-build]
    if: always()
    steps:
      - name: Check Status
        run: |
          if [[ "${{ needs.code-quality.result }}" != "success" ]] ||
             [[ "${{ needs.unit-tests.result }}" != "success" ]] ||
             [[ "${{ needs.integration-tests.result }}" != "success" ]] ||
             [[ "${{ needs.frontend-tests.result }}" != "success" ]] ||
             [[ "${{ needs.e2e-tests.result }}" != "success" ]] ||
             [[ "${{ needs.security.result }}" != "success" ]] ||
             [[ "${{ needs.docker-build.result }}" != "success" ]]; then
            exit 1
          fi
      
      - name: Send Success Notification
        if: success()
        run: |
          curl -X POST ${{ secrets.SLACK_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"text":"✅ CI Pipeline Passed: ${{ github.repository }}@${{ github.sha }}"}'
      
      - name: Send Failure Notification
        if: failure()
        run: |
          curl -X POST ${{ secrets.SLACK_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"text":"❌ CI Pipeline Failed: ${{ github.repository }}@${{ github.sha }}"}}'
```

### CD Pipeline (Continuous Deployment)
```yaml
# .github/workflows/cd.yml
name: Continuous Deployment

on:
  workflow_run:
    workflows: ["Continuous Integration"]
    types: [completed]
    branches: [main]
  workflow_dispatch:
    inputs:
      environment:
        description: 'Target environment'
        required: true
        type: choice
        options:
          - staging
          - production
      version:
        description: 'Version to deploy (tag or SHA)'
        required: false

env:
  REGISTRY: ghcr.io
  IMAGE_NAME: ${{ github.repository }}

jobs:
  # ============================================
  # DEPLOY TO STAGING
  # ============================================
  deploy-staging:
    name: Deploy to Staging
    runs-on: ubuntu-latest
    if: github.event.workflow_run.conclusion == 'success' || github.event_name == 'workflow_dispatch'
    environment: staging
    steps:
      - uses: actions/checkout@v4
      
      - name: Deploy to Staging
        run: |
          kubectl config use-context staging
          kubectl set image deployment/pabili-app \
            app=${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }} \
            -n pabili-staging
          kubectl rollout status deployment/pabili-app -n pabili-staging --timeout=300s
      
      - name: Run Smoke Tests
        run: |
          sleep 30
          curl -f https://staging.pos.example.com/health
          curl -f https://staging.pos.example.com/api/health
      
      - name: Notify Staging Deploy
        run: |
          curl -X POST ${{ secrets.SLACK_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"text":"🚀 Deployed to Staging: ${{ github.repository }}@${{ github.sha }}"}'

  # ============================================
  # DEPLOY TO PRODUCTION
  # ============================================
  deploy-production:
    name: Deploy to Production
    runs-on: ubuntu-latest
    needs: deploy-staging
    if: github.event_name == 'workflow_dispatch' && github.event.inputs.environment == 'production'
    environment: production
    steps:
      - uses: actions/checkout@v4
      
      - name: Confirm Production Deploy
        uses: trstringer/manual-approval@v1
        with:
          secret: ${{ github.token }}
          approvers: ${{ secrets.PRODUCTION_APPROVERS }}
          minimum-approvals: 2
          issue-title: "Production Deployment Approval"
          issue-body: "Deploy ${{ github.repository }}@${{ github.sha }} to production?"
      
      - name: Blue-Green Deploy
        run: |
          kubectl config use-context production
          
          # Deploy to green (inactive) environment
          kubectl apply -f k8s/production-green/
          kubectl set image deployment/pabili-app-green \
            app=${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }} \
            -n pabili-production
          kubectl rollout status deployment/pabili-app-green -n pabili-production --timeout=300s
          
          # Run smoke tests on green
          sleep 30
          curl -f https://green.pos.example.com/health
          
          # Switch traffic to green
          kubectl patch service pabili-app -n pabili-production \
            -p '{"spec":{"selector":{"version":"green"}}}'
          
          # Verify production
          sleep 10
          curl -f https://pos.example.com/health
          
          # Mark green as active, blue as inactive
          kubectl label deployment pabili-app-green version=active -n pabili-production --overwrite
          kubectl label deployment pabili-app-blue version=inactive -n pabili-production --overwrite
      
      - name: Create Release
        uses: softprops/action-gh-release@v1
        with:
          tag_name: v${{ github.run_number }}
          name: Release v${{ github.run_number }}
          body: |
            Automated release from commit ${{ github.sha }}
            
            **Changes:**
            ${{ github.event.head_commit.message }}
          draft: false
          prerelease: false
      
      - name: Notify Production Deploy
        run: |
          curl -X POST ${{ secrets.SLACK_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"text":"🎉 Deployed to Production: ${{ github.repository }}@${{ github.sha }}"}'

  # ============================================
  # ROLLBACK
  # ============================================
  rollback:
    name: Rollback Production
    runs-on: ubuntu-latest
    if: failure() && needs.deploy-production.result == 'failure'
    environment: production
    steps:
      - name: Rollback to Previous Version
        run: |
          kubectl config use-context production
          kubectl rollout undo deployment/pabili-app-green -n pabili-production
          kubectl rollout status deployment/pabili-app-green -n pabili-production --timeout=300s
          
          # Switch traffic back
          kubectl patch service pabili-app -n pabili-production \
            -p '{"spec":{"selector":{"version":"blue"}}}'
      
      - name: Notify Rollback
        run: |
          curl -X POST ${{ secrets.SLACK_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"text":"⚠️ Production Rollback: ${{ github.repository }}@${{ github.sha }}"}'
```

### Dependency Updates
```yaml
# .github/workflows/dependencies.yml
name: Dependency Updates

on:
  schedule:
    - cron: '0 4 * * 1'  # Weekly Monday 4 AM
  workflow_dispatch:

jobs:
  composer-update:
    name: Composer Updates
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
      
      - name: Setup PHP
        uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
      
      - name: Update Dependencies
        run: |
          composer update --no-interaction --prefer-dist --optimize-autoloader
      
      - name: Run Tests
        run: ./vendor/bin/phpunit
      
      - name: Create PR
        uses: peter-evans/create-pull-request@v5
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
          branch: dependency-updates/composer
          title: 'chore: update composer dependencies'
          body: 'Automated composer dependency updates'
          labels: 'dependencies,automated'

  npm-update:
    name: NPM Updates
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
      
      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
      
      - name: Update Dependencies
        run: |
          npm update
          npm audit fix
      
      - name: Run Tests
        run: npm run test -- --run
      
      - name: Build
        run: npm run build
      
      - name: Create PR
        uses: peter-evans/create-pull-request@v5
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
          branch: dependency-updates/npm
          title: 'chore: update npm dependencies'
          body: 'Automated npm dependency updates'
          labels: 'dependencies,automated'
```

## Deployment Strategies

### Blue-Green Deployment
```bash
#!/bin/bash
# scripts/blue-green-deploy.sh

set -e

NAMESPACE="pabili-production"
NEW_VERSION=$1
CURRENT_VERSION=$(kubectl get deployment pabili-app-blue -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].image}' | cut -d: -f2)

echo "Current version: $CURRENT_VERSION"
echo "New version: $NEW_VERSION"

# Determine inactive color
ACTIVE_COLOR=$(kubectl get service pabili-app -n $NAMESPACE -o jsonpath='{.spec.selector.version}')
if [ "$ACTIVE_COLOR" = "blue" ]; then
    INACTIVE_COLOR="green"
else
    INACTIVE_COLOR="blue"
fi

echo "Active: $ACTIVE_COLOR, Inactive: $INACTIVE_COLOR"

# Deploy to inactive
kubectl set image deployment/pabili-app-$INACTIVE_COLOR \
  app=$REGISTRY/pabili-pos:$NEW_VERSION \
  -n $NAMESPACE

# Wait for rollout
kubectl rollout status deployment/pabili-app-$INACTIVE_COLOR -n $NAMESPACE --timeout=300s

# Health check on inactive
INACTIVE_URL="https://$INACTIVE_COLOR.pos.example.com/health"
for i in {1..10}; do
    if curl -f -s $INACTIVE_URL > /dev/null; then
        echo "Health check passed on $INACTIVE_COLOR"
        break
    fi
    echo "Waiting for health check... ($i/10)"
    sleep 10
done

# Switch traffic
kubectl patch service pabili-app -n $NAMESPACE \
  -p "{\"spec\":{\"selector\":{\"version\":\"$INACTIVE_COLOR\"}}}"

# Verify production
sleep 10
if curl -f -s https://pos.example.com/health > /dev/null; then
    echo "Production traffic switched successfully"
    
    # Update labels
    kubectl label deployment pabili-app-$INACTIVE_COLOR version=active -n $NAMESPACE --overwrite
    kubectl label deployment pabili-app-$ACTIVE_COLOR version=inactive -n $NAMESPACE --overwrite
else
    echo "Health check failed after switch, rolling back..."
    kubectl patch service pabili-app -n $NAMESPACE \
      -p "{\"spec\":{\"selector\":{\"version\":\"$ACTIVE_COLOR\"}}}"
    exit 1
fi
```

### Canary Deployment
```yaml
# k8s/canary-deployment.yaml
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata:
  name: pabili-app
  namespace: pabili-production
spec:
  replicas: 10
  strategy:
    canary:
      steps:
        - setWeight: 10
        - pause: {duration: 5m}
        - setWeight: 25
        - pause: {duration: 10m}
        - setWeight: 50
        - pause: {duration: 15m}
        - setWeight: 75
        - pause: {duration: 10m}
        - setWeight: 100
      canaryMetadata:
        labels:
          version: canary
      stableMetadata:
        labels:
          version: stable
      trafficRouting:
        nginx:
          stableIngress: pabili-ingress
  selector:
    matchLabels:
      app: pabili
  template:
    metadata:
      labels:
        app: pabili
    spec:
      containers:
        - name: app
          image: pabili-pos:latest
          ports:
            - containerPort: 8000
```

### Feature Flags for Safe Deployments
```php
// features/FeatureFlags.php
class FeatureFlags
{
    private Redis $redis;
    private array $cache = [];
    
    public function __construct(Redis $redis)
    {
        $this->redis = $redis;
    }
    
    public function isEnabled(string $feature, ?User $user = null): bool
    {
        $key = "feature:$feature";
        
        if (!isset($this->cache[$key])) {
            $value = $this->redis->get($key);
            $this->cache[$key] = $value ? json_decode($value, true) : ['enabled' => false];
        }
        
        $config = $this->cache[$key];
        
        if (!$config['enabled']) return false;
        
        // Percentage rollout
        if (isset($config['percentage'])) {
            $hash = crc32(($user?->id ?? request()->ip()) . $feature);
            return ($hash % 100) < $config['percentage'];
        }
        
        // User targeting
        if (isset($config['users']) && $user) {
            return in_array($user->id, $config['users']);
        }
        
        // Role targeting
        if (isset($config['roles']) && $user) {
            return $user->hasAnyRole($config['roles']);
        }
        
        return true;
    }
    
    public function enable(string $feature, array $config = []): void
    {
        $default = ['enabled' => true, 'percentage' => 100];
        $this->redis->set("feature:$feature", json_encode(array_merge($default, $config)));
        unset($this->cache["feature:$feature"]);
    }
    
    public function disable(string $feature): void
    {
        $this->redis->set("feature:$feature", json_encode(['enabled' => false]));
        unset($this->cache["feature:$feature"]);
    }
}

// Usage in code
class SaleService
{
    public function __construct(private FeatureFlags $features) {}
    
    public function completeSale(Sale $sale): Sale
    {
        if ($this->features->isEnabled('new_payment_flow', $sale->cashier)) {
            return $this->completeSaleNew($sale);
        }
        
        return $this->completeSaleLegacy($sale);
    }
}
```

## Pipeline Optimization

### Caching Strategy
```yaml
# Cache keys for different scenarios
- name: Cache Composer
  uses: actions/cache@v3
  with:
    path: vendor
    key: composer-${{ runner.os }}-${{ hashFiles('composer.lock') }}
    restore-keys: |
      composer-${{ runner.os }}-

- name: Cache NPM
  uses: actions/cache@v3
  with:
    path: |
      ~/.npm
      node_modules
    key: npm-${{ runner.os }}-${{ hashFiles('package-lock.json') }}
    restore-keys: |
      npm-${{ runner.os }}-

- name: Cache Docker Layers
  uses: docker/build-push-action@v5
  with:
    cache-from: type=gha
    cache-to: type=gha,mode=max

- name: Cache PHPUnit Coverage
  uses: actions/cache@v3
  with:
    path: coverage
    key: coverage-${{ github.sha }}
```

### Parallel Job Execution
```yaml
# Use matrix for parallel testing
jobs:
  test:
    strategy:
      matrix:
        php: ['8.1', '8.2', '8.3']
        dependency-version: ['lowest', 'stable']
        include:
          - php: '8.2'
            dependency-version: 'stable'
            coverage: true
    runs-on: ubuntu-latest
    steps:
      - uses: shivammathur/setup-php@v2
        with:
          php-version: ${{ matrix.php }}
      - run: composer update --${{ matrix.dependency-version }} --prefer-dist
      - run: ./vendor/bin/phpunit
```

## Release Automation

### Semantic Release
```yaml
# .github/workflows/release.yml
name: Release

on:
  push:
    branches: [main]
    tags: ['v*']

jobs:
  release:
    runs-on: ubuntu-latest
    permissions:
      contents: write
      packages: write
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      
      - name: Setup PHP
        uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
      
      - name: Install Dependencies
        run: composer install --no-progress --prefer-dist
      
      - name: Run Tests
        run: ./vendor/bin/phpunit
      
      - name: Determine Version
        id: version
        run: |
          TAG=${GITHUB_REF#refs/tags/}
          echo "version=${TAG#v}" >> $GITHUB_OUTPUT
      
      - name: Update Version Files
        run: |
          echo "${{ steps.version.outputs.version }}" > VERSION
          sed -i "s/^const VERSION = .*/const VERSION = '${{ steps.version.outputs.version }}';/" src/Kernel.php
      
      - name: Build Docker Image
        uses: docker/build-push-action@v5
        with:
          push: true
          tags: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ steps.version.outputs.version }}
      
      - name: Create Release
        uses: softprops/action-gh-release@v1
        with:
          tag_name: v${{ steps.version.outputs.version }}
          generate_release_notes: true
      
      - name: Deploy to Production
        if: startsWith(github.ref, 'refs/tags/v')
        run: |
          # Trigger production deployment
          curl -X POST ${{ secrets.DEPLOY_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"version":"${{ steps.version.outputs.version }}"}'
```

## Monitoring Pipeline Health

### Pipeline Metrics
```yaml
# .github/workflows/pipeline-metrics.yml
name: Pipeline Metrics

on:
  workflow_run:
    workflows: ["Continuous Integration", "Continuous Deployment"]
    types: [completed]

jobs:
  metrics:
    runs-on: ubuntu-latest
    steps:
      - name: Collect Metrics
        run: |
          DURATION=$(echo "${{ github.event.workflow_run.timing }}" | jq '.end_time - .start_time')
          STATUS="${{ github.event.workflow_run.conclusion }}"
          WORKFLOW="${{ github.event.workflow_run.name }}"
          
          # Send to Prometheus Pushgateway or DataDog
          curl -X POST http://pushgateway:9091/metrics/job/github_actions \
            -d "github_actions_duration_seconds{workflow=\"$WORKFLOW\",status=\"$STATUS\"} $DURATION"
      
      - name: Alert on Failure
        if: github.event.workflow_run.conclusion == 'failure'
        run: |
          curl -X POST ${{ secrets.ALERT_WEBHOOK }} \
            -H 'Content-Type: application/json' \
            -d '{"text":"🚨 Pipeline Failed: ${{ github.event.workflow_run.name }}"}'
```

## Useful Commands

```bash
# Trigger workflow manually
gh workflow run ci.yml --ref main

# Watch workflow run
gh run watch --exit-status

# View workflow logs
gh run view --log

# Re-run failed jobs
gh run rerun --failed

# List recent runs
gh run list --workflow=ci.yml --limit=10

# Download artifacts
gh run download RUN_ID

# Check deployment status
kubectl rollout status deployment/pabili-app -n pabili-production

# Rollback deployment
kubectl rollout undo deployment/pabili-app -n pabili-production

# View deployment history
kubectl rollout history deployment/pabili-app -n pabili-production
```
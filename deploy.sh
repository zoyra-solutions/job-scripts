#!/bin/bash

# Deployment Script
# Deploys the recruitment platform to different environments

set -e  # Exit on any error

# Configuration
ENVIRONMENT=${1:-production}
DOCKER_COMPOSE_FILE="infrastructure/docker/docker-compose.yml"
BACKUP_DIR="../backups"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Backup current deployment
backup_current() {
    if [ -d "$BACKUP_DIR" ]; then
        log_info "Creating backup..."

        BACKUP_NAME="backup_$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$BACKUP_DIR/$BACKUP_NAME"

        # Backup database
        if docker-compose -f "$DOCKER_COMPOSE_FILE" ps database &> /dev/null; then
            log_info "Backing up database..."
            docker exec recruitment-database /opt/mssql-tools/bin/sqlcmd \
                -S localhost -U sa -P "YourStrong@Passw0rd" \
                -Q "BACKUP DATABASE Recruitment TO DISK = '/tmp/recruitment.bak'"

            docker cp recruitment-database:/tmp/recruitment.bak "$BACKUP_DIR/$BACKUP_NAME/"
        fi

        log_info "Backup created: $BACKUP_DIR/$BACKUP_NAME"
    fi
}

# Stop current services
stop_services() {
    log_step "Stopping current services..."

    if docker-compose -f "$DOCKER_COMPOSE_FILE" ps | grep -q "Up"; then
        log_info "Stopping running services..."
        docker-compose -f "$DOCKER_COMPOSE_FILE" down
    else
        log_info "No running services to stop"
    fi
}

# Clean up Docker resources
cleanup_docker() {
    log_step "Cleaning up Docker resources..."

    # Remove unused images
    if docker image prune -f; then
        log_info "Cleaned up unused Docker images"
    fi

    # Remove unused volumes
    if docker volume prune -f; then
        log_info "Cleaned up unused Docker volumes"
    fi
}

# Pull latest images
pull_images() {
    log_step "Pulling latest Docker images..."

    if docker-compose -f "$DOCKER_COMPOSE_FILE" pull; then
        log_info "Latest images pulled successfully"
    else
        log_error "Failed to pull images"
        exit 1
    fi
}

# Build custom images
build_images() {
    log_step "Building custom Docker images..."

    # Build backend image
    if docker build \
        --file "infrastructure/docker/backend/Dockerfile" \
        --tag "recruitment-api:latest" \
        --target runtime \
        backend/; then
        log_info "Backend image built successfully"
    else
        log_error "Failed to build backend image"
        exit 1
    fi

    # Build frontend image
    if docker build \
        --file "infrastructure/docker/frontend/Dockerfile" \
        --tag "recruitment-web:latest" \
        frontend/web/; then
        log_info "Frontend image built successfully"
    else
        log_error "Failed to build frontend image"
        exit 1
    fi

    # Build AI services
    if docker build \
        --file "infrastructure/docker/ai-services/Dockerfile" \
        --tag "recruitment-ai-parser:latest" \
        ai-services/cv-parser/; then
        log_info "AI CV Parser image built successfully"
    else
        log_error "Failed to build AI CV Parser image"
        exit 1
    fi

    if docker build \
        --file "infrastructure/docker/ai-services/Dockerfile" \
        --tag "recruitment-ai-matcher:latest" \
        ai-services/job-matcher/; then
        log_info "AI Job Matcher image built successfully"
    else
        log_error "Failed to build AI Job Matcher image"
        exit 1
    fi
}

# Run database migrations
run_migrations() {
    log_step "Running database migrations..."

    if docker-compose -f "$DOCKER_COMPOSE_FILE" up -d database; then
        log_info "Database service started"

        # Wait for database to be ready
        log_info "Waiting for database to be ready..."
        sleep 30

        # Run migrations
        if docker run --rm \
            --network recruitment-platform_recruitment-network \
            -e "ConnectionStrings__DefaultConnection=Server=database;Database=Recruitment;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=true;" \
            recruitment-api:latest \
            dotnet ef database update; then
            log_info "Database migrations completed"
        else
            log_error "Database migration failed"
            exit 1
        fi
    else
        log_error "Failed to start database service"
        exit 1
    fi
}

# Start services
start_services() {
    log_step "Starting services..."

    if docker-compose -f "$DOCKER_COMPOSE_FILE" up -d; then
        log_info "Services started successfully"

        # Wait for services to be healthy
        log_info "Waiting for services to be healthy..."
        sleep 60

        # Check service health
        if docker-compose -f "$DOCKER_COMPOSE_FILE" ps | grep -q "healthy\|running"; then
            log_info "All services are running"
        else
            log_warn "Some services may not be fully healthy yet"
        fi
    else
        log_error "Failed to start services"
        exit 1
    fi
}

# Health check
health_check() {
    log_step "Performing health checks..."

    SERVICES=("api:5000" "web:3000" "ai-cv-parser:8001" "ai-job-matcher:8002")

    for service in "${SERVICES[@]}"; do
        IFS=':' read -r container port <<< "$service"

        if docker run --rm --network recruitment-platform_recruitment-network curlimages/curl:latest \
            curl -f "http://$container:$port/health" &> /dev/null; then
            log_info "✅ $container health check passed"
        else
            log_warn "⚠️  $container health check failed"
        fi
    done
}

# Print deployment summary
print_summary() {
    echo ""
    log_info "🚀 Deployment completed successfully!"
    echo ""
    echo "📋 Deployment Summary:"
    echo "  Environment: $ENVIRONMENT"
    echo "  Docker Compose: $DOCKER_COMPOSE_FILE"
    echo "  Services:"
    docker-compose -f "$DOCKER_COMPOSE_FILE" ps --format "table {{.Service}}\t{{.Status}}\t{{.Ports}}"
    echo ""
    echo "🌐 Access URLs:"
    echo "  Web Application: http://localhost:3000"
    echo "  API Documentation: http://localhost:5000/swagger"
    echo "  Admin Panel: http://localhost:3001"
    echo ""
    echo "📊 Monitoring:"
    echo "  Database: localhost:1433"
    echo "  Redis: localhost:6379"
    echo "  MinIO: http://localhost:9000"
    echo "  Elasticsearch: http://localhost:9200"
    echo "  Kibana: http://localhost:5601"
    echo ""
    log_info "🎉 Deployment ready!"
}

# Main deployment function
deploy() {
    echo "🚢 Recruitment Platform Deployment"
    echo "=================================="

    log_step "Starting deployment to $ENVIRONMENT environment"

    backup_current
    stop_services
    cleanup_docker
    pull_images
    build_images
    run_migrations
    start_services
    health_check
    print_summary
}

# Handle script arguments
case "${1:-}" in
    "dev")
        ENVIRONMENT="development"
        DOCKER_COMPOSE_FILE="infrastructure/docker/docker-compose.dev.yml"
        deploy
        ;;
    "staging")
        ENVIRONMENT="staging"
        DOCKER_COMPOSE_FILE="infrastructure/docker/docker-compose.staging.yml"
        deploy
        ;;
    "prod")
        ENVIRONMENT="production"
        DOCKER_COMPOSE_FILE="infrastructure/docker/docker-compose.prod.yml"
        deploy
        ;;
    "rollback")
        log_info "Rollback functionality not implemented yet"
        ;;
    "status")
        docker-compose -f "$DOCKER_COMPOSE_FILE" ps
        ;;
    "logs")
        docker-compose -f "$DOCKER_COMPOSE_FILE" logs -f
        ;;
    "stop")
        stop_services
        ;;
    "start")
        start_services
        ;;
    *)
        deploy
        ;;
esac
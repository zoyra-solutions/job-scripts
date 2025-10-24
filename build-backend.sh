#!/bin/bash

# Backend Build Script
# Builds and tests the .NET Core backend application

set -e  # Exit on any error

echo "🚀 Starting backend build process..."

# Configuration
PROJECT_NAME="Recruitment.API"
BUILD_CONFIG=${1:-Release}
OUTPUT_DIR="../build/backend"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."

    if ! command -v dotnet &> /dev/null; then
        log_error ".NET SDK is not installed"
        exit 1
    fi

    DOTNET_VERSION=$(dotnet --version)
    log_info ".NET SDK version: $DOTNET_VERSION"

    if ! command -v docker &> /dev/null; then
        log_warn "Docker is not installed - container build will be skipped"
    fi
}

# Clean previous builds
clean_build() {
    log_info "Cleaning previous builds..."
    rm -rf "$OUTPUT_DIR"
    dotnet clean
}

# Restore packages
restore_packages() {
    log_info "Restoring NuGet packages..."
    dotnet restore
}

# Run tests
run_tests() {
    log_info "Running tests..."

    # Run unit tests
    if dotnet test --filter "Category=Unit" --verbosity quiet; then
        log_info "Unit tests passed"
    else
        log_error "Unit tests failed"
        exit 1
    fi

    # Run integration tests
    if dotnet test --filter "Category=Integration" --verbosity quiet; then
        log_info "Integration tests passed"
    else
        log_error "Integration tests failed"
        exit 1
    fi
}

# Build application
build_application() {
    log_info "Building application in $BUILD_CONFIG mode..."

    if dotnet build "$PROJECT_NAME.csproj" \
        --configuration "$BUILD_CONFIG" \
        --no-restore \
        --verbosity minimal; then
        log_info "Application built successfully"
    else
        log_error "Build failed"
        exit 1
    fi
}

# Publish application
publish_application() {
    log_info "Publishing application..."

    if dotnet publish "$PROJECT_NAME.csproj" \
        --configuration "$BUILD_CONFIG" \
        --no-build \
        --output "$OUTPUT_DIR" \
        --verbosity minimal; then
        log_info "Application published to $OUTPUT_DIR"
    else
        log_error "Publish failed"
        exit 1
    fi
}

# Build Docker image
build_docker_image() {
    if command -v docker &> /dev/null; then
        log_info "Building Docker image..."

        DOCKER_TAG="recruitment-api:$(date +%Y%m%d_%H%M%S)"

        if docker build \
            --file "../../infrastructure/docker/backend/Dockerfile" \
            --tag "$DOCKER_TAG" \
            --target runtime \
            ../..; then
            log_info "Docker image built: $DOCKER_TAG"

            # Tag as latest
            docker tag "$DOCKER_TAG" "recruitment-api:latest"
            log_info "Tagged as latest"
        else
            log_error "Docker build failed"
            exit 1
        fi
    else
        log_warn "Skipping Docker build - Docker not available"
    fi
}

# Generate migration script
generate_migration_script() {
    log_info "Generating database migration script..."

    MIGRATION_NAME="Init_$(date +%Y%m%d_%H%M%S)"

    if dotnet ef migrations script \
        --output "../../database/migrations/$MIGRATION_NAME.sql" \
        --idempotent; then
        log_info "Migration script generated: $MIGRATION_NAME.sql"
    else
        log_error "Migration script generation failed"
        exit 1
    fi
}

# Main execution
main() {
    echo "🔧 Backend Build Script"
    echo "======================"

    check_prerequisites
    clean_build
    restore_packages
    run_tests
    build_application
    publish_application
    build_docker_image
    generate_migration_script

    echo ""
    log_info "✅ Backend build completed successfully!"
    log_info "📦 Build output: $OUTPUT_DIR"
    log_info "🐳 Docker image: recruitment-api:latest"

    if command -v docker &> /dev/null; then
        log_info "🚀 Ready for deployment with: docker run -p 5000:80 recruitment-api:latest"
    fi
}

# Handle script arguments
case "${1:-}" in
    "test")
        run_tests
        ;;
    "clean")
        clean_build
        ;;
    "docker")
        build_docker_image
        ;;
    "publish")
        publish_application
        ;;
    *)
        main
        ;;
esac
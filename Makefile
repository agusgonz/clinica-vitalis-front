.PHONY: help setup run-mock run-api format format-check lint test coverage check build-web docker-up docker-down

API_BASE_URL ?= http://localhost:3000/api/v1

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

setup: ## Install Flutter/Dart dependencies
	flutter pub get

run-mock: ## Run Web app in standalone mock mode (no backend required)
	flutter run -d chrome --dart-define-from-file=config/mock.json

run-api: ## Run Web app against a REST API (override API_BASE_URL if needed)
	flutter run -d chrome --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=$(API_BASE_URL)

format: ## Format Dart source and test files
	dart format lib test

format-check: ## Verify Dart formatting without modifying files
	dart format --output=none --set-exit-if-changed lib test

lint: ## Run static analysis
	flutter analyze

test: ## Run full unit and widget test suite
	flutter test

coverage: ## Run test suite with LCOV coverage report
	flutter test --coverage

check: format-check lint test ## Run full local quality gate

build-web: ## Build production Flutter Web bundle (mock mode)
	flutter build web --release --dart-define-from-file=config/mock.json

docker-up: ## Build and start containerized Web app on http://localhost:8080
	docker compose up --build -d

docker-down: ## Stop and remove containerized Web app
	docker compose down

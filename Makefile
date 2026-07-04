COMPOSE := docker compose

.PHONY: config up down destroy ps logs test smoke

config:
	$(COMPOSE) config --quiet

up:
	$(COMPOSE) up -d --wait nginx

down:
	$(COMPOSE) down --remove-orphans

destroy:
	$(COMPOSE) down -v --remove-orphans

ps:
	$(COMPOSE) ps

logs:
	$(COMPOSE) logs --tail=200 -f

test:
	./scripts/e2e-minio.sh

smoke:
	./scripts/smoke-live.sh

COMPOSE := docker compose

.PHONY: bootstrap-env config up provision-buckets down destroy ps logs test smoke

bootstrap-env:
	./scripts/bootstrap-env.sh

config: bootstrap-env
	$(COMPOSE) config --quiet

up: bootstrap-env
	$(COMPOSE) up -d --wait nginx
	$(MAKE) provision-buckets

provision-buckets:
	$(COMPOSE) run --rm --no-deps mc '/scripts/provision-buckets.sh'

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

smoke: bootstrap-env
	./scripts/smoke-live.sh

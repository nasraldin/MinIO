COMPOSE := docker compose
WITH_BUCKETS := $(filter 1 true yes,$(BUCKETS))

.PHONY: bootstrap-env config up up-buckets provision-buckets buckets down destroy distory cleanup clean ps logs test test-buckets smoke smoke-buckets

bootstrap-env:
	./scripts/bootstrap-env.sh

config: bootstrap-env
	$(COMPOSE) config --quiet

up: bootstrap-env
	$(COMPOSE) up -d --wait nginx
ifneq ($(WITH_BUCKETS),)
	$(MAKE) provision-buckets
endif

up-buckets: bootstrap-env
	$(COMPOSE) up -d --wait nginx
	$(MAKE) provision-buckets

provision-buckets:
	$(COMPOSE) run --rm --no-deps mc '/scripts/provision-buckets.sh'

buckets: provision-buckets

down:
	$(COMPOSE) down --remove-orphans

destroy:
	$(COMPOSE) down -v --remove-orphans

distory: destroy

cleanup: destroy

clean: destroy

ps:
	$(COMPOSE) ps

logs:
	$(COMPOSE) logs --tail=200 -f

test:
	./scripts/e2e-minio.sh

test-buckets:
	PROVISION_BUCKETS=1 ./scripts/e2e-minio.sh

smoke: bootstrap-env
	./scripts/smoke-live.sh

smoke-buckets: bootstrap-env
	PROVISION_BUCKETS=1 ./scripts/smoke-live.sh

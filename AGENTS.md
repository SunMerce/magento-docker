# AGENTS.md — Operating manual for AI agents

This repo is an **AI-native, minimal Docker setup for Magento Open Source / Adobe Commerce / Mage-OS**.
Your job as an agent is to let the user say things like *"spin up Magento 2.4.7"* or *"spin up latest Mage-OS"* and make it happen with the correct server dependencies.

## Repo layout

| Path | Purpose |
|---|---|
| [docker-compose.yml](docker-compose.yml) | Services: `app` (nginx), `php` (php-fpm), `db`, `search`, `cache` (Redis/Valkey), `queue` (RabbitMQ). Images/versions come from `.env` — never hardcode versions here. |
| [.env](.env) | Single source of truth for `APP_PREFIX`, ports, and stack versions (`PHP_VERSION`, `DB_IMAGE`, `SEARCH_IMAGE`, `REDIS_IMAGE`, `RABBITMQ_IMAGE`, `MAGENTO_SEARCH_ENGINE`). |
| [.docker/php-fpm/Dockerfile](.docker/php-fpm/Dockerfile) | PHP-FPM image. PHP version comes from the `PHP_VERSION` build arg. |
| [.docker/php-fpm/bin/magento-install](.docker/php-fpm/bin/magento-install) | Runs on php container start; installs Magento automatically when `app/etc/env.php` is missing. Search engine flags derive from `MAGENTO_SEARCH_ENGINE`. |
| [docs/version-matrix.md](docs/version-matrix.md) | The dependency matrix (PHP / DB / search / Redis/Valkey / RabbitMQ / Composer per release line). **Always consult it before choosing versions.** |
| [create.sh](create.sh) | Deterministic helper that encodes the matrix, writes `.env`, scaffolds `web/`, builds and boots. **Prefer running this over hand-editing.** |
| `web/` | Magento codebase lives here (gitignored). Created by `composer create-project`. |

## Golden rules

1. **All stack versions live in `.env` only.** Do not edit `docker-compose.yml` or Dockerfiles to change a version.
2. **Always cross-check [docs/version-matrix.md](docs/version-matrix.md)** before picking PHP/DB/search/Redis/RabbitMQ versions. If the requested version is not in the matrix, look up Adobe's official system requirements and add the row to the matrix and to `create.sh`.
3. **Prefer `./create.sh <edition> <version>`** — it is idempotent and keeps `.env`, the matrix and this file in sync by construction.
4. **`web/` is the user's workspace — ASK BEFORE ANYTHING IS SCAFFOLDED.** The first thing you do on any spin-up request is ask: *"Do you have your own Magento repo to clone into `web/`, or should I scaffold a fresh codebase?"* This is a hard gate: do not run `create.sh` (other than `--no-install`) before the user answers. Own repo → also ask how to authenticate the clone: **GitHub PAT** (the user exports `GITHUB_TOKEN` in the terminal or types it at the script's masked prompt — never ask them to paste a token into chat) or their existing **gh/SSH sign-in**; then run `./create.sh auto --repo <their-repo-url>`. No repo → `create.sh --fresh` (official `composer create-project` flow). Never default to `--fresh` silently and never create a project over a user's intended repo location.
5. `./web` is the document root; nginx needs `web/nginx.conf` (copy from `web/nginx.conf.sample` — `create.sh` does this).
6. Default admin credentials after install: `admin` / `admin123`. Default DB creds: `magento` / `magento`, host port `DB_PORT` (default 3316).

## Workflow: spin up a version

```bash
# 1. If the user has their own repo: let the script clone it into web/, then
#    detect distro + version from web/composer.json|lock
./create.sh auto --repo https://github.com/you/your-magento-repo.git
#    Private repo? Auth options — GitHub PAT (no gh sign-in needed):
#    just run the command and the user types the PAT at the masked prompt,
#    or they export it beforehand:
GITHUB_TOKEN=ghp_xxx ./create.sh auto --repo https://github.com/you/your-magento-repo.git
#    Without a token it falls back to your gh / ssh / credential-helper sign-in.
#    The PAT never touches .env, web/.git/config, or the process list.
./create.sh auto                 # repo already cloned — detect edition/version

# 2. Or pick explicitly:
./create.sh magento 2.4.7-p5     # Adobe/Magento Open Source line
./create.sh mageos latest        # Mage-OS (no auth keys required)
./create.sh mageos latest --fresh        # scaffold a brand-new codebase (no own repo)
./create.sh magento 2.4.4 --no-install   # only write .env + build images
```

When the user brings their own repo, **prefer `auto` and do NOT ask for edition/version** — the codebase is the source of truth, not whatever version the user guessed. `auto` greps `web/composer.json`/`composer.lock` for `mage-os/*` vs `magento/product-*-edition` and resolves the matrix from the detected version. Only if detection fails, ask for an explicit edition and version.

**Empty repo**: if `--repo` clones an EMPTY repository (only `.git`), there is nothing to detect — `create.sh` keeps the repo and scaffolds the Magento codebase INTO `web/` via the php container, preserving `.git`. It asks for edition/version interactively (or fails with instructions when non-interactive). NEVER `rm -rf web` to work around an empty clone — the repo is the user's workspace.

Then verify installation with bounded, non-interactive checks:

```bash
WEB_PORT=$(sed -n 's/^WEB_PORT=//p' .env)
timeout 20m sh -c '
	while :; do
		status=$(curl -sS -o /dev/null -w "%{http_code}" --max-time 10 "http://127.0.0.1:${1}/health_check.php" || true)
		case "$status" in
			2??) exit 0 ;;
			5??) echo "health_check.php returned HTTP $status" >&2; exit 50 ;;
			*) sleep 10 ;;
		esac
	done
' _ "$WEB_PORT"
timeout 120s docker compose exec -T php php -d memory_limit=-1 bin/magento setup:db:status
```

The health endpoint proves nginx can reach PHP and Magento can connect to its dependencies. A zero exit status from `setup:db:status` then proves the installed database schema is current. Connection failures and non-5xx responses may be transient while containers start, so the loop retries them. An HTTP 5xx proves the web server is responding but PHP, Magento bootstrap, the database, or the cache failed; exit code `50` stops the wait immediately so the agent can diagnose it.

On HTTP 5xx, timeout, or schema-check failure, inspect finite output rather than following logs:

```bash
docker compose ps
docker compose logs --tail=200 app php
find web/var/log -maxdepth 1 -type f \
	\( -name 'system.log' -o -name 'exception.log' -o -name 'debug.log' \) \
	-exec sh -c 'echo "==> $1"; tail -n 200 "$1"' _ {} \;
find web/var/report -maxdepth 1 -type f -exec sh -c 'echo "==> $1"; tail -n 200 "$1"' _ {} \;
```

Correlate the newest error with the failing request and identify the first actionable root cause. Apply a focused fix when the evidence supports it (for example, repair generated/cache directory ownership, correct `app/etc/env.php` service hosts, restore missing Composer dependencies, bring up an unhealthy dependency, or run the required Magento upgrade/compile command), then rerun the health check and `setup:db:status`. Continue diagnose-fix-verify until both checks pass or a user-owned secret/external service blocks progress. Never delete volumes, replace `web/`, reinstall Magento, or suppress the error merely to make the health check pass without explicit user approval.

### Authentication
- **Cloning your own repo** (`--repo`): the script prompts for a PAT with a masked TTY prompt when needed (input hidden, never echoed) — the user types it directly in the terminal. Non-interactive alternatives: `GITHUB_TOKEN` env var or `--pat <token>`. Without a PAT it uses the machine's gh/SSH/credential-helper sign-in. The PAT is passed to git via a throwaway `GIT_ASKPASS` helper — it never appears on the command line, in `.env`, or in `web/.git/config`, and is unset right after the clone.
- **Agent rule**: NEVER ask the user to paste a PAT (or any secret) into chat or answer prompts on their behalf — direct them to the masked prompt or `GITHUB_TOKEN` export instead.
- **Mage-OS**: no auth needed (`repo.mage-os.org` is public).
- **Magento Open Source / Adobe Commerce**: `repo.magento.com` requires auth keys. Place them in the php container's composer auth (`~/.composer/auth.json` for user `www-data`, home `/var/www`) or ask the user for their public/private key pair. Never invent or hardcode keys.

## Workflow: common tasks

- **Run CLI**: `docker exec -it ${APP_PREFIX}-php bash`, then `bin/magento ...` or `composer ...`.
- **Switch versions for a fresh install**: with the user's approval, reset data first with `docker compose down -v` (destroys DB + search + queue volumes), then run `./create.sh <edition> <version>`. The script stops without changing `.env` if the new version needs a different database engine (MySQL vs MariaDB) and a database volume still exists. Never remove that volume without asking.
- **Multiple projects**: clone the repo per project; give each a unique `APP_PREFIX`, `WEB_PORT`, `DB_PORT` in `.env`.

## Pitfalls

- **Old Magento (< 2.4.2)** needs Composer 1-compatible plugins; inside the php container run `composer self-update --2.2` (or `--1`) if create-project fails.
- **Elasticsearch images** ignore the OpenSearch env vars in compose (and vice versa) — this is intentional; `ES_JAVA_OPTS`/`OPENSEARCH_JAVA_OPTS` coexist.
- **Search container memory**: OpenSearch is configured for 4 GB heap; lower `OPENSEARCH_JAVA_OPTS` on small machines.
- **Installs made before the `queue` service existed** keep using the database queue: the installer is skipped once `app/etc/env.php` exists. To switch one to RabbitMQ, run `bin/magento setup:config:set --amqp-host=queue --amqp-port=5672 --amqp-user=magento --amqp-password=magento --amqp-virtualhost=/` and then `bin/magento setup:upgrade` in the php container.
- **RabbitMQ version jumps**: RabbitMQ may refuse to start on data from a much older or newer version, and `php` waits for `queue` to be healthy. Check `docker compose logs --tail=50 queue`. Resetting only the `queuedata` volume fixes it but drops pending messages, so ask first, then run `bin/magento setup:upgrade` to recreate the queues.
- **Xdebug** is enabled in the php image; disable `xdebug.ini` for performance-sensitive work.
- The first boot runs `composer update && bin/magento setup:upgrade && setup:install` inside the php container and can take several minutes. Use the bounded health and `setup:db:status` checks above; use finite recent logs only for diagnosis.

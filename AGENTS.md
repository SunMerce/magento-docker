# AGENTS.md — Operating manual for AI agents

This repo is an **AI-native, minimal Docker setup for Magento Open Source / Adobe Commerce / Mage-OS**.
Your job as an agent is to let the user say things like *"spin up Magento 2.4.7"* or *"spin up latest Mage-OS"* and make it happen with the correct server dependencies.

## Repo layout

| Path | Purpose |
|---|---|
| [docker-compose.yml](docker-compose.yml) | Services: `app` (nginx), `php` (php-fpm), `db`, `search`, `redis`. Images/versions come from `.env` — never hardcode versions here. |
| [.env](.env) | Single source of truth for `APP_PREFIX`, ports, and stack versions (`PHP_VERSION`, `DB_IMAGE`, `SEARCH_IMAGE`, `REDIS_IMAGE`, `MAGENTO_SEARCH_ENGINE`). |
| [.docker/php-fpm/Dockerfile](.docker/php-fpm/Dockerfile) | PHP-FPM image. PHP version comes from the `PHP_VERSION` build arg. |
| [.docker/php-fpm/bin/magento-install](.docker/php-fpm/bin/magento-install) | Runs on php container start; installs Magento automatically when `app/etc/env.php` is missing. Search engine flags derive from `MAGENTO_SEARCH_ENGINE`. |
| [docs/version-matrix.md](docs/version-matrix.md) | The dependency matrix (PHP / DB / search / Redis / RabbitMQ / Composer per release line). **Always consult it before choosing versions.** |
| [create.sh](create.sh) | Deterministic helper that encodes the matrix, writes `.env`, scaffolds `web/`, builds and boots. **Prefer running this over hand-editing.** |
| `web/` | Magento codebase lives here (gitignored). Created by `composer create-project`. |

## Golden rules

1. **All stack versions live in `.env` only.** Do not edit `docker-compose.yml` or Dockerfiles to change a version.
2. **Always cross-check [docs/version-matrix.md](docs/version-matrix.md)** before picking PHP/DB/search/Redis versions. If the requested version is not in the matrix, look up Adobe's official system requirements and add the row to the matrix and to `create.sh`.
3. **Prefer `./create.sh <edition> <version>`** — it is idempotent and keeps `.env`, the matrix and this file in sync by construction.
4. `./web` is the document root; nginx needs `web/nginx.conf` (copy from `web/nginx.conf.sample` — `create.sh` does this).
5. Default admin credentials after install: `admin` / `admin123`. Default DB creds: `magento` / `magento`, host port `DB_PORT` (default 3316).

## Workflow: spin up a version

```bash
./create.sh magento 2.4.7-p5     # Adobe/Magento Open Source line
./create.sh mageos latest        # Mage-OS (no auth keys required)
./create.sh magento 2.4.4 --no-install   # only write .env + build images
```

Then verify: `docker compose ps`, wait for the php container log to print "Installation complete!", and open `http://127.0.0.1:${WEB_PORT}/`.

### Authentication
- **Mage-OS**: no auth needed (`repo.mage-os.org` is public).
- **Magento Open Source / Adobe Commerce**: `repo.magento.com` requires auth keys. Place them in the php container's composer auth (`~/.composer/auth.json` for user `www-data`, home `/var/www`) or ask the user for their public/private key pair. Never invent or hardcode keys.

## Workflow: common tasks

- **Run CLI**: `docker exec -it ${APP_PREFIX}-php bash`, then `bin/magento ...` or `composer ...`.
- **Switch versions for a fresh install**: `./create.sh <edition> <version>`, then reset data with `docker compose down -v` (destroys DB + search volumes) before `up` again.
- **Multiple projects**: clone the repo per project; give each a unique `APP_PREFIX`, `WEB_PORT`, `DB_PORT` in `.env`.

## Pitfalls

- **Old Magento (< 2.4.2)** needs Composer 1-compatible plugins; inside the php container run `composer self-update --2.2` (or `--1`) if create-project fails.
- **Elasticsearch images** ignore the OpenSearch env vars in compose (and vice versa) — this is intentional; `ES_JAVA_OPTS`/`OPENSEARCH_JAVA_OPTS` coexist.
- **Search container memory**: OpenSearch is configured for 4 GB heap; lower `OPENSEARCH_JAVA_OPTS` on small machines.
- **Xdebug** is enabled in the php image; disable `xdebug.ini` for performance-sensitive work.
- The first boot runs `composer update && bin/magento setup:upgrade && setup:install` inside the php container — it takes several minutes. Tail with `docker logs -f ${APP_PREFIX}-php`.

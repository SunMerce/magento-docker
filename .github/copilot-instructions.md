# Copilot instructions — magento-docker

This is an AI-native, minimal Docker stack for Magento Open Source / Adobe Commerce / Mage-OS.
Read [AGENTS.md](../AGENTS.md) for the full operating manual.

## Rules

1. When the user asks to spin up / switch a Magento or Mage-OS version, **use `./create.sh <edition> <version>`** and choose dependencies from [docs/version-matrix.md](../docs/version-matrix.md). Never invent version numbers or image tags without checking the matrix.
2. All stack versions live in the root `.env` (`PHP_VERSION`, `DB_IMAGE`, `SEARCH_IMAGE`, `REDIS_IMAGE`, `MAGENTO_SEARCH_ENGINE`). Never hardcode versions in `docker-compose.yml` or Dockerfiles.
3. `repo.magento.com` needs the user's own auth keys — ask for them; never fabricate credentials. Mage-OS (`repo.mage-os.org`) needs no auth.
4. The Magento codebase lives in `web/` (gitignored). Nginx requires `web/nginx.conf` copied from `web/nginx.conf.sample`.
5. CLI work happens inside the php container: `docker exec -it ${APP_PREFIX}-php bash`.
6. Keep [AGENTS.md](../AGENTS.md), [docs/version-matrix.md](../docs/version-matrix.md) and `create.sh` in sync whenever the matrix changes.

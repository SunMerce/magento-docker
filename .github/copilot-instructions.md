# Copilot instructions — magento-docker

This is an AI-native, minimal Docker stack for Magento Open Source / Adobe Commerce / Mage-OS.
Read [AGENTS.md](../AGENTS.md) for the full operating manual.

## Rules

1. When the user asks to spin up / switch a Magento or Mage-OS version, **use `./create.sh <edition> <version>`** and choose dependencies from [docs/version-matrix.md](../docs/version-matrix.md). Never invent version numbers or image tags without checking the matrix.
2. All stack versions live in the root `.env` (`PHP_VERSION`, `DB_IMAGE`, `SEARCH_IMAGE`, `REDIS_IMAGE`, `MAGENTO_SEARCH_ENGINE`). Never hardcode versions in `docker-compose.yml` or Dockerfiles.
3. `repo.magento.com` needs the user's own auth keys — ask for them; never fabricate credentials. Mage-OS (`repo.mage-os.org`) needs no auth.
4. **BLOCKING GATE — before any spin-up of an edition/version, ask the user this question and wait for the answer:** *"Do you have your own Magento repo to clone into `web/`, or should I scaffold a fresh codebase?"* Never run `create.sh` (other than `--no-install`) before this is answered. If they have a repo → ask which clone auth they want: **GitHub PAT** (tell them to export `GITHUB_TOKEN` in the terminal or type it at the script's masked prompt — NEVER ask them to paste a token into chat) or their existing **gh/SSH sign-in**. Then run `./create.sh auto --repo <their-repo-url>` to clone and detect the distro/version from the codebase itself — do NOT ask the user for edition/version in this path, the codebase is the source of truth. If the clone turns out to be an EMPTY repo (only `.git`), never `rm -rf web` — the script keeps the repo and scaffolds the codebase into `web/` (preserving `.git`), asking the user for edition/version since nothing can be detected. If they want fresh → ask which edition/version, then use `create.sh --fresh`. Never pass `--fresh` on your own initiative just because `web/` is empty.
5. The Magento codebase lives in `web/` (gitignored). Nginx requires `web/nginx.conf` copied from `web/nginx.conf.sample`.
6. CLI work happens inside the php container: `docker exec -it ${APP_PREFIX}-php bash`.
7. Keep [AGENTS.md](../AGENTS.md), [docs/version-matrix.md](../docs/version-matrix.md) and `create.sh` in sync whenever the matrix changes.

---
mode: agent
description: Spin up any Magento or Mage-OS version with its recommended server dependencies
---

# Spin up Magento / Mage-OS

The user wants to run: **${input:edition_and_version:Which edition and version? e.g. "magento 2.4.7-p5" or "mageos latest"}**

Follow these steps exactly:

1. **Parse the request** into `edition` (`magento` | `mageos`) and `version`.
2. **Check [docs/version-matrix.md](../../docs/version-matrix.md)** for the requested version's recommended PHP, DB, search engine/image and Redis versions.
   - If the version is missing from the matrix, look up the official Adobe system requirements, then add the new row to both `docs/version-matrix.md` and the `case` block in `create.sh`.
3. **Run the helper** (preferred — it writes `.env`, scaffolds `web/`, copies `nginx.conf`, builds and boots):
   ```bash
   ./create.sh <edition> <version>
   ```
   Add `--no-install` if the user only wants the stack configured/built without a codebase.
4. **Handle auth**:
   - Mage-OS: nothing needed.
   - Magento / Adobe Commerce: `composer create-project` against `repo.magento.com` needs the user's public/private auth keys. If the scaffold step fails with a 401, ask the user for their keys and configure `auth.json` for the `www-data` user in the php container (`/var/www/.composer/auth.json`).
5. **Verify**: `docker compose ps` shows all services up; `docker logs -f ${APP_PREFIX}-php` prints "Installation complete!"; `http://127.0.0.1:${WEB_PORT}/` responds.
6. **Report back**: site URL, admin URL + credentials (`admin` / `admin123`), DB host port (`${DB_PORT}`, creds `magento`/`magento`), and the exact `.env` versions that were selected.

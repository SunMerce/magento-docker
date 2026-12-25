---
mode: agent
description: Spin up any Magento or Mage-OS version with its recommended server dependencies
---

# Spin up Magento / Mage-OS

Goal: **${input:goal:What do you want to run? e.g. "my client repo", "magento 2.4.7-p5", "mageos latest"}**

Follow these steps **in order**. Step 1 is a hard gate — do not run `create.sh` until it is answered.

- [ ] **1. ASK FIRST (blocking):** *"Do you have your own Magento repo to clone into `./web`, or should I scaffold a fresh codebase?"*
  - **Own repo** → get the repo URL **and ask how to authenticate the clone**:
    - **GitHub PAT** (no gh sign-in needed) → tell the user to either export `GITHUB_TOKEN` in the terminal before you run the script, or type the token at the script's masked prompt. **Never ask them to paste a PAT into chat.** Run: `./create.sh auto --repo <their-repo-url>` (clones into `web/`, then detects distro + version).
    - **gh / SSH sign-in** (already set up on the machine) → same command without a token: `./create.sh auto --repo <their-repo-url>`.
    - Manual clone is fine too: `git clone <their-repo-url> web`, then `./create.sh auto`.
    **Do NOT ask for edition/version** — the script detects the distro (Mage-OS vs Adobe) and exact version from `web/composer.json`/`composer.lock` and picks the matching server dependencies itself. The codebase is the source of truth, even if the user named a different version. Only ask for an explicit edition/version if detection fails.
  - **Fresh codebase** → ONLY NOW ask which edition + version (e.g. `magento 2.4.7-p5`, `mageos latest`), then run `./create.sh <edition> <version> --fresh` (official Adobe/Mage-OS `composer create-project` flow).
  - Do NOT decide for the user and do NOT default to `--fresh` just because `web/` is empty.
- [ ] **2. (Fresh codebase only) Parse the edition/version** into `edition` (`magento` | `mageos`) and `version`, and check [docs/version-matrix.md](../../docs/version-matrix.md) for the recommended PHP, DB, search engine/image and Redis versions.
  - If the version is missing from the matrix, look up the official Adobe system requirements, then add the new row to both `docs/version-matrix.md` and the `case` block in `create.sh`. Exception: Magento 2.4.3 and older are end-of-life and unsupported — do not add them.
  - For the own-repo path this step is handled by `./create.sh auto` — skip it.
- [ ] **3. Run the helper** chosen in step 1:
  ```bash
  ./create.sh auto --repo <git-url>           # clone own repo into web/, then detect edition+version
  GITHUB_TOKEN=<pat> ./create.sh auto --repo <git-url>   # same, authenticated with a GitHub PAT
  ./create.sh auto                            # repo already cloned into web/ (detects edition+version)
  ./create.sh <edition> <version> --fresh     # scaffold fresh codebase (user confirmed in step 1)
  ```
  Add `--no-install` if the user only wants the stack configured/built without installing.
- [ ] **4. Handle auth**:
  - Mage-OS: nothing needed.
  - Magento / Adobe Commerce: composer against `repo.magento.com` needs the user's public/private auth keys. If composer fails with a 401, ask the user for their keys and configure `auth.json` for the `www-data` user in the php container (`/var/www/.composer/auth.json`).
- [ ] **5. Verify**: `docker compose ps` shows all services up; `docker logs -f ${APP_PREFIX}-php` prints "Installation complete!"; `http://127.0.0.1:${WEB_PORT}/` responds.
- [ ] **6. Report back**: site URL, admin URL + credentials (`admin` / `admin123`), DB host port (`${DB_PORT}`, creds `magento`/`magento`), the detected/selected edition+version, and the exact `.env` stack versions.

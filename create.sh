#!/usr/bin/env bash
#
# create.sh — AI-native helper: configure this docker stack for any
# Magento Open Source / Adobe Commerce / Mage-OS version and boot it.
#
# Usage:
#   ./create.sh magento 2.4.7-p5
#   ./create.sh mageos latest
#   ./create.sh auto                       # detect distro+version from existing web/
#   ./create.sh magento 2.4.4 --no-install   # only write .env + build images
#   ./create.sh mageos latest --fresh        # non-interactive: scaffold a fresh codebase
#   ./create.sh auto --repo <git-url>        # clone your own repo into web/, then detect
#                                            # (private repo? you'll get a masked PAT prompt;
#                                            #  empty repo? it's kept — the codebase gets
#                                            #  scaffolded into it, preserving .git)
#
# web/ is YOUR workspace: if you maintain custom code, clone your own repo into
# web/ BEFORE running this script. A fresh codebase is only scaffolded when
# web/ is empty and you confirm it (or pass --fresh).
#
# The dependency matrix below must stay in sync with docs/version-matrix.md.
set -euo pipefail
cd "$(dirname "$0")"

EDITION="${1:-}"
VERSION="latest"
NO_INSTALL=""
FRESH=""
GIT_REPO=""
die() { echo "error: $*" >&2; exit 1; }

while [ $# -gt 1 ]; do
  shift
  case "$1" in
    --no-install) NO_INSTALL=--no-install ;;
    --fresh)      FRESH=--fresh ;;
    --repo)       shift; GIT_REPO="${1:-}"; [ -n "$GIT_REPO" ] || die "--repo requires a git URL" ;;
    --repo=*)     GIT_REPO="${1#--repo=}" ;;
    --pat)        shift; GITHUB_TOKEN="${1:-}"; [ -n "${GITHUB_TOKEN:-}" ] || die "--pat requires a token (prefer the GITHUB_TOKEN env var — flags show up in shell history)" ;;
    --pat=*)      GITHUB_TOKEN="${1#--pat=}" ;;
    -*)           ;;
    *)            VERSION="$1" ;;
  esac
done

[ -n "$EDITION" ] || die "usage: ./create.sh <magento|mageos|auto> <version> [--no-install] [--fresh] [--repo <git-url>] [--pat <token>]"

# --- Optional: clone your own repo into web/ ----------------------------------
# --repo clones the user's own Magento codebase before anything else runs.
# Auth options for private repos (the PAT is never persisted anywhere):
#   1. masked prompt         — asked automatically on a TTY (HTTPS URLs only)
#   2. GITHUB_TOKEN env var  — for scripts/CI, not visible in history/ps
#   3. --pat <token>         — convenient, but shows up in shell history
#   4. no token              — falls back to your gh / ssh / credential-helper sign-in
if [ -n "$GIT_REPO" ]; then
  if [ -d web ] && [ -n "$(ls -A web 2>/dev/null)" ]; then
    die "--repo given but ./web is not empty — refusing to clone over existing files (rm -rf web first if you really want a fresh clone)"
  fi
  if [[ "$GIT_REPO" == https://* ]] && [ -z "${GITHUB_TOKEN:-}" ] && [ -t 0 ]; then
    echo "==> No GITHUB_TOKEN set — a PAT is only needed for private repos."
    echo "    (PAT input is hidden; neither value is written to .env, web/.git/config, or the command line)"
    read -r -p "    Git username (default: x-access-token; leave empty to use your gh/ssh/credential sign-in): " GIT_USERNAME
    if [ -n "$GIT_USERNAME" ]; then
      read -r -s -p "    GitHub PAT: " GITHUB_TOKEN
      echo
    fi
  fi
  echo "==> Cloning ${GIT_REPO} into ./web"
  # VS Code (and other IDEs) inject their own git credential helper via the
  # environment (GIT_CONFIG_* vars). Inside restricted terminals its askpass
  # socket is unreachable, which breaks BOTH the PAT flow and git's interactive
  # Username/Password prompt. Strip any injected helper so git always asks on
  # the TTY (or uses our askpass helper below).
  GIT_NO_IDE_HELPER=(env -u GIT_CONFIG_COUNT -u GIT_CONFIG_KEY_0 -u GIT_CONFIG_VALUE_0 -u SSH_ASKPASS
    git -c credential.helper=)
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    if [[ "$GIT_REPO" == https://* ]]; then
      # Hand the PAT to git through a throwaway GIT_ASKPASS helper instead of
      # embedding it in the URL: it never shows up in `ps`, never lands in
      # web/.git/config, and the helper file is deleted right after the clone.
      ASKPASS="$(mktemp "${TMPDIR:-/tmp}/git-askpass.XXXXXX")"
      trap 'rm -f "$ASKPASS"' EXIT
      cat > "$ASKPASS" <<'EOF'
#!/bin/sh
case "$1" in
  *sername*) printf '%s\n' "${GIT_ASKPASS_USER:-x-access-token}" ;;
  *)         printf '%s\n' "$GIT_ASKPASS_TOKEN" ;;
esac
EOF
      chmod 700 "$ASKPASS"
      GIT_ASKPASS="$ASKPASS" GIT_ASKPASS_USER="${GIT_USERNAME:-}" GIT_ASKPASS_TOKEN="$GITHUB_TOKEN" GIT_TERMINAL_PROMPT=0 "${GIT_NO_IDE_HELPER[@]}" clone "$GIT_REPO" web
      rm -f "$ASKPASS"
      trap - EXIT
    else
      echo "    NOTE: PAT ignored for non-HTTPS URL '${GIT_REPO}' — using your ssh/agent auth" >&2
      "${GIT_NO_IDE_HELPER[@]}" clone "$GIT_REPO" web
    fi
  else
    "${GIT_NO_IDE_HELPER[@]}" clone "$GIT_REPO" web
  fi
  unset GITHUB_TOKEN GIT_USERNAME  # don't let the credentials leak into docker compose / child processes
fi

# A repo cloned into web/ may be completely EMPTY (only .git). That repo is
# still the user's workspace: NEVER delete it to work around the missing
# composer.json — the Magento codebase gets scaffolded INTO it by the
# create-project step below (inside the php container), preserving .git.
ONLY_GIT=""
if [ -d web/.git ] && [ -z "$(ls -A web 2>/dev/null | grep -vx '.git')" ]; then
  ONLY_GIT=1
fi

# --- Auto-detect distro + version from an existing web/ codebase -------------
# Triggered by './create.sh auto'. Reads composer.json / composer.lock to find
# whether this is Mage-OS or Adobe Magento and which release line it runs.
# Exception: an empty cloned repo has nothing to detect from — keep it and ask
# which edition/version to scaffold into it.
if [ "$EDITION" = "auto" ]; then
  if [ -f web/composer.json ]; then
    if grep -q '"mage-os/' web/composer.json web/composer.lock 2>/dev/null; then
      EDITION=mageos
    elif grep -q '"magento/' web/composer.json web/composer.lock 2>/dev/null; then
      EDITION=magento
    else
      die "could not detect distro from web/composer.json — pass edition explicitly"
    fi

    DETECTED="$(grep -oE '"(mage-os|magento)/product-(community|enterprise)-edition"[^,]*"[0-9]+\.[0-9]+(\.[0-9]+)?(-p[0-9]+)?"' web/composer.json web/composer.lock 2>/dev/null \
      | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?(-p[0-9]+)?' | sort -V | tail -1 || true)"
    if [ -n "$DETECTED" ]; then
      echo "==> Detected ${EDITION} ${DETECTED} in ./web"
      VERSION="$DETECTED"
    else
      echo "==> Detected distro '${EDITION}' in ./web but no exact version — falling back to '${VERSION}'"
    fi
  elif [ -n "$ONLY_GIT" ]; then
    echo "==> ./web is an empty git repo (only .git) — nothing to auto-detect."
    echo "    Your repo stays untouched; the codebase will be scaffolded INTO it."
    if [ -t 0 ]; then
      read -r -p "    Edition [magento/mageos] (default: magento): " EDITION
      EDITION="${EDITION:-magento}"
      read -r -p "    Version (default: latest): " VERSION
      VERSION="${VERSION:-latest}"
    else
      die "running non-interactively — re-run with an explicit edition+version (your repo in ./web is kept): ./create.sh <magento|mageos> <version>"
    fi
  else
    die "'auto' requires an existing codebase in ./web (composer.json not found) — clone your repo first, or use './create.sh <magento|mageos> <version> --fresh'"
  fi
fi

# --- Resolve dependency matrix (keep in sync with docs/version-matrix.md) ----
case "$EDITION" in
  mageos)
    # Mage-OS has its own version numbers; each line tracks a Magento release.
    case "$VERSION" in
      latest|4.*|3.*)
        # Based on 2.4.9; versions follow Mage-OS's own tested services
        PHP_VERSION=8.4
        DB_IMAGE=mariadb:11.8
        SEARCH_IMAGE=opensearchproject/opensearch:3
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.2
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.*|1.3*)
        # Based on 2.4.8-p2 to 2.4.8-p5
        PHP_VERSION=8.4
        DB_IMAGE=mysql:8.4
        SEARCH_IMAGE=opensearchproject/opensearch:3
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.1
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      1.1*|1.2*)
        # Based on 2.4.8 and 2.4.8-p1
        PHP_VERSION=8.4
        DB_IMAGE=mysql:8.4
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.1
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      1.0.0|1.0.1)
        # Based on 2.4.6; Composer rejects PHP 8.3+
        PHP_VERSION=8.2
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=redis:7.0
        RABBITMQ_IMAGE=rabbitmq:3.13
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      1.0*)
        # Based on 2.4.7-p1 to 2.4.7-p4
        PHP_VERSION=8.3
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=redis:7.2
        RABBITMQ_IMAGE=rabbitmq:3.13
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      *)
        die "unknown mageos version '$VERSION' — add it to docs/version-matrix.md and this script"
        ;;
    esac
    ;;
  magento)
    case "$VERSION" in
      latest|2.4.9*|2.4.10*)
        # 2.4.10 is alpha-only so far; 'latest' installs the newest stable
        PHP_VERSION=8.5
        DB_IMAGE=mariadb:12.3
        SEARCH_IMAGE=opensearchproject/opensearch:3
        REDIS_IMAGE=valkey/valkey:9
        RABBITMQ_IMAGE=rabbitmq:4.3
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.8|2.4.8-p1|2.4.8-beta*)
        # OpenSearch 3 is supported from 2.4.8-p2
        PHP_VERSION=8.4
        DB_IMAGE=mysql:8.4
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.1
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.8*)
        # 2.4.8-p2 and later
        PHP_VERSION=8.4
        DB_IMAGE=mysql:8.4
        SEARCH_IMAGE=opensearchproject/opensearch:3
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.1
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.7-p[6-9]|2.4.7-p[1-9][0-9])
        # MariaDB 10.11 and Valkey are supported from 2.4.7-p6
        PHP_VERSION=8.3
        DB_IMAGE=mariadb:10.11
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.1
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.7*)
        # 2.4.7 to 2.4.7-p5
        PHP_VERSION=8.3
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=redis:7.2
        RABBITMQ_IMAGE=rabbitmq:3.13
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.6-p1[1-9])
        # MariaDB 10.11 and Valkey are supported from 2.4.6-p11
        PHP_VERSION=8.2
        DB_IMAGE=mariadb:10.11
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=valkey/valkey:8
        RABBITMQ_IMAGE=rabbitmq:4.1
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.6*)
        # 2.4.6 to 2.4.6-p10
        PHP_VERSION=8.2
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=opensearchproject/opensearch:2
        REDIS_IMAGE=redis:7.0
        RABBITMQ_IMAGE=rabbitmq:3.13
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.5*|2.4.4*)
        PHP_VERSION=8.1
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:7.17.29
        REDIS_IMAGE=redis:6.2
        RABBITMQ_IMAGE=rabbitmq:3.9
        MAGENTO_SEARCH_ENGINE=elasticsearch7
        ;;
      2.4.3*)
        PHP_VERSION=7.4
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:7.16.3
        REDIS_IMAGE=redis:6.0
        RABBITMQ_IMAGE=rabbitmq:3.8
        MAGENTO_SEARCH_ENGINE=elasticsearch7
        ;;
      2.4.[0-2]|2.4.[0-2]-*)
        PHP_VERSION=7.4
        DB_IMAGE=mysql:5.7
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:7.9.3
        REDIS_IMAGE=redis:5.0
        RABBITMQ_IMAGE=rabbitmq:3.8
        MAGENTO_SEARCH_ENGINE=elasticsearch7
        ;;
      2.3*)
        PHP_VERSION=7.3
        DB_IMAGE=mysql:5.7
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:6.8.23
        REDIS_IMAGE=redis:5.0
        RABBITMQ_IMAGE=rabbitmq:3.8
        MAGENTO_SEARCH_ENGINE=elasticsearch6
        ;;
      *)
        die "unknown magento version '$VERSION' — add it to docs/version-matrix.md and this script"
        ;;
    esac
    ;;
  *)
    die "edition must be 'magento' or 'mageos'"
    ;;
esac

# RabbitMQ support changed in patch releases that otherwise share a stack above
case "$EDITION $VERSION" in
  "magento 2.4.8-p5"|"magento 2.4.7-p10"|"magento 2.4.6-p15") RABBITMQ_IMAGE=rabbitmq:4.3 ;;
  "magento 2.4.7-p5"|"magento 2.4.6-p10")                     RABBITMQ_IMAGE=rabbitmq:4.1 ;;
  "magento 2.4.4"*)                                           RABBITMQ_IMAGE=rabbitmq:3.8 ;;
esac

echo "==> Stack for ${EDITION} ${VERSION}:"
echo "    PHP_VERSION=${PHP_VERSION}"
echo "    DB_IMAGE=${DB_IMAGE}"
echo "    SEARCH_IMAGE=${SEARCH_IMAGE}"
echo "    REDIS_IMAGE=${REDIS_IMAGE}"
echo "    RABBITMQ_IMAGE=${RABBITMQ_IMAGE}"
echo "    MAGENTO_SEARCH_ENGINE=${MAGENTO_SEARCH_ENGINE}"

# --- Refuse to boot one database engine on another engine's data --------------
# MySQL and MariaDB data directories are not interchangeable.
db_engine() { local i="${1%%:*}"; echo "${i##*/}"; }
OLD_DB_IMAGE="$(sed -n 's/^DB_IMAGE=//p' .env 2>/dev/null || true)"
if [ -n "$OLD_DB_IMAGE" ] && [ "$(db_engine "$OLD_DB_IMAGE")" != "$(db_engine "$DB_IMAGE")" ]; then
  PROJECT="$(docker compose config 2>/dev/null | sed -n 's/^name: //p')"
  DB_VOLUME="$(docker volume ls -q --filter "label=com.docker.compose.project=${PROJECT}" --filter "label=com.docker.compose.volume=dbdata")"
  if [ -n "$PROJECT" ] && [ -n "$DB_VOLUME" ]; then
    die "database volume '${DB_VOLUME}' was created for ${OLD_DB_IMAGE}, but this version uses ${DB_IMAGE}.
  .env was not changed. Export any data you need, then remove the old volumes and re-run:
      docker compose down -v    # DESTROYS the database and search data"
  fi
fi

# --- Write .env (preserve APP_PREFIX / ports) --------------------------------
touch .env
upsert_env() {
  if grep -q "^$1=" .env; then
    sed -i "s|^$1=.*|$1=$2|" .env
  else
    echo "$1=$2" >> .env
  fi
}
upsert_env PHP_VERSION "$PHP_VERSION"
upsert_env DB_IMAGE "$DB_IMAGE"
upsert_env SEARCH_IMAGE "$SEARCH_IMAGE"
upsert_env REDIS_IMAGE "$REDIS_IMAGE"
upsert_env RABBITMQ_IMAGE "$RABBITMQ_IMAGE"
upsert_env MAGENTO_SEARCH_ENGINE "$MAGENTO_SEARCH_ENGINE"

# --- Build --------------------------------------------------------------------
echo "==> Building containers"
docker compose build

if [ "$NO_INSTALL" = "--no-install" ]; then
  echo "==> --no-install given: stack configured and built, nothing installed."
  exit 0
fi

# --- web/ pre-flight ----------------------------------------------------------
# web/ is the user's workspace. If they maintain their own Magento repo, they
# must clone it into web/ BEFORE running this script. A repo that was cloned
# but is still EMPTY (only .git) is fine — the codebase is scaffolded into it
# below, keeping the repo intact.
if [ -d web ] && [ -n "$(ls -A web 2>/dev/null | grep -vx '.git')" ] && [ ! -f web/composer.json ]; then
  cat >&2 <<'EOF'
error: ./web exists but does not look like a Magento codebase (no composer.json).

  web/ is YOUR workspace. To use your own code:
      rm -rf web && ./create.sh auto --repo <your-magento-repo-url>
  (private repo? export GITHUB_TOKEN with a GitHub PAT, or use your gh/ssh sign-in)

  To scaffold a fresh codebase instead, remove web/ yourself and re-run with
  --fresh (or answer "fresh" at the prompt when web/ is absent):
      rm -rf web && ./create.sh <edition> <version> --fresh
EOF
  exit 1
fi

# --- Scaffold the codebase -----------------------------------------------------
if [ ! -f web/app/etc/env.php ] && [ ! -f web/composer.json ]; then
  case "$EDITION" in
    mageos)
      REPO_URL="https://repo.mage-os.org/"
      PACKAGE="mage-os/project-community-edition"
      ;;
    magento)
      REPO_URL="https://repo.magento.com/"
      PACKAGE="magento/project-community-edition"
      echo "    NOTE: repo.magento.com requires your own auth keys (public/private pair)."
      echo "    See https://experienceleague.adobe.com/en/docs/commerce-operations/installation-guide/composer"
      ;;
  esac
  CONSTRAINT="$PACKAGE"
  if [ "$VERSION" != "latest" ]; then
    CONSTRAINT="${PACKAGE}:${VERSION}"
  fi

  # Fresh install needs explicit consent — web/ is meant to be the user's own repo.
  # Exception: web/ containing only .git is a repo the user explicitly handed us
  # via --repo — scaffolding INTO that repo is exactly what they asked for.
  if [ "$FRESH" != "--fresh" ] && [ -z "$ONLY_GIT" ]; then
    if [ -t 0 ]; then
      echo "==> ./web is empty. How should the codebase get there?"
      echo "    [r] I have my own repo  — abort now; re-run with:"
      echo "        GITHUB_TOKEN=<pat> ./create.sh $EDITION $VERSION --repo <your-repo-url>"
      echo "        (or clone it yourself via gh/ssh, then re-run without --repo)"
      echo "    [f] Scaffold a FRESH ${CONSTRAINT} codebase (official composer create-project flow)"
      read -r -p "    Choose [r/f]: " answer
      case "$answer" in
        f|F|fresh) ;;
        *) die "aborted — clone your repo into ./web first, then re-run (or choose 'f')" ;;
      esac
    else
      die "no codebase in ./web and running non-interactively — clone your own repo into ./web first, or re-run with --fresh ONLY if the user explicitly asked for a brand-new codebase"
    fi
  fi

  mkdir -p web
  echo "==> Creating project: ${CONSTRAINT} (repo: ${REPO_URL})"
  [ -n "$ONLY_GIT" ] && echo "    Scaffolding into ./web — your cloned repo (.git) is preserved."
  # Official flow: composer create-project into web/ (Adobe/Mage-OS docs).
  # /var/www contains a mount-artefact 'lost+found' dir, so create into a temp
  # dir and move everything over. If web/ holds a cloned repo, its .git is not
  # part of the create-project output and is therefore left untouched.
  docker compose run --rm --no-deps php bash -lc \
    "composer create-project --repository-url=${REPO_URL} ${CONSTRAINT} /tmp/mage-src && shopt -s dotglob && mv /tmp/mage-src/* /var/www/ && rmdir /tmp/mage-src"
else
  echo "==> web/ already contains a codebase, skipping create-project (running composer install)"
  docker compose run --rm --no-deps php bash -lc "composer install"
fi

if [ -f web/nginx.conf.sample ] && [ ! -f web/nginx.conf ]; then
  cp -n web/nginx.conf.sample web/nginx.conf
  echo "==> Created web/nginx.conf from sample"
fi

# --- Boot ----------------------------------------------------------------------
echo "==> Starting stack (first boot runs the Magento installer, watch: docker logs -f \$(grep ^APP_PREFIX .env | cut -d= -f2)-php)"
docker compose up -d
docker compose ps

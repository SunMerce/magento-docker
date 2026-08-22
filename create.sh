#!/usr/bin/env bash
#
# create.sh — AI-native helper: configure this docker stack for any
# Magento Open Source / Adobe Commerce / Mage-OS version and boot it.
#
# Usage:
#   ./create.sh magento 2.4.7-p5
#   ./create.sh mageos latest
#   ./create.sh magento 2.4.4 --no-install   # only write .env + build images
#
# The dependency matrix below must stay in sync with docs/version-matrix.md.
set -euo pipefail
cd "$(dirname "$0")"

EDITION="${1:-}"
VERSION="${2:-latest}"
NO_INSTALL="${3:-}"

die() { echo "error: $*" >&2; exit 1; }

[ -n "$EDITION" ] || die "usage: ./create.sh <magento|mageos> <version> [--no-install]"

# --- Resolve dependency matrix (keep in sync with docs/version-matrix.md) ----
case "$EDITION" in
  mageos)
    # Mage-OS 1.x mirrors the Magento 2.4.7/2.4.8 tech stack
    PHP_VERSION=8.3
    DB_IMAGE=mysql:8.0
    SEARCH_IMAGE=opensearchproject/opensearch:2.12.0
    REDIS_IMAGE=redis:7.2
    MAGENTO_SEARCH_ENGINE=opensearch
    ;;
  magento)
    case "$VERSION" in
      latest|2.4.8*|2.4.7*)
        PHP_VERSION=8.3
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=opensearchproject/opensearch:2.12.0
        REDIS_IMAGE=redis:7.2
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.6*)
        PHP_VERSION=8.2
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=opensearchproject/opensearch:2.12.0
        REDIS_IMAGE=redis:7.0
        MAGENTO_SEARCH_ENGINE=opensearch
        ;;
      2.4.5*|2.4.4*)
        PHP_VERSION=8.1
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:7.17.15
        REDIS_IMAGE=redis:6.2
        MAGENTO_SEARCH_ENGINE=elasticsearch7
        ;;
      2.4.3*)
        PHP_VERSION=7.4
        DB_IMAGE=mysql:8.0
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:7.16.3
        REDIS_IMAGE=redis:6.0
        MAGENTO_SEARCH_ENGINE=elasticsearch7
        ;;
      2.4.[0-2]*)
        PHP_VERSION=7.4
        DB_IMAGE=mysql:5.7
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:7.9.3
        REDIS_IMAGE=redis:5.0
        MAGENTO_SEARCH_ENGINE=elasticsearch7
        ;;
      2.3*)
        PHP_VERSION=7.3
        DB_IMAGE=mysql:5.7
        SEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:6.8.23
        REDIS_IMAGE=redis:5.0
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

echo "==> Stack for ${EDITION} ${VERSION}:"
echo "    PHP_VERSION=${PHP_VERSION}"
echo "    DB_IMAGE=${DB_IMAGE}"
echo "    SEARCH_IMAGE=${SEARCH_IMAGE}"
echo "    REDIS_IMAGE=${REDIS_IMAGE}"
echo "    MAGENTO_SEARCH_ENGINE=${MAGENTO_SEARCH_ENGINE}"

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
upsert_env MAGENTO_SEARCH_ENGINE "$MAGENTO_SEARCH_ENGINE"

# --- Build --------------------------------------------------------------------
echo "==> Building containers"
docker compose build

if [ "$NO_INSTALL" = "--no-install" ]; then
  echo "==> --no-install given: stack configured and built, nothing installed."
  exit 0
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
      ;;
  esac
  CONSTRAINT="$PACKAGE"
  if [ "$VERSION" != "latest" ]; then
    CONSTRAINT="${PACKAGE}:${VERSION}"
  fi

  mkdir -p web
  echo "==> Creating project: ${CONSTRAINT} (repo: ${REPO_URL})"
  docker compose run --rm --no-deps php bash -lc \
    "composer create-project --repository-url=${REPO_URL} ${CONSTRAINT} /var/www"
else
  echo "==> web/ already contains a codebase, skipping create-project"
fi

if [ -f web/nginx.conf.sample ] && [ ! -f web/nginx.conf ]; then
  cp -n web/nginx.conf.sample web/nginx.conf
  echo "==> Created web/nginx.conf from sample"
fi

# --- Boot ----------------------------------------------------------------------
echo "==> Starting stack (first boot runs the Magento installer, watch: docker logs -f \$(grep ^APP_PREFIX .env | cut -d= -f2)-php)"
docker compose up -d
docker compose ps

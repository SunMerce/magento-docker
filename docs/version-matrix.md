# Magento / Mage-OS version → server dependency matrix

Recommended server dependencies per release line. This matrix powers `create.sh` and is the
reference AI agents must consult before configuring `.env`.

> Verify against the official Adobe system requirements
> (https://experienceleague.adobe.com/en/docs/commerce-operations/installation-guide/system-requirements)
> when a row looks stale, and update this file + `create.sh` together.

| Release line | PHP | Database | Search (`MAGENTO_SEARCH_ENGINE`) | Redis | RabbitMQ | Composer | Notes |
|---|---|---|---|---|---|---|---|
| **Mage-OS 1.x** | 8.3 | mysql:8.0 / mariadb:10.6 | opensearchproject/opensearch:2.12.0 (`opensearch`) | redis:7.2 | 3.13 | 2.7+ | Mirrors Magento 2.4.7/2.4.8 tech stack. Public repo, no auth. |
| **Magento 2.4.9** | 8.5 | mariadb:12.3 | opensearchproject/opensearch:3 (`opensearch`) | valkey/valkey:9 | 4.3 | 2.10 | Requires nginx 1.30. Redis is not supported; use Valkey 9. |
| **Magento 2.4.8** | 8.3 / 8.4 | mysql:8.0 / 8.4, mariadb:10.6 / 11.4 | opensearchproject/opensearch:2.12+ (`opensearch`) | redis:7.2 | 4.x | 2.8 | |
| **Magento 2.4.7** | 8.2 / 8.3 | mysql:8.0, mariadb:10.6 | opensearchproject/opensearch:2.12.0 (`opensearch`) or elasticsearch:8.11 (`elasticsearch8`) | redis:7.0+ | 3.13 | 2.7 | |
| **Magento 2.4.6** | 8.1 / 8.2 | mysql:8.0, mariadb:10.6 | opensearch:2.x (`opensearch`) or elasticsearch:8.x / 7.17 | redis:7.0 | 3.9 – 3.11 | 2.2 | |
| **Magento 2.4.5** | 8.1 | mysql:8.0, mariadb:10.4 | elasticsearch:7.17 (`elasticsearch7`) or opensearch:1.3 (`opensearch`) | redis:6.2 | 3.9 | 2.2 | |
| **Magento 2.4.4** | 8.1 | mysql:8.0, mariadb:10.4 | elasticsearch:7.16/7.17 (`elasticsearch7`) or opensearch:1.2+ (`opensearch`) | redis:6.2 | 3.8 | 2.1 – 2.2 | First PHP 8.1-only line. |
| **Magento 2.4.3** | 7.4 | mysql:8.0 | elasticsearch:7.16 (`elasticsearch7`) | redis:6.0 | 3.8 | 1.10 / 2.x | Last line supporting MySQL 8.0 without MariaDB. |
| **Magento 2.4.0 – 2.4.2** | 7.3 / 7.4 | mysql:5.7 / 8.0 | elasticsearch:7.9 (`elasticsearch7`) | redis:5.0 | 3.8 | 1.x | Composer 1 plugins; may need `composer self-update --1`. |
| **Magento 2.3.x** | 7.3 / 7.4 (2.3.7+) | mysql:5.7 | elasticsearch:6.8 (`elasticsearch6`) or 7.x for late patches | redis:5.0 | 3.7 / 3.8 | 1.x | EOL; only for legacy maintenance. |

## Defaults used by `create.sh`

| Request | PHP_VERSION | DB_IMAGE | SEARCH_IMAGE | REDIS_IMAGE | MAGENTO_SEARCH_ENGINE |
|---|---|---|---|---|---|
| `magento latest/2.4.9*` | 8.5 | mariadb:12.3 | opensearchproject/opensearch:3 | valkey/valkey:9 | opensearch |
| `mageos *`, `magento 2.4.8*/2.4.7*` | 8.3 | mysql:8.0 | opensearchproject/opensearch:2.12.0 | redis:7.2 | opensearch |
| `magento 2.4.6*` | 8.2 | mysql:8.0 | opensearchproject/opensearch:2.12.0 | redis:7.0 | opensearch |
| `magento 2.4.5*/2.4.4*` | 8.1 | mysql:8.0 | docker.elastic.co/elasticsearch/elasticsearch:7.17.15 | redis:6.2 | elasticsearch7 |
| `magento 2.4.3*` | 7.4 | mysql:8.0 | docker.elastic.co/elasticsearch/elasticsearch:7.16.3 | redis:6.0 | elasticsearch7 |
| `magento 2.4.[0-2]*` | 7.4 | mysql:5.7 | docker.elastic.co/elasticsearch/elasticsearch:7.9.3 | redis:5.0 | elasticsearch7 |
| `magento 2.3*` | 7.3 | mysql:5.7 | docker.elastic.co/elasticsearch/elasticsearch:6.8.23 | redis:5.0 | elasticsearch6 |

## Codebase sources

| Edition | composer create-project |
|---|---|
| Mage-OS | `composer create-project --repository-url=https://repo.mage-os.org/ mage-os/project-community-edition[:<version>] web` |
| Magento Open Source | `composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition:<version> web` (requires repo.magento.com auth keys) |
| Adobe Commerce | same as above with `magento/project-enterprise-edition:<version>` |

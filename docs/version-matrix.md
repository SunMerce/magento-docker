# Magento / Mage-OS version → server dependency matrix

Recommended server dependencies per release line. This matrix powers `create.sh` and is the
reference AI agents must consult before configuring `.env`.

> Verify against the official Adobe system requirements
> (https://experienceleague.adobe.com/en/docs/commerce-operations/installation-guide/system-requirements)
> when a row looks stale, and update this file + `create.sh` together.

| Release line | PHP | Database | Search (`MAGENTO_SEARCH_ENGINE`) | Redis / Valkey | RabbitMQ | Composer | Notes |
|---|---|---|---|---|---|---|---|
| **Mage-OS 3.x / 4.x** (latest: 4.2.0) | 8.3 / 8.4 / 8.5 | mariadb:11.4 / 11.8 | opensearch:3 (`opensearch`) | valkey:8 or redis:7.4 | 4.1 / 4.2 | 2.2+ | Based on Magento 2.4.9. Public repo, no auth. |
| **Mage-OS 1.1 – 2.x** | 8.2 / 8.3 / 8.4 | mysql:8.4, mariadb:11.4 | opensearch:3 from 1.3.0, opensearch:2 before (`opensearch`) | valkey:8 | 4.1 | 2.9+ | Based on Magento 2.4.8 to 2.4.8-p5. |
| **Mage-OS 1.0.x** | 8.2 (8.3 from 1.0.2) | mysql:8.0, mariadb:10.6 | opensearch:2 (`opensearch`) | redis:7.0 / 7.2 | 3.13 | 2.2+ | 1.0.0 – 1.0.1 are based on 2.4.6, 1.0.2 – 1.0.6 on 2.4.7. |
| **Magento 2.4.10** (alpha) | 8.5 | mariadb:12.3, mysql:8.4 | opensearch:3, 3.7 or newer (`opensearch`) | valkey:9 | 4.3 | 2.10.2+ | Pre-release: 2.4.10-alpha1 only. Not for production. |
| **Magento 2.4.9** (latest stable) | 8.5 | mariadb:12.3, mysql:8.4 | opensearch:3 (`opensearch`) | valkey:9 | 4.3 | 2.10 | Requires nginx 1.30. Redis is not supported; use Valkey 9. |
| **Magento 2.4.8** (latest: p5) | 8.3 / 8.4 | mysql:8.4, mariadb:11.4 (p5 also 11.8) | opensearch:3 from p2, opensearch:2.19 before (`opensearch`) | valkey:8 | 4.1 (p5: 4.3) | 2.9.3+ | |
| **Magento 2.4.7** (latest: p10) | 8.2 / 8.3 | mariadb:10.11 from p6; mariadb:10.6 before; mysql:8.0 up to p9 | opensearch:2 (`opensearch`); p10 also opensearch:3 | valkey:8 from p6; redis:7.2 up to p9 | 4.1 (p10: 4.3); 3.13 before p5 | 2.9.3+ | |
| **Magento 2.4.6** (latest: p15) | 8.1 / 8.2 | mariadb:10.11 from p11; mariadb:10.6 before; mysql:8.0 up to p14 | opensearch:2 (`opensearch`); p15 also opensearch:3 | valkey:8 from p11; redis:7.0 / 7.2 up to p14 | 4.1 (p15: 4.3); 3.x before p10 | 2.2.26+ | Regular support ended August 2026. |
| **Magento 2.4.5** | 8.1 | mysql:8.0, mariadb:10.4 | elasticsearch:7.17 (`elasticsearch7`) or opensearch:1.3 (`opensearch`) | redis:6.2 | 3.9 | 2.2 | |
| **Magento 2.4.4** | 8.1 | mysql:8.0, mariadb:10.4 | elasticsearch:7.16/7.17 (`elasticsearch7`) or opensearch:1.2+ (`opensearch`) | redis:6.2 | 3.8 | 2.1 – 2.2 | First PHP 8.1-only line. |
| **Magento 2.4.3** | 7.4 | mysql:8.0 | elasticsearch:7.16 (`elasticsearch7`) | redis:6.0 | 3.8 | 1.10 / 2.x | Last line supporting MySQL 8.0 without MariaDB. |
| **Magento 2.4.0 – 2.4.2** | 7.3 / 7.4 | mysql:5.7 / 8.0 | elasticsearch:7.9 (`elasticsearch7`) | redis:5.0 | 3.8 | 1.x | Composer 1 plugins; may need `composer self-update --1`. |
| **Magento 2.3.x** | 7.3 / 7.4 (2.3.7+) | mysql:5.7 | elasticsearch:6.8 (`elasticsearch6`) or 7.x for late patches | redis:5.0 | 3.7 / 3.8 | 1.x | EOL; only for legacy maintenance. |

## Defaults used by `create.sh`

Sources, last checked 2026-12-25: Adobe system requirements,
[Mage-OS system requirements](https://devdocs.mage-os.org/docs/main/system-requirements), and the database
versions each release's installer accepts (`app/etc/di.xml`).

| Request | PHP_VERSION | DB_IMAGE | SEARCH_IMAGE | REDIS_IMAGE | RABBITMQ_IMAGE | MAGENTO_SEARCH_ENGINE |
|---|---|---|---|---|---|---|
| `mageos latest/4.*/3.*` | 8.4 | mariadb:11.8 | opensearchproject/opensearch:3 | valkey/valkey:8 | rabbitmq:4.2 | opensearch |
| `mageos 2.*/1.3*` | 8.4 | mysql:8.4 | opensearchproject/opensearch:3 | valkey/valkey:8 | rabbitmq:4.1 | opensearch |
| `mageos 1.1*/1.2*` | 8.4 | mysql:8.4 | opensearchproject/opensearch:2 | valkey/valkey:8 | rabbitmq:4.1 | opensearch |
| `mageos 1.0.2 – 1.0.6` | 8.3 | mysql:8.0 | opensearchproject/opensearch:2 | redis:7.2 | rabbitmq:3.13 | opensearch |
| `mageos 1.0.0/1.0.1` | 8.2 | mysql:8.0 | opensearchproject/opensearch:2 | redis:7.0 | rabbitmq:3.13 | opensearch |
| `magento latest/2.4.9*/2.4.10*` | 8.5 | mariadb:12.3 | opensearchproject/opensearch:3 | valkey/valkey:9 | rabbitmq:4.3 | opensearch |
| `magento 2.4.8-p2` and later | 8.4 | mysql:8.4 | opensearchproject/opensearch:3 | valkey/valkey:8 | rabbitmq:4.1 | opensearch |
| `magento 2.4.8/2.4.8-p1` | 8.4 | mysql:8.4 | opensearchproject/opensearch:2 | valkey/valkey:8 | rabbitmq:4.1 | opensearch |
| `magento 2.4.7-p6` and later | 8.3 | mariadb:10.11 | opensearchproject/opensearch:2 | valkey/valkey:8 | rabbitmq:4.1 | opensearch |
| `magento 2.4.7` to `2.4.7-p5` | 8.3 | mysql:8.0 | opensearchproject/opensearch:2 | redis:7.2 | rabbitmq:3.13 | opensearch |
| `magento 2.4.6-p11` and later | 8.2 | mariadb:10.11 | opensearchproject/opensearch:2 | valkey/valkey:8 | rabbitmq:4.1 | opensearch |
| `magento 2.4.6` to `2.4.6-p10` | 8.2 | mysql:8.0 | opensearchproject/opensearch:2 | redis:7.0 | rabbitmq:3.13 | opensearch |
| `magento 2.4.5*/2.4.4*` | 8.1 | mysql:8.0 | docker.elastic.co/elasticsearch/elasticsearch:7.17.29 | redis:6.2 | rabbitmq:3.9 | elasticsearch7 |
| `magento 2.4.3*` | 7.4 | mysql:8.0 | docker.elastic.co/elasticsearch/elasticsearch:7.16.3 | redis:6.0 | rabbitmq:3.8 | elasticsearch7 |
| `magento 2.4.0/2.4.1/2.4.2` | 7.4 | mysql:5.7 | docker.elastic.co/elasticsearch/elasticsearch:7.9.3 | redis:5.0 | rabbitmq:3.8 | elasticsearch7 |
| `magento 2.3*` | 7.3 | mysql:5.7 | docker.elastic.co/elasticsearch/elasticsearch:6.8.23 | redis:5.0 | rabbitmq:3.8 | elasticsearch6 |

RabbitMQ exceptions: `2.4.8-p5`, `2.4.7-p10` and `2.4.6-p15` use `rabbitmq:4.3`; `2.4.7-p5` and `2.4.6-p10` use
`rabbitmq:4.1`; `2.4.4*` uses `rabbitmq:3.8`.

## Codebase sources

| Edition | composer create-project |
|---|---|
| Mage-OS | `composer create-project --repository-url=https://repo.mage-os.org/ mage-os/project-community-edition[:<version>] web` |
| Magento Open Source | `composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition:<version> web` (requires repo.magento.com auth keys) |
| Adobe Commerce | same as above with `magento/project-enterprise-edition:<version>` |

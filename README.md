# Magento2 Docker Compose
## Minimal docker setup
Only comes with essential components to get magento running, perfect for new developer with a linux machine

## 🤖 AI Native
This repo ships agent files so you can use AI agent (Copilot, Cursor, Claude, etc.) to create docker environments and a magento store easily. Just ask something like:

`Create latest Mage-OS`

`Spin up Magento 2.4.7-p5`

`Switch this project to Magento 2.4.6`

The agent picks the recommended server dependencies (PHP, MySQL/MariaDB, OpenSearch/Elasticsearch, Redis/Valkey, RabbitMQ) from [docs/version-matrix.md](docs/version-matrix.md), writes them to `.env`, scaffolds the codebase, builds and boots the stack.

* [AGENTS.md](AGENTS.md) — operating manual for AI agents (workflows, rules, pitfalls)
* [.github/copilot-instructions.md](.github/copilot-instructions.md) — repo rules for GitHub Copilot
* [.github/prompts/spinup.prompt.md](.github/prompts/spinup.prompt.md) — reusable `/spinup` prompt
* [create.sh](create.sh) — deterministic helper the agent (or you) runs: `./create.sh magento 2.4.7-p5` or `./create.sh mageos latest`
* [docs/version-matrix.md](docs/version-matrix.md) — version → dependency matrix

> [!NOTE]
> If you use AI, above is all you need to know. If you choose to setup manually or want to learn more, continue reading.

### Bring your own code vs fresh install

`web/` is your workspace. Before spinning up:

* **You maintain your own Magento code** → let the script clone it: `./create.sh auto --repo <your-repo-url>`. Private repo? Run it and **type your GitHub PAT at the masked prompt** (input hidden), or pre-export it: `GITHUB_TOKEN=<pat> ./create.sh auto --repo <url>`; without a token it falls back to your gh/SSH sign-in. The PAT is fed to git through a temporary `GIT_ASKPASS` helper — it never ends up in `.env`, `web/.git/config`, or the process list. The script then detects the distro (Mage-OS vs Adobe) and version from your `composer.json`/`composer.lock`, picks the matching server dependencies, then runs `composer install` and the Magento installer against your code.
* **You just want a stock instance** → `./create.sh <edition> <version> --fresh` scaffolds a brand-new codebase using the official Adobe / Mage-OS `composer create-project` flow.

The script refuses to touch a `web/` folder that is neither empty nor a Magento codebase, so your work can't be overwritten.

## Requirement
* docker engine https://docs.docker.com/engine/install/ (not docker desktop)
* docker compose https://docs.docker.com/compose/install/linux/

## Installtion
1. clone or download this repo to a project folder
```
cd ~
git clone https://github.com/SunMerce/magento-docker myapp
```
2. in the project folder, clone or download magento into a web folder
```
cd myapp
git clone https://github.com/mage-os/mageos-magento2 web
```
3. create nginx config file
```
cp -n web/nginx.conf.sample web/nginx.conf
```
4. build docker containers
```
docker compose build
```
5. run docker containers
```
docker compose up
```

now you can access your magento in your browser, by default the url will be [http://127.0.0.1:81/](http://127.0.0.1:81/)

## FAQ
### Is it Linux only?
It technically would run in other operating system as well, but this project does not contain the optimizing options tailered for other system. You may experience suboptimal performance. I strongly recommend developers migrate to a linux based system for magento development.
### How do I run magento cli?
Simply attach the php container with running this command in terminal `docker exec -it ma-php bash` (replace ma with your own project prefix if changed), then you can run any `bin/magento` or `composer` command in the php container
### How do I manage mysql DB
Install mysql workbench, in the workbench, add a new connection to the magento db. the default port is 3316, default db/user/password are all `magento`
You can also use the client in the php container: `docker compose exec php mysql -h db -u magento -pmagento magento`
### How do I use the message queue
New installs are connected to RabbitMQ automatically (host `queue`, user/password `magento`). List the queues with `docker compose exec queue rabbitmqctl list_queues`, and process messages with `docker compose exec php bin/magento queue:consumers:start <consumer>` (see `queue:consumers:list` for names)
### How do I run a local domain and/or HTTPS
If you prefer having a domain or SSL for local developemtn, use a reverse proxy. I find caddy works great for me.
After you have reverse proxy pointing to the ip+port, update base url to the local domain in core_config_data table
### How do I setup multiple magento instances for my different clients/projects
In each of your project, modify the .env file to give the project a unique prefix and a set of unique port numbers
### How to send email / configure SMTP
I recommend using a free developer tool like https://mailtrap.io, get SMTP credentails from your account, and configure in magento admin [SMTP section](https://experienceleague.adobe.com/en/docs/commerce-admin/systems/communications/email-communications)
### This docker compose is way too simplified, I need a lot more component to meet my needs
Checkout the one from Mark https://github.com/markshust/docker-magento

## Final
This project tries to build magento docker in the most generic way possible, it does not come with much helper tools. it is recommmended for developers to get familiar gradually with docker commands, managing containers along with using this project for your magento development.

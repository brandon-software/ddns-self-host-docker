# ddns-namecheap

Mini project: containerized Dynamic DNS updater for NameCheap plus Nginx reverse-proxy example.

Overview
- Runs a small container that polls the public IP and updates NameCheap via their dynamic DNS update URL.
- Nginx acts as the reverse proxy for containerized services and holds TLS certs.

Quick start (execute on the Docker host machine)

1. Copy the example env file and fill in your NameCheap DDNS password (perform these steps on the Docker host machine where the Compose file lives):

```sh
cd /path/to/game-prototype-lab/servers/ddns-self-host-docker   # Docker host path
cp .env.example .env
# edit .env and set NAMECHEAP_PASSWORD, NAMECHEAP_DOMAIN, NAMECHEAP_HOST
```

2. Build and start services (run these commands on the Docker host machine):

```sh
docker compose up -d --build
```

3. Check logs (on the Docker host):

```sh
docker compose logs -f ddns
docker compose logs -f nginx
```

Verification script (run on Docker host)

This repo includes a small verification script to validate environment, volumes, and container status.

Location on Docker host: `servers/ddns-self-host-docker/scripts/verify_deployment.sh`

Run it on the Docker host:

```sh
cd /path/to/game-prototype-lab/servers/ddns-self-host-docker
./scripts/verify_deployment.sh
```


Files and where to run/configure
- `docker-compose.yml` (run on the Docker host machine at `servers/ddns-self-host-docker/docker-compose.yml`) — runs the `ddns` updater container, `nginx` reverse-proxy, and the `whoami` example service.
- `ddns/Dockerfile` and `ddns/update.sh` (these are built into the `ddns` container; build and run on the Docker host via Compose). The updater stores `last_ip` on the host-mounted volume at `./ddns/data/last_ip` on the Docker host.
- `nginx/conf.d/default.conf` (edit this file on the Docker host; it is mounted into the `nginx` container from `./nginx/conf.d/`) — replace `server_name` and place TLS certs on the Docker host in `./nginx/certs/`.
- `systemd/*.service` files:
  - `systemd/autossh-home-to-vps.service` — install on the HOME SERVER (the machine behind CGNAT that opens an outbound SSH tunnel to the VPS).
  - `systemd/certbot-renew.service` and `systemd/certbot-renew.timer` — install on the VPS if you terminate TLS there; if you run Certbot on the Docker host instead, install them on the Docker host.
- `.env.example` — copy to `.env` on the Docker host; do NOT commit `.env` into git.

Security
- Do not commit `.env` (the repo `.gitignore` excludes it). Use Docker secrets or an OS secret store for production.

Mermaid architecture diagrams

```mermaid
flowchart LR
  Internet ---|HTTP/HTTPS| Nginx["Nginx Reverse Proxy (container)"]
  Nginx --> App["App container(s)"]
  Updater["DDNS Updater (container)"] ---|calls| NameCheapAPI[("NameCheap Dynamic DNS API")]
  Updater ---|queries| Internet
  style Updater stroke:#0066cc,stroke-width:2px
  style Nginx stroke:#2b8a3e,stroke-width:2px
```

See also (public projects and tools)

- linuxserver/ddclient (Docker image): https://hub.docker.com/r/linuxserver/ddclient
- oznu/docker-ddns (GitHub): https://github.com/oznu/docker-ddns
- acmesh-official/acme.sh (ACME client): https://github.com/acmesh-official/acme.sh
- Traefik docs (ACME integration): https://doc.traefik.io/traefik/https/acme/

Notes & next steps
- If your ISP uses CGNAT (residential AT&T possible), you likely do not have a public IPv4 and NameCheap HTTP-01 + direct port mapping will fail. Consider Cloudflare Tunnel, a VPS reverse proxy, or DNS-01 cert issuance via a DNS provider that exposes an API.
- Optionally rework updater to use Docker secrets and stricter restart/healthcheck semantics.

How to initialize this sub-repo

```sh
cd servers/ddns-namecheap
git init
git add .
git commit -m "Initial ddns-namecheap skeleton"
```

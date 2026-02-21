# OS-specific Implementation Plan — Windows vs Linux

This document provides step-by-step, side-by-side instructions for deploying the `ddns-namecheap` Dockerized mini-project on Windows and Linux hosts. It assumes the project files live in `servers/ddns-namecheap`.

## High-level goals (both OSes)
- Run the DDNS updater container which polls the external IP and updates NameCheap via the dynamic DNS URL.
- Run Nginx as the public reverse proxy, mapping ports 80/443 and proxying to internal containers.
- Securely store the NameCheap password (Docker secret, OS secret store, or protected `.env`).

## Preparatory checks (both)
1. Confirm Docker and Docker Compose are installed and working.
2. Confirm outbound HTTPS to `https://api.ipify.org` and access to NameCheap update URL.
3. Confirm you have the NameCheap Dynamic DNS password for the host record.

## Side-by-side steps

### 1) Deploy files (execute on the Docker host machine)

- Linux (Ubuntu/CentOS) — actions on the Docker host at `/path/to/game-prototype-lab/servers/ddns-self-host-docker`:
  1. Copy `.env.example` to `.env` and set `NAMECHEAP_PASSWORD`, `NAMECHEAP_DOMAIN`, `NAMECHEAP_HOST` on the Docker host.
  2. Run on the Docker host: `docker compose up -d --build`.

- Windows (Windows Server / Docker Desktop) — actions on the Docker host (Windows machine running Docker):
  1. Copy `.env.example` to `.env` and set the same variables using a secure editor.
  2. Run in PowerShell on the Docker host:

```powershell
cd C:\path\to\game-prototype-lab\servers\ddns-self-host-docker
docker compose up -d --build
```

Notes:
- On Windows, prefer PowerShell with Administrator privileges if mapping privileged ports.
- On Linux you may run Compose as a non-root user with Docker group permissions.

### 2) Secrets handling

- Linux:
  - For simple setups, keep `.env` and ensure `chmod 600 .env` and that `.env` is in `.gitignore`.
  - For production, create Docker secrets: `echo "your_pw" | docker secret create namecheap_ddns_password -` and reference via a Compose stack (Swarm) or mount at runtime.

- Windows:
  - Use Windows Credential Manager or use an environment variable in the service management wrapper.
  - Avoid plaintext in source-controlled files; use a `.env` with NTFS permissions restricted to the service account.

### 3) Firewalls and ports

- Linux (Ubuntu):
  - If `ufw` enabled: `sudo ufw allow 80,443/tcp` then `sudo ufw reload`.
  - If `firewalld`: `sudo firewall-cmd --add-service=http --add-service=https --permanent && sudo firewall-cmd --reload`.

- CentOS/RHEL with SELinux:
  - Same `firewalld` commands.
  - If necessary, allow httpd to make network connections: `sudo setsebool -P httpd_can_network_connect on`.

- Windows:
  - Open Windows Defender Firewall inbound rules for TCP 80 and 443 or allow the Docker daemon to bind those ports.
  - If using a third-party firewall, mirror equivalent rules.

### 4) Service management and startup on boot

- Linux (recommended): systemd + Docker Compose
  1. Create a unit `/etc/systemd/system/ddns-stack.service` with ExecStart=`/usr/bin/docker compose -f /path/to/docker-compose.yml up -d` and ExecStop to bring it down. (Keep unit simple; package managers for Compose users vary.)
  2. `sudo systemctl daemon-reload && sudo systemctl enable --now ddns-stack.service`.

  Example unit snippet:

  ```ini
  [Unit]
  Description=ddns-namecheap docker-compose
  After=docker.service
  Requires=docker.service

  [Service]
  Type=oneshot
  RemainAfterExit=yes
  WorkingDirectory=/opt/ddns-namecheap
  ExecStart=/usr/bin/docker compose up -d
  ExecStop=/usr/bin/docker compose down

  [Install]
  WantedBy=multi-user.target
  ```

- Windows (recommended): Task Scheduler wrapper or NSSM
  - Option A — Task Scheduler:
    1. Create a scheduled task that runs at startup: `Program/script: powershell.exe` with `-NoProfile -ExecutionPolicy Bypass -Command "cd 'C:\path\to\servers\ddns-namecheap'; docker compose up -d"`.
    2. Configure 'Run with highest privileges' and appropriate user account.

  - Option B — NSSM (wrap Compose in Windows service):
    1. Install NSSM, then `nssm install ddns-stack "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe" "-NoProfile -ExecutionPolicy Bypass -File C:\path\to\start-compose.ps1"`.

  Note: Docker Desktop on Windows typically starts automatically; Compose services with `restart` policy will remain.

### 5) ACME / TLS issuance

- If host has publicly reachable IPv4 and port 80/443 forwarded:
  - Use Certbot (webroot) or run a Certbot container to perform HTTP-01 challenge. Configure Nginx to serve `/.well-known/acme-challenge/` from webroot shared with Certbot container.

- If ports blocked or CGNAT:
  - Use DNS-01 (requires DNS provider API to create TXT records). NameCheap's DNS-01 API is limited; consider migrating DNS to a provider with API (Cloudflare) or use Cloudflare Tunnel / VPS proxy.

### 6) Monitoring and logging

- Linux:
  - Use `docker compose logs -f ddns` and `docker compose logs -f nginx`.
  - Add a small systemd service to rotate or forward logs if required.

- Windows:
  - Use `docker compose logs` and configure Event Viewer entries if using NSSM or Task Scheduler wrappers.

### 7) Troubleshooting checklist (both)
- Verify public IP: `curl -s https://api.ipify.org`.
- Confirm DNS A record: `dig +short NAME.HOSTNAME`.
- Check ddns container logs for provider response.
- Use external port checkers to confirm 80/443 reachability.
- If ACME fails, inspect Nginx access logs for challenge requests.

## Example commands

- Start services (POSIX):
  ```sh
  cd /path/to/servers/ddns-namecheap
  docker compose up -d --build
  ```

- Start services (Windows PowerShell):
  ```powershell
  cd C:\path\to\servers\ddns-namecheap
  docker compose up -d --build
  ```

## Next steps after deployment
- Replace `nginx/conf.d/default.conf` server_name and place TLS certs in `nginx/certs/` or automate with Certbot.
- Harden updater to use Docker secrets and limit frequency. Add healthcheck to `docker-compose.yml` if desired.

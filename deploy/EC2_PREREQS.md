# Deploying Plate on AWS EC2 - prerequisites

Docker Compose, OSS mode, Authentik disabled. The web container serves the shell on :80,
the Assure iframe on :3003 and the assistant iframe on :3006, and proxies every API.

## AWS

- [ ] EC2 instance with at least 2 vCPU / 8 GB RAM (e.g. `t3.large`, or `t4g.large` for Graviton; images are multi-arch)
- [ ] 30 GB gp3 root volume (Postgres and Docker layers)
- [ ] Amazon Linux 2023 or Ubuntu 22.04+
- [ ] Elastic IP attached (keeps `PLATE_PUBLIC_HOST` stable)
- [ ] Security group inbound: 22, 80, 3003 and 3006 from your IP/CIDR only, never `0.0.0.0/0` (auth is off)
- [ ] Security group outbound: internet access (GHCR, Docker Hub, LLM APIs)
- [ ] Optional: EBS snapshot schedule for the Postgres volume

## Host software

- [ ] Docker Engine installed
- [ ] Docker Compose v2 plugin (`docker compose version`)
- [ ] git
- [ ] Docker enabled at boot (`sudo systemctl enable --now docker`)
- [ ] Your user in the `docker` group

## Images

- [ ] All 10 `ghcr.io/plate-platform/plate-*` images published by the `Publish images` workflow
- [ ] Each package set to public in the org's package settings, or `docker login ghcr.io` with a PAT that has `read:packages`

## Configuration (`.env`)

- [ ] `PLATE_PUBLIC_HOST=http://<elastic-ip-or-dns>` (scheme and host only, no port)
- [ ] `PLATE_HTTP_PORT=80`
- [ ] `POSTGRES_PASSWORD` changed from the default
- [ ] `COST_API_S2S_TOKEN` changed from the default
- [ ] At least one LLM key: `GEMINI_API_KEY`, `ANTHROPIC_API_KEY` or `OPENAI_API_KEY`
- [ ] Optional: `GITHUB_TOKEN`, `GITEA_URL`, `GITEA_TOKEN`
- [ ] Optional: kubeconfig mount on `workloads-api` (without it, Kubernetes features are unavailable)

## Deploy

```bash
git clone --depth 1 https://github.com/plate-platform/plate-platform.git && cd plate-platform
cp .env.example .env && $EDITOR .env
docker compose up -d
docker compose ps
```

## Verify

- [ ] `docker compose ps` shows every service `healthy` or `running`
- [ ] `http://<elastic-ip>/` loads the shell
- [ ] `http://<elastic-ip>/assure/test-projects` shows the Assure page inside the shell
- [ ] `http://<elastic-ip>/ai-chat` shows the Plate Assistant with a green status dot
- [ ] `http://<elastic-ip>:3006/_api/chat/health` reports `mcp.ready: true`
- [ ] `http://<elastic-ip>/_api/origin/health` returns OK
- [ ] Browser console shows no failed `remoteEntry.js` requests

## Later

- [ ] HTTPS (domain + Caddy, or ALB + ACM)
- [ ] Enable Authentik and set `auth.enabled: true` in `deploy/compose/config/*.yaml` plus `AUTH_*` in the shell config

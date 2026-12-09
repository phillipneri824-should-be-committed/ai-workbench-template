# 06: Multi-container environments (Docker Compose)

Sources: [compose concept](https://docs.nvidia.com/ai-workbench/concepts/compose-concept),
[compose reference](https://docs.nvidia.com/ai-workbench/reference/projects/compose-reference),
[compose patterns](https://docs.nvidia.com/ai-workbench/reference/projects/compose-patterns-reference),
[CLI reference](https://docs.nvidia.com/ai-workbench/reference/user-interface/cli).

## When to use compose

The project container is for code, tools, and interactive work. Use compose for **supporting
services** that don't belong in it, such as inference APIs and NIMs, vector databases, databases,
queues, monitoring, and full RAG pipelines. Compose services always run alongside the single project
container, never instead of it.

Limits: every service runs on **the same host**, since compose is not a distributed orchestrator.
Volume, model, and database data is **not versioned or backed up**. NIM images are often 10 to 20
GB or more, so check disk space first.

## Where the file goes

- File names: `compose.yaml`, `compose.yml`, `docker-compose.yml`, `docker-compose.yaml`.
- AI Workbench searches the **repo root first, then `deploy/`**. Prefer one of these locations over the
  spec path field, whose spelling the docs disagree on (see 02-spec-yaml).
- **Docker Compose v2 syntax.** **The CLI `compose` commands require Docker. Podman is not
  supported for them.**
- This template keeps an example at
  [`examples/compose.example.yaml`](examples/compose.example.yaml). The example name is
  deliberately not one AI Workbench auto-detects. Copy it to `compose.yaml` to enable it.

## AI Workbench-specific conventions

| Concern | Rule |
|---|---|
| Proxy for web services | Set `NVWB_TRIM_PREFIX=true` in the service's `environment` and publish the port (`ports: ['5678:5678']`). `PROXY_PREFIX` is injected automatically. |
| Project env vars and secrets | Interpolate: `- MY_VAR=${MY_VAR}`. AI Workbench passes configured values in at start. |
| Secrets as files | `secrets: [NAME]` on the service, plus a top-level `secrets: {NAME: {environment: "HOME"}}`. The literal `"HOME"` is required, and AI Workbench replaces it at runtime. The value appears at `/run/secrets/NAME`. |
| Shared data with the project container | AI Workbench creates **`/nvwb-shared-volume`** in every container. Watch file permissions if services run as different users. |
| Bind mounts | Not managed by AI Workbench. Write paths directly, relative to the project or absolute. |
| External volumes | Create them first (`docker volume create nim_cache`) and mark them `external: true`. |
| Optional services | Use `profiles:`. Services without a profile always run. Select profiles in the UI or with `nvwb-cli compose up --profile <p>`. |

## GPUs in compose

Request GPUs per service with `runtime: nvidia` and
`deploy.resources.reservations.devices: [{driver: nvidia, count: N | device_ids: ['0'], capabilities: [gpu]}]`.

- Use `device_ids` to pin services to specific GPUs so they don't compete. IDs match `nvidia-smi` indices.
- Multi-GPU services usually need `shm_size` (for example, `20gb`).
- AI Workbench rejects over-allocation. **If the project container already holds GPUs that a service
  needs, the stack fails to start.** Plan the split. A common setup gives the project container
  `gpu.requested: 0` and gives inference services the GPUs.
- Set `deploy.resources.limits` (CPU and memory) on inference services so they can't starve the host.

## Reliability

- Add a `healthcheck` to every critical service. Use `depends_on: {svc: {condition: service_healthy}}`
  for ordering, and a generous `start_period` for slow model loads. NVIDIA's NIM example uses
  `start_period: 10m` and `retries: 100`.
- Services reach each other by service name, such as `http://backend:8080`, using **container**
  ports.
- Pin image tags. The compose file is versioned, but the images it pulls are not.

## Operating it (host mode)

```bash
NVWB=~/.nvwb/bin/nvwb-cli; C=local; P=/abs/path/to/project
$NVWB compose up     -c $C -p $P --profile gpu-service
$NVWB compose status -c $C -p $P -o json
$NVWB compose logs   -c $C -p $P
$NVWB compose down   -c $C -p $P
```

In container mode, edit `compose.yaml` and ask the user to restart the compose application.

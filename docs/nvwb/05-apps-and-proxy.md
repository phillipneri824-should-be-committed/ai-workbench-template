# 05: Applications, the proxy, and IDEs

Sources: [applications](https://docs.nvidia.com/ai-workbench/concepts/application-concept),
[apps reference](https://docs.nvidia.com/ai-workbench/reference/applications-reference),
[spec: app fields](https://docs.nvidia.com/ai-workbench/reference/projects/spec#project-app-information),
[custom app walkthrough](https://docs.nvidia.com/ai-workbench/quickstart/quickstart-custom-app),
[reverse proxy](https://docs.nvidia.com/ai-workbench/reference/workbench-application/proxy),
[IDEs overview](https://docs.nvidia.com/ai-workbench/how-to/ides/ide-overview), [VS Code](https://docs.nvidia.com/ai-workbench/how-to/ides/vs-code).

## Classes

| Class | What | Needs |
|---|---|---|
| `webapp` | Browser UI or API in the project container, reached through the proxy | start/stop commands, port, URL or URL command |
| `process` | Background job with no UI (training run, pipeline) | start/stop commands. `process_options.wait_until_finished` (the CLI always waits) |
| `native` | Host application attached to the container (VS Code, Cursor) | added from the Desktop App or CLI |
| compose app | Services in `compose.yaml` | see 06-compose |

Apps that come with the base image live in `environment.base.apps` and are overwritten on base
updates. **Your apps go in `execution.apps`.**

## App fields

| Field | Rule |
|---|---|
| `name` | Shown in the UI. Used with `nvwb-cli start <name>`. |
| `type` | Built-in type such as `jupyterlab` or `tensorboard`, or `custom` |
| `class` | `webapp`, `process`, or `native` |
| `start_command` | **Must not block.** Background the server or use a self-daemonizing command. |
| `health_check_command` | Exit 0 means healthy. AI Workbench polls it up to `timeout_seconds` (1 to 3599, default 60). |
| `stop_command` | Stops the app gracefully |
| `user_msg` | Optional. For a webapp, `{{URL}}` is replaced with the app URL. |
| `webapp_options` | `autolaunch`, `port` (string), `proxy.trim_prefix`, and either `url` or `url_command` |

Example custom app (the pattern from NVIDIA's Gradio walkthrough). See
[`examples/custom-webapp.spec-snippet.yaml`](examples/custom-webapp.spec-snippet.yaml):

```yaml
execution:
  apps:
  - name: simple-gradio
    type: custom
    class: webapp
    start_command: cd /project/code && PROXY_PREFIX=$PROXY_PREFIX python3 app.py
    health_check_command: curl -f "http://localhost:8080/"
    stop_command: pkill -f '^python3 app.py'
    timeout_seconds: 60
    user_msg: ""
    icon_url: ""
    webapp_options:
      autolaunch: true
      port: "8080"
      proxy:
        trim_prefix: false
      url: http://localhost:8080/
```

Prefer adding apps with the Desktop App or `nvwb-cli create app` (built-in type, or `custom` with
`--app-class`). Adding an app requires a restart.

## The proxy and `PROXY_PREFIX`

- Project containers run on a private bridge network named `workbench`, so you **cannot connect to
  app ports directly**. A Traefik reverse proxy on host port **10000** routes to apps at
  `http://localhost:10000/projects/<project>/applications/<app>`.
- AI Workbench injects **`PROXY_PREFIX`** (`/projects/<project>/applications/<app>`) into the
  app process. Do one of these:
  - Make the app serve under that prefix: Gradio `root_path=os.environ["PROXY_PREFIX"]`, Jupyter
    `--NotebookApp.base_url=$PROXY_PREFIX`, TensorBoard `--path_prefix=$PROXY_PREFIX`, or
  - set `proxy.trim_prefix: true` so the proxy strips it. This is best for APIs that expect `/`.
- Bind to `0.0.0.0`, not `127.0.0.1`.
- App URLs are **temporary**. They change on restart. For remote locations, AI Workbench tunnels the
  proxy over SSH automatically.
- Only `webapp` apps use the proxy. Their Traefik configs are written to `~/.nvwb/traefik-configs`.
- `nvwb-cli create share-url` creates a shareable URL for a running web app, valid for 48 hours.

## IDEs and editors

- **VS Code, Cursor, Windsurf**: attach to the running project container. No `devcontainer.json`
  needed. Add VS Code per project from the Desktop App. It then appears in the app launcher, and
  anyone who clones the project gets it. On Windows, set `dev.containers.executeInWSL` to the
  `NVIDIA-Workbench` distro. With Podman, set `dev.containers.dockerPath` to `podman`.
- **Install IDE servers and extensions in `postBuild.bash`.** Anything installed into the container's
  writable layer disappears at stop.
- **Web IDEs** (JupyterLab, Marimo): install them in the container and manage them as webapps.
  Install their extensions at build time, not in the start command.
- **Coding agents** such as Claude Code run inside the container through their CLI. See
  [09-agent-sandboxing.md](09-agent-sandboxing.md).

# AI Workbench architecture checklist (for Winston, `bmad-agent-architect`)

Any architecture document for this project includes an **"AI Workbench environment"** section that
settles the items below. Mark undecided items as open questions; don't guess.

1. **Location(s):** local, remote (Ubuntu), or Brev. Expected GPU model, count, and driver version.
   Note any Windows hosts, where requesting any GPU passes all GPUs through.
2. **Base image:** registry, image, and tag (confirm with `nvwb-cli list bases`), plus its CUDA
   version. Show it is compatible with the oldest target driver. Default image or BYOC? If BYOC,
   say which `com.nvidia.workbench.*` labels it carries.
3. **Dependencies:** what goes in `requirements.txt` (pinned), `apt.txt`, `preBuild.bash` (custom
   indexes, toolchains), and `postBuild.bash` (IDE servers, tools, mount targets). Nothing may
   depend on `/project/` at build time.
4. **Runtime config:** non-sensitive variables (`variables.env`) vs secrets (names in
   `execution.secrets`, values per host). Say who supplies each secret.
5. **Storage:** what lives in `code/` (Git), `data/` and `models/` (LFS, within quota), and mounts.
   For each mount give the type (`host`, `volume`, or `tmp`), a target outside `/project/`, its
   purpose, and whether its data must be backed up.
6. **Compute split:** GPUs for the project container (`gpu.requested`, `sharedMemoryMB`) and for
   each compose service (`count` or `device_ids`, `shm_size`). Show the totals fit on the target host.
7. **Applications:** each web app or process, its port, how it handles `PROXY_PREFIX` (serve under
   the prefix, or `trim_prefix`), its health check, and its stop command.
8. **Compose services (if any):** images pinned by tag, profiles, healthchecks and `depends_on`,
   volumes, and secrets (interpolated or as files). Note that the CLI compose commands need Docker.
9. **Agents:** where coding agents run (host or container) and which sandboxing layers apply
   (see `docs/nvwb/09-agent-sandboxing.md`).
10. **Reproducibility:** what a fresh clone on a new host must configure by hand (secrets, host
    mount sources), so it can become a `hitl` story or a README step.

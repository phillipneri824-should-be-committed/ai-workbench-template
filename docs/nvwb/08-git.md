# 08: Git, LFS, cloning, and publishing

Sources: [versioning concept](https://docs.nvidia.com/ai-workbench/concepts/versioning-concept),
[git configuration reference](https://docs.nvidia.com/ai-workbench/reference/git-configuration-reference),
[how to version](https://docs.nvidia.com/ai-workbench/how-to/projects/versioning),
[create/clone/publish](https://docs.nvidia.com/ai-workbench/how-to/projects/create-clone-publish),
[FAQ: version control](https://docs.nvidia.com/ai-workbench/reference/faq#version-control).

## Registration: the one rule you cannot break

AI Workbench only manages repositories listed in `~/.nvwb/inventory.json` on that location. A plain
`git clone` or `git init` does **not** register a repo, and the repo cannot be opened. Always use
`nvwb-cli create project`, `nvwb-cli clone project`, or the Desktop App. After that, any Git client
works on the same `.git` directory.

- **Clone** keeps `origin`. Use it to pull upstream. You can only push if you are a collaborator.
- **Clone and Detach** drops the remote and history and starts a new commit. Use it to start your
  own copy. To get both upstream and your own copy, fork first and then clone the fork.
- **Non-project clone:** cloning a repo with no `.project/spec.yaml` prompts for a base image and
  scaffolds a spec. If the repo already has `requirements.txt`, `apt.txt`, `preBuild.bash`, or
  `postBuild.bash` **at the top level, AI Workbench uses them in the build**, which may conflict.
- Private repos must come from GitHub, GitLab, or self-hosted GitLab, with that integration
  connected. Public repos can come from anywhere.

## Managed Git vs native Git

Managed Git (Desktop App or CLI) covers clone, commit, branch create/switch/delete, merge with
a conflict UI, fetch, pull, push, publish, and history. It takes no flags. NVIDIA calls it "a
hammer, not a scalpel".

| Situation | Do |
|---|---|
| Simple commit of code and environment together | Managed commit is fine. It is how reproducibility is meant to work. |
| Partial commits, rebase, cherry-pick, stash, interactive anything | Use native Git in a terminal (host, or inside the container) |
| You started a workflow in the terminal | **Finish it in the terminal.** Managed Git misbehaves in intermediate states. |
| You staged files in the terminal | Don't commit in the Desktop App. It **ignores the index** and commits all selected changes. |
| Switching branches | The working tree must be clean: commit, discard, or stash in the terminal first |
| Deleting a branch in the Desktop App | Push it first, or force with `git branch -D` |

Commit messages: AI Workbench auto-generates a list of changed files. Edit it to say **why**.
A global Git author must be set before you can commit. Check with
`nvwb-cli internal get-git-author-config`.

## LFS and ignores

- New projects track `models/**` and `data/**` with LFS (`.gitattributes`). Add patterns such as
  `*.h5 filter=lfs diff=lfs merge=lfs -text`. Existing files need
  `git lfs migrate import --include="*.h5"`.
- Free LFS quotas are small: GitHub 1 GB storage and 1 GB/month bandwidth, GitLab 10 GB per
  project, Bitbucket 1 GB. Exceeding them can block pushes. **Prefer mounts for big data.**
- AI Workbench's `.gitignore` excludes `.project/*` except `spec.yaml` and `configpacks`. Keep
  those two committed. `data/scratch/` is ignored via `layout`.
- AI Workbench installs no Git hooks of its own, only the standard LFS hooks. Your own hooks are
  fine.

## Publishing and sharing

- `publish` creates the remote repo on GitHub, GitLab, or self-hosted GitLab and pushes. It requires
  a connected integration and **no uncommitted changes**. After that, use push, pull, and fetch.
- Integrations need full API access to repos. Credentials are stored in the OS keychain or secret
  service, and the Git credential helper never writes them to disk.
- Deep-link badge: in the Desktop App, go to **Settings > Share Project > Badge** for a README
  button that clones the project into AI Workbench.

## Agent guidance

- Commit before running an agent session to get a clean baseline. Review agent changes in
  **Project Tab > Git > Changes**, or with `git diff`. Environment changes show up there too.
- Never commit secrets, `secrets.env`, `.env` files, or large binaries outside LFS paths.
- Never push, publish, or reset to remote without explicit user approval.

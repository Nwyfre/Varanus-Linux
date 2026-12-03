---
paths:
  - ".github/**"
---

# GitHub Actions

- Pushing anything under `.github/workflows/` needs the `workflow` token scope
  (`gh auth refresh -h github.com -s workflow`, user action). Check the roadmap item
  before assuming a push will work.
- Pin third-party actions to a full commit SHA with a version comment
  (`uses: actions/checkout@<sha> # v4.2.2`).
- Top-level `permissions:` minimal (`contents: read`); widen per job only as needed.
- Secrets (OBS token etc.) come from repository secrets, never inline, never echoed.
- Scheduled jobs must be idempotent: re-running with no upstream change does nothing.
- Containers for openSUSE tooling: `opensuse/tumbleweed` (same as `tools/tw`).
- `tools/check` runs actionlint on workflows; keep them clean.

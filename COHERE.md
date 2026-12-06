# Cohere's build of Pi

`main` of jeffrey-at-cohere/pi is Pi `v1.8.0` plus fixes Cohere needs to run many SDK sessions in
one process (the pi harness host, ARRIS `tools/pi-host`); it doesn't track upstream's `main`. Each fix
is also its own branch from upstream `main` (earendil-works/pi), so it can go upstream as its own PR.

| Fix | Branch from `main` |
|---|---|
| No conversation copy per request without `context` handlers | `perf/emit-context-no-clone` |
| The bash environment built only when the operations read it | `perf/bash-env-only-when-read` |
| Tool declarations built and serialized once per tool object | `perf/tool-declaration-cache` |
| One plain copy of each tool schema, shared by every declaration | `perf/shared-tool-schema-copies` |
| `AgentSession.shutdown()` emits `session_shutdown`, then disposes | `fix/dispose-emits-session-shutdown` |
| `loadExtensionFromFactory` exported | `feat/export-load-extension-from-factory` |
| Extension errors on stderr when nothing listens | `fix/extension-errors-visible-by-default` |
| A headless extension context gets a theme instead of throwing | `fix/headless-theme` |
| MCP: the host names a server's tools (`toolName`) | `feat/mcp-tool-name-option` |
| MCP: the host decides where long output and blobs go (`saveOutput`) | `feat/mcp-save-output-option` |
| MCP: each server's connection reported on `pi.events` (`mcp:server`) | `feat/mcp-server-event` |

Measurements: Linear SOVAI-1280 and SOVAI-1283; the MCP changes: SOVAI-1292.

## The rule: the in-sandbox tools never change

pi-arris runs Pi's file tools (`read`, `edit`, `write`, `ls`, `find`, `grep`) inside an ARRIS sandbox
through agent-kit's `pi-tools`, built from stock Pi, and checks that its version matches the harness's.
A Cohere build `X.Y.Z-cohere.N` matches pi-tools `X.Y.Z`. So this branch never changes those tools'
code (`packages/coding-agent/src/core/tools/{read,edit,write,ls,find,grep}.ts` and what they import).
If a fix ever has to, it must also publish a matching pi-tools, and pi-arris's match must change with it.

## Publishing

```bash
scripts/publish-cohere.sh 1   # @cohere-ai/pi-ai and @cohere-ai/pi-coding-agent at 1.8.0-cohere.1
```

The script refuses a dirty tree, builds, renames the two packages to `@cohere-ai/`, sets the version
and the source commit (`"cohere": { "commit" }` in each package.json), points pi-coding-agent's pi-ai
at the same build, and publishes to Artifact Registry (`cohere-npm`, us-central1) with the dist tag
`cohere`, authenticated with `gcloud auth print-access-token`.

A consumer aliases both, so every `@earendil-works/pi-ai` import, pi-agent-core's included, is this
build (pnpm):

```json
"pnpm": { "overrides": {
  "@earendil-works/pi-coding-agent": "npm:@cohere-ai/pi-coding-agent@1.8.0-cohere.1",
  "@earendil-works/pi-ai": "npm:@cohere-ai/pi-ai@1.8.0-cohere.1"
} }
```

with `@cohere-ai:registry=https://us-central1-npm.pkg.dev/cohere-artifacts/cohere-npm/` in `.npmrc`.

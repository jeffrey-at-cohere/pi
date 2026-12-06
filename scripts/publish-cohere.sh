#!/usr/bin/env bash
# Publish this branch's pi-ai and pi-coding-agent to Cohere's Artifact Registry npm repo as
# @cohere-ai/pi-ai and @cohere-ai/pi-coding-agent, version <release>-cohere.<N>. See COHERE.md.
#   scripts/publish-cohere.sh 1    # publishes 1.8.0-cohere.1
set -euo pipefail
N=${1:?usage: scripts/publish-cohere.sh <cohere build number>}
REGISTRY=https://us-central1-npm.pkg.dev/cohere-artifacts/cohere-npm/
cd "$(git rev-parse --show-toplevel)"
if [ -n "$(git status --porcelain)" ]; then echo "refusing: the tree is dirty" >&2; exit 1; fi
RELEASE=$(node -p 'require("./packages/coding-agent/package.json").version')
VERSION="$RELEASE-cohere.$N"
SHA=$(git rev-parse HEAD)
npm run build  # the packages are packed and published as built here: their own pack/publish scripts don't run
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
NPMRC="$STAGE/.npmrc"
printf '@cohere-ai:registry=%s\n//%s:_authToken=%s\n' "$REGISTRY" "${REGISTRY#https://}" "$(gcloud auth print-access-token)" > "$NPMRC"
for pkg in ai coding-agent; do
  (cd "packages/$pkg" && npm pack --silent --ignore-scripts --pack-destination "$STAGE" > "$STAGE/$pkg.name")
  mkdir -p "$STAGE/$pkg" && tar -xzf "$STAGE/$(cat "$STAGE/$pkg.name")" -C "$STAGE/$pkg" --strip-components=1
  # Rename, version, and make pi-coding-agent use this build's pi-ai, never the stock one.
  node -e '
    const fs = require("fs"); const [file, version, sha] = process.argv.slice(1);
    const pkg = JSON.parse(fs.readFileSync(file, "utf8"));
    pkg.name = pkg.name.replace("@earendil-works/", "@cohere-ai/");
    pkg.version = version;
    pkg.cohere = { source: "https://github.com/jeffrey-at-cohere/pi", commit: sha };
    if (pkg.dependencies?.["@earendil-works/pi-ai"]) pkg.dependencies["@earendil-works/pi-ai"] = `npm:@cohere-ai/pi-ai@${version}`;
    fs.writeFileSync(file, JSON.stringify(pkg, null, "\t") + "\n");
  ' "$STAGE/$pkg/package.json" "$VERSION" "$SHA"
  (cd "$STAGE/$pkg" && npm publish --ignore-scripts --userconfig "$NPMRC" --registry "$REGISTRY" --tag cohere)
done
echo "published @cohere-ai/pi-ai@$VERSION and @cohere-ai/pi-coding-agent@$VERSION from $SHA"

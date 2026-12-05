#!/bin/bash

################################################################################
# run a build script in the CI image; CI and developers both use this
# usage: dotnet_build_test_local.sh [script in scripts/, default dotnet_build_test.sh]
################################################################################

set -euo pipefail

IMAGE=tsqllint-ci
SCRIPT="${1:-dotnet_build_test.sh}"

ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
# in a worktree the git data lives outside ROOT
GIT_COMMON_DIR="$(cd "$ROOT" && cd "$(git rev-parse --git-common-dir)" && pwd)"
mkdir -p "$ROOT/artifacts"

docker build --platform linux/amd64 -t "$IMAGE" - < "$ROOT/scripts/ci.Dockerfile"

# build a clean copy (no ignored files)
docker run --rm \
    --platform linux/amd64 \
    -v "$ROOT":"$ROOT":ro \
    -v "$GIT_COMMON_DIR":"$GIT_COMMON_DIR":ro \
    -v "$ROOT/artifacts":/artifacts \
    -e ROOT="$ROOT" \
    -e SCRIPT="$SCRIPT" \
    "$IMAGE" \
    bash -c '
        set -euo pipefail
        git config --global --add safe.directory "*"
        mkdir /app
        cd "$ROOT"
        git ls-files -z --cached --others --exclude-standard |
            while IFS= read -r -d "" f; do [ ! -e "$f" ] || printf "%s\0" "$f"; done |
            tar --null -T - -cf - | tar -xf - -C /app
        cp -R "$(git rev-parse --git-common-dir)" /app/.git
        cp "$(git rev-parse --git-dir)/HEAD" "$(git rev-parse --git-dir)/index" /app/.git/
        ln -s /artifacts /app/artifacts
        "/app/scripts/$SCRIPT"
    '

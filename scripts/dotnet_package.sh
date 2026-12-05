#!/bin/bash

################################################################################
# package the nuget tool and platform archives; publishing is done by release.yml
################################################################################

# enable for bash debugging
#set -x

# fail script if a cmd fails
set -e

# fail script if piped command fails
set -o pipefail

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

source "$SCRIPT_DIR/utils.sh"

confirmRunningInDocker

info "packing project"

dotnet pack \
    "$PROJECT_ROOT/source/TSQLLint.sln" \
    -p:VERSION="$VERSION" \
    --configuration Release \
    --output "$ARTIFACTS_DIR"

info "build and archive assemblies"

PLATFORMS=("win-x86" "win-x64" "win-arm64" "osx-x64" "osx-arm64" "linux-x64" "linux-musl-x64" "linux-musl-arm64" "linux-arm" "linux-arm64")
for PLATFORM in "${PLATFORMS[@]}"
do
    info "building assemblies for platform $PLATFORM"

    OUT_DIR="$ARTIFACTS_DIR/$PLATFORM"
    mkdir -p "$OUT_DIR"

    info "creating assemblies directory $OUT_DIR"

    dotnet publish \
        "$PROJECT_ROOT/source/TSQLLint/TSQLLint.csproj" \
        -f net8.0 \
        -c Release \
        -r "$PLATFORM" \
        /p:Version="$VERSION" \
        -o "$OUT_DIR"

    info "archiving assemblies for platform $PLATFORM"

    # change directory to reduce directory depth in archive file
    info "changing directory to $ARTIFACTS_DIR"
    cd "$ARTIFACTS_DIR"

    tar -zcf "$ARTIFACTS_DIR/$PLATFORM.tgz" "$PLATFORM"
    rm -rf "$PLATFORM"

    info "changing directory to $PROJECT_ROOT"
    cd "$PROJECT_ROOT"
done

info "done"

exit 0

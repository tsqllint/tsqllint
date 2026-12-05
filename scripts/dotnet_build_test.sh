#!/bin/bash

################################################################################
# a script to build, test, and push coverage results to coveralls
################################################################################

# enable for bash debugging
#set -x

# fail script if a cmd fails
set -e

# fail script if piped command fails
set -o pipefail

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
PATH="$PATH:$HOME/.dotnet/tools"
cd "$PROJECT_ROOT"

source "$SCRIPT_DIR/utils.sh"

confirmRunningInDocker

info "restoring project"

dotnet restore \
    "$PROJECT_ROOT/source/TSQLLint.sln" \
    --verbosity m \
    --packages "$DOTNET_PACKAGE_DIR"

info "checking dependency age"

node "$SCRIPT_DIR/check-dependency-age.mjs" "$PROJECT_ROOT/source"

# only Debug treats warnings as errors
info "checking for warnings"

dotnet build \
    "$PROJECT_ROOT/source/TSQLLint.sln" \
    --configuration Debug \
    --no-restore

info "building project"

dotnet build \
    "$PROJECT_ROOT/source/TSQLLint.sln" \
    /p:Version="$VERSION" \
    --configuration Release \
    --no-restore

info "calculating test coverage"

command -v csmacnz.Coveralls >/dev/null 2>&1 || {
    info "installing coveralls tooling"
    dotnet tool install coveralls.net --global --version 3.0.0;
}

command -v reportgenerator >/dev/null 2>&1 || {
    info "installing report generator tooling"
    dotnet tool install dotnet-reportgenerator-globaltool --global --version 5.0.2;
}

TEST_TARGET_FRAMEWORK="${1:-net8.0}"

# a directory per run keeps stale results out of the report
COVERAGE_DIR="$(mktemp -d "$COVERAGE_DIR/run-XXXXXX")"

# the solution skips the test project in Release, so name it
info "running test project on $TEST_TARGET_FRAMEWORK"

dotnet test \
    --configuration Release \
    --no-restore \
    --collect:"XPlat Code Coverage" \
    --settings "$PROJECT_ROOT/source/coverlet.runsettings" \
    --results-directory "$COVERAGE_DIR" \
    -property:TargetFramework=$TEST_TARGET_FRAMEWORK \
    "$PROJECT_ROOT/source/TSQLLint.Tests/TSQLLint.Tests.csproj"

COVERAGE_FILE="$(find $COVERAGE_DIR -name coverage.opencover.xml)"
info "COVERAGE_FILE: $COVERAGE_FILE"
[ -n "$COVERAGE_FILE" ] || error "no coverage results, so no tests ran"

reportgenerator \
    -reports:$COVERAGE_FILE \
    -targetdir:$COVERAGE_DIR/report

# change directory to reduce directory depth in archive file
cd "$COVERAGE_DIR"
tar -zcf $COVERAGE_DIR/coverage-report.tgz report

#cd "$PROJECT_ROOT"

#if [[ -n "${COVERALLS_REPO_TOKEN}" ]]; then
#
#  info "pushing coverage results"
#
#  JOB_ID=${CIRCLE_WORKFLOW_JOB_ID:-"$HEAD_COMMIT"}
#
#  csmacnz.Coveralls --opencover -i "$COVERAGE_FILE" \
#      --repoToken $COVERALLS_REPO_TOKEN \
#      --commitId $HEAD_COMMIT \
#      --commitBranch $BRANCH_NAME \
#      --commitAuthor "$COMMIT_AUTHOR" \
#      --commitEmail "$COMMIT_AUTHOR_EMAIL" \
#      --commitMessage "$COMMIT_MESSAGE" \
#      --jobId $JOB_ID  \
#      --serviceName "circle-ci"  \
#      --useRelativePaths
#fi

info "done"

exit 0

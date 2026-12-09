#!/usr/bin/env bash
# Sets the app version (project.yml: MARKETING_VERSION, CURRENT_PROJECT_VERSION + 1), commits and tags.
#   scripts/bump.sh 1.0.1        then: git push && git push origin v1.0.1
set -euo pipefail
version="${1:?usage: scripts/bump.sh X.Y.Z}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "not a version: $version" >&2; exit 1; }
cd "$(dirname "$0")/.."
test -z "$(git status --porcelain)" || { echo "commit or stash your changes first" >&2; exit 1; }

build=$(sed -n 's/^ *CURRENT_PROJECT_VERSION: "\([0-9]*\)"/\1/p' project.yml)
next=$((build + 1))
perl -pi -e "s/^( *MARKETING_VERSION: )\".*\"/\${1}\"$version\"/; s/^( *CURRENT_PROJECT_VERSION: )\".*\"/\${1}\"$next\"/" project.yml
grep -E 'MARKETING_VERSION|CURRENT_PROJECT_VERSION' project.yml | head -2

git add project.yml
git commit -m "Fazo $version"
git tag "v$version"
echo "Tagged v$version (build $next). Publish with: git push && git push origin v$version"

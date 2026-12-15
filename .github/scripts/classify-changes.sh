#!/usr/bin/env bash
set -euo pipefail

changed=$(mktemp)
trap 'rm -f "$changed"' EXIT
git diff --name-only --no-renames -z "$1" -- > "$changed"

full_ci=false
android_changed=false
while IFS= read -r -d '' path; do
    case "$path" in
        README.md|DEPLOY.md|DATA_SAFETY.md|docs/*|metadata/*) continue ;;
    esac
    full_ci=true

    case "$path" in
        .github/*|.githooks/*|test/*|ios/*|linux/*|analysis_options.yaml|lefthook.yml) ;;
        *) android_changed=true; break ;;
    esac
done < "$changed"

printf 'full_ci=%s\nandroid_changed=%s\n' "$full_ci" "$android_changed"

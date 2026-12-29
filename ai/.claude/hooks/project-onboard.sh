#!/usr/bin/env bash
# SessionStart: if a code project has no CLAUDE.md or .claude/, injects a reminder
# to run the project-init skill. It only warns, it runs nothing. Without jq, or
# outside a code project, it exits silently.

set -u
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat 2>/dev/null)"
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
[ -z "$cwd" ] && cwd="$PWD"
[ -d "$cwd" ] || exit 0

# Already set up? Then it is not fresh: stay silent.
[ -f "$cwd/CLAUDE.md" ] && exit 0
[ -f "$cwd/.claude/CLAUDE.md" ] && exit 0
[ -d "$cwd/.claude" ] && exit 0

# Acts only on a clear sign of a code project (skips home, dotfiles, config
# repos). Needs a build manifest or a src/ folder.
is_code=0
for m in package.json pom.xml build.gradle build.gradle.kts go.mod Cargo.toml \
         pyproject.toml requirements.txt composer.json Gemfile src; do
  [ -e "$cwd/$m" ] && { is_code=1; break; }
done
[ "$is_code" -eq 1 ] || exit 0

msg="This project has no Claude setup (no CLAUDE.md, no .claude/). BEFORE any \
task, run the project-init skill: explore the repo, interview the user about \
product/domain/invariants and create the base (CLAUDE.md, CONTEXT.md, first \
ADR). If the user only wants something quick and one-off, offer to run the \
onboarding first instead of assuming."

jq -nc --arg msg "$msg" \
  '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $msg}}'
exit 0

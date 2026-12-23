#!/usr/bin/env bash
# Runs inside the container, as root. Copies the source files to a work folder, lets Claude Code
# run the skill there as an ordinary user, and copies the two results back.
set -euo pipefail

SOURCE=/host/source
as_agent() { gosu agent env HOME=/home/agent "$@"; }
die() { echo "Error: $*" >&2; exit 1; }

force=false login_only=false
for arg in "$@"; do
  case $arg in
    --force) force=true ;;
    --login) login_only=true ;;
    *) die "unknown option: $arg" ;;
  esac
done

# --- input ---
if ! $login_only; then
  [ -d "$SOURCE" ] || die "no source folder. Mount one with -v \"\$PWD:$SOURCE\"."
  name=${SOURCE_NAME:-Summary}
  name=${name//\//-}
  out="$name - explained"
  if ! $force; then
    for ext in pdf tex; do
      [ ! -e "$SOURCE/$out.$ext" ] || die "'$out.$ext' already exists. Use --force to replace it."
    done
  fi
  mkdir -p /work/input /work/output /work/.claude
  cp -r /opt/skills /work/.claude/skills
  count=0
  while IFS= read -r -d '' file; do
    mkdir -p "/work/input/$(dirname "$file")"
    cp "$SOURCE/$file" "/work/input/$file"
    count=$((count + 1))
  done < <(cd "$SOURCE" && find . -name '.?*' -prune -o -type f \
    \( -iname '*.pdf' -o -iname '*.txt' -o -iname '*.md' \) ! -name '* - explained.pdf' -print0)
  [ "$count" -gt 0 ] || die "no PDF, .txt or .md files in this folder."
  chown -R agent:agent /work
  chmod -R u+rwX /work
fi

# --- login ---
if [ -n "${ANTHROPIC_API_KEY:-}${ANTHROPIC_AUTH_TOKEN:-}${CLAUDE_CODE_OAUTH_TOKEN:-}" ]; then
  echo "Login: the key or token from your environment"
elif $login_only || ! as_agent claude auth status >/dev/null 2>&1; then
  [ -t 0 ] || die "not logged in. Run ./summarize --login in a terminal first, or set a key (see README)."
  echo "Log in once; this login is kept in a Docker volume, apart from any other login you have."
  as_agent claude auth login
fi
if $login_only; then echo "Logged in."; exit 0; fi

# --- run the skill ---
echo "Source: $name ($count files)"
prompt="/summarizer The topic is called \"$name\". Its folder is /work/input. \
Write the two results to \"/work/output/$out.pdf\" and \"/work/output/$out.tex\", and use /work/build for everything else. \
This runs unattended: nobody can answer questions, so decide yourself and mention open points in your last message."
model=()
[ -z "${MODEL:-}" ] || model=(--model "$MODEL")
status=0
as_agent claude -p "$prompt" "${model[@]}" \
  --allowedTools "Skill,Bash,Read,Write,Edit,Glob,Grep" --disallowedTools "WebFetch,WebSearch" \
  --output-format stream-json --verbose </dev/null | node /opt/progress.mjs || status=$?

# --- output ---
owner=$(stat -c %u:%g "$SOURCE")
saved=0
for ext in pdf tex; do
  file="/work/output/$out.$ext"
  # Only plain files: a link could point anywhere, and this part runs as root.
  if [ -f "$file" ] && [ ! -L "$file" ] && [ -s "$file" ]; then
    rm -f "$SOURCE/$out.$ext.part"
    cp "$file" "$SOURCE/$out.$ext.part"
    chown "$owner" "$SOURCE/$out.$ext.part" 2>/dev/null || true
    chmod 644 "$SOURCE/$out.$ext.part"
    mv -f "$SOURCE/$out.$ext.part" "$SOURCE/$out.$ext"
    echo "Saved: $out.$ext"
    saved=$((saved + 1))
  else
    echo "Missing: $out.$ext was not made" >&2
  fi
done
[ "$saved" -eq 2 ] || exit 1
exit "$status"

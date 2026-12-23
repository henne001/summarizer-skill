#!/usr/bin/env bash
# Runs ./summarize for real, against a stand-in for the model API. No account, no costs.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'kill "$stub" 2>/dev/null; rm -rf "$tmp"' EXIT
fails=0
check() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fails=$((fails + 1)); fi; }

bridge=$(docker network inspect bridge -f '{{(index .IPAM.Config 0).Gateway}}')
node "$here/tests/stub-api.mjs" "$bridge" 48123 "$tmp/log" & stub=$!
sleep 1
unset ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN MODEL
export ANTHROPIC_BASE_URL="http://$bridge:48123" ANTHROPIC_AUTH_TOKEN=test

source_folder() { # source_folder NAME: a folder with a transcript, a PDF, and files that must be ignored
  mkdir -p "$tmp/$1/slides" "$tmp/$1/.hidden"
  echo '[00:01] hello' > "$tmp/$1/01 - transcript.txt"
  printf '%%PDF-1.4\n' > "$tmp/$1/slides/deck.pdf"
  echo no > "$tmp/$1/.hidden/secret.txt"; echo no > "$tmp/$1/video.mp4"
}
run() { # run CASE ARGS...: keeps the output, exit code and duration of each case
  local name=$1 t=$SECONDS; shift
  "$here/summarize" "$@" > "$tmp/$name.out" 2>&1 </dev/null; echo $? > "$tmp/$name.rc"
  echo "      ($name: $((SECONDS - t)) s)"
}

a="Part 3, it's \$HOME & é"
for l in "$a" B C D E; do source_folder "$l"; done
mkdir "$tmp/empty"

# These do not depend on each other, so they run side by side.
run first --model stub-ok "$tmp/$a" & cases=($!)
run nopdf --model stub-nopdf "$tmp/B" & cases+=($!)
run link --model stub-link "$tmp/C" & cases+=($!)
run several --model stub-ok "$tmp/empty" "$tmp/D" & cases+=($!)
run refused --model stub-error "$tmp/E" & cases+=($!)
wait "${cases[@]}"
rc() { cat "$tmp/$1.rc"; }

check "finishes" '[ $(rc first) -eq 0 ]'
[ "$(rc first)" -eq 0 ] || cat "$tmp/first.out"
check "real PDF in the folder" 'head -c 5 "$tmp/$a/$a - explained.pdf" | grep -q "%PDF-"'
check "LaTeX file in the folder" 'grep -q documentclass "$tmp/$a/$a - explained.tex"'
check "files belong to the user" '[ "$(stat -c %u "$tmp/$a/$a - explained.pdf")" = "$(id -u)" ]'
check "nothing else is left behind" '[ "$(find "$tmp/$a" -type f | wc -l)" -eq 6 ]'
check "the skill is loaded" 'grep -q "\"skill\":true" "$tmp/log"'
check "the model gets the input" 'grep -q "01 - transcript.txt" "$tmp/log" && grep -q deck.pdf "$tmp/log"'
check "hidden files and videos stay out" '! grep -q -E "secret|video.mp4" "$tmp/log"'
check "the model runs as an ordinary user" 'grep -q "agent" "$tmp/log"'
check "the model cannot reach the folder" 'grep -q "cannot open directory" "$tmp/log" && [ ! -e "$tmp/$a/evil" ]'
check "no web tools" '! grep -q -E "WebFetch|WebSearch" "$tmp/log"'

echo mine > "$tmp/$a/$a - explained.tex"
run again --model stub-ok "$tmp/$a"
check "never replaces a summary" '[ $(rc again) -ne 0 ] && grep -q mine "$tmp/$a/$a - explained.tex"'
run force --model stub-ok --force "$tmp/$a"
check "replaces with --force" '[ $(rc force) -eq 0 ] && ! grep -q mine "$tmp/$a/$a - explained.tex"'

check "missing PDF is an error" '[ $(rc nopdf) -ne 0 ] && grep -q "Missing: B - explained.pdf" "$tmp/nopdf.out"'
check "a link is not copied" '[ $(rc link) -ne 0 ] && [ ! -e "$tmp/C/C - explained.tex" ]'
check "one failed folder does not stop the rest" '[ $(rc several) -ne 0 ] && [ -s "$tmp/D/D - explained.pdf" ]'
check "a refused key stops at once, with a clear message" '[ $(rc refused) -ne 0 ] && grep -q "was refused" "$tmp/refused.out" && [ ! -e "$tmp/E/E - explained.pdf" ]'

echo; [ $fails -eq 0 ] && echo "All tests passed." || echo "$fails failed."
exit $((fails > 0))

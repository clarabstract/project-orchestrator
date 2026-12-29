#!/usr/bin/env bash
# Run: bash scripts/test/copy-package.test.sh
# Made-up packages only. Needs what copy-package.sh needs.
set -uo pipefail
script=$(cd "$(dirname "$0")/.." && pwd)/copy-package.sh
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
bad=0; ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; bad=1; }
junction() { # target, link
  if command -v cygpath >/dev/null; then MSYS2_ARG_CONV_EXCL='*' cmd /c mklink /J "$(cygpath -w "$2")" "$(cygpath -w "$1")" >/dev/null
  else ln -s "$1" "$2"; fi; }
fresh() {
  rm -rf "$t"/{pkg,to,sol,outside}; mkdir -p "$t"/{pkg,to,sol/x,outside}; echo case >"$t/outside/case.txt"
  cd "$t/pkg"; git init -q .; git config user.name t; git config user.email t@example.invalid; git config core.autocrlf false
  mkdir -p src/review src/deep/Acceptance spec/plan/s/spec review
  echo a >src/a.js; echo b >"src/ odd [n]\$'.js"; echo r >src/review/r.js; echo c >src/deep/Acceptance/c.feature
  echo x >spec/plan/s/spec/x.yaml; echo plan-context.yaml >spec/plan/s/.gitignore; echo p >spec/plan/s/plan-context.yaml
  echo '{}' >review/attention.json; echo f >review/findings.yaml; echo secret.txt >.gitignore; echo s >secret.txt
  echo gone >src/gone.js; git add .gitignore src spec; git commit -qm one; rm src/gone.js; }
run() { bash "$script" "$1" "$t/pkg" "$t/to" "$t/sol" >"$t/log" 2>&1; }
holds() { [ -e "$t/to/$1" ]; }
fails() { if run "${2:-bundle}"; then no "$1"; elif [ -n "$(ls -A "$t/to")" ]; then no "$1: left something"; elif ! grep -q 'COPY FAILED' "$t/log"; then no "$1: silent"; else ok "$1"; fi; }

fresh; if run bundle && [ "$(tail -1 "$t/log")" = "COPY OK" ] && holds src/a.js && holds "src/ odd [n]\$'.js" && holds review/attention.json &&
  holds spec/plan/s/plan-context.yaml && ! holds review/findings.yaml && ! holds .git && ! holds secret.txt && ! holds src/review &&
  ! holds src/deep/Acceptance && ! holds src/gone.js && grep -q '^src/review/$' "$t/to/COPY-LEFT-OUT.txt" &&
  node -e 'const d=JSON.parse(require("fs").readFileSync(0)).permissions.deny;process.exit(d.every(r=>/^(Read|Edit)\(\/\/[^/].*\/sol\/\*\*\)$/.test(r))&&(process.argv[1]!=="win"||d.some(r=>/^Read\(\/\/[a-z]\//.test(r)))?0:1)' "$(command -v cygpath >/dev/null && echo win)" <"$t/to/.claude/settings.local.json"
then ok "bundle of a normal package"; else no "bundle of a normal package"; cat "$t/log"; fi
fresh; mkdir -p node_modules/a/b; echo m >node_modules/a/b/i.js; echo node_modules/ >>.gitignore
if run bundle && grep -qx 'secret.txt (git ignores it)' "$t/to/COPY-LEFT-OUT.txt" && grep -qx 'node_modules/ (git ignores it)' "$t/to/COPY-LEFT-OUT.txt" &&
  ! grep -q 'i\.js\|plan-context' "$t/to/COPY-LEFT-OUT.txt"; then ok "ignored files listed"; else no "ignored files listed"; cat "$t/log"; fi

fresh; rm -r review; if run review && holds .git/HEAD && ! holds review && git -C "$t/to" log -1 >/dev/null; then ok "copy for a second review"; else no "copy for a second review"; cat "$t/log"; fi
fresh; junction "$t/outside" "$t/pkg/linked"; run bundle; if holds linked; then no "new link"; else ok "new link"; fi
fresh; mv src/deep "$t/kept"; junction "$t/outside" "$t/pkg/src/deep"; echo z >"$t/outside/z.js"; run bundle; if holds src/deep; then no "folder replaced by a link"; else ok "folder replaced by a link"; fi
fresh; mv review "$t/rv$RANDOM"; junction "$t/outside" "$t/pkg/review"; echo '{}' >"$t/outside/attention.json"; fails "review/ is a link"
fresh; echo k >.env.local; if run bundle && ! holds .env.local && grep -q '^.env.local$' "$t/to/COPY-LEFT-OUT.txt"; then ok "forgotten .env.local"; else no "forgotten .env.local"; fi
fresh; mkdir config; echo k >config/prod.env; git add config; if run bundle && ! holds config/prod.env; then ok "tracked prod.env"; else no "tracked prod.env"; fi
fresh; echo n >src/new.js; fails "untracked code"; git add src/new.js; if run bundle && holds src/new.js; then ok "staged code"; else no "staged code"; fi
fresh; rm -rf .git; fails "not a repository"
fresh; mkdir -p spec/requirements; fails "a plan in the same folder"
fresh; mkdir -p "$t/to/x"; if run bundle; then no "folder not empty"; elif holds x; then ok "folder not empty"; else no "folder not empty: emptied"; fi
fresh; rm review/attention.json; fails "no ratings"
fresh; mv "$t/pkg" "$t/sol/x/pkg"; if bash "$script" bundle "$t/sol/x/pkg" "$t/to" "$t/sol" >/dev/null 2>&1; then no "package under the solutions"; else ok "package under the solutions"; fi
if [ -d "$t/SOL" ]; then # only where letter case makes no difference
  if bash "$script" bundle "$t/sol/x/pkg" "$t/to" "$t/SOL" >/dev/null 2>&1; then no "solutions in other letters"; else ok "solutions in other letters"; fi
fi
exit $bad

#!/usr/bin/env bash
# Copies a package for someone who may not see everything in it: a
# specialist (a bundle), or the second of two reviewers.
#
#   bash copy-package.sh bundle <package> <empty folder> <solutions root>
#   bash copy-package.sh review <package> <empty folder> <solutions root>
#
# `bundle` leaves out the repository's history and takes in
# review/attention.json. `review` does the opposite. Both leave out what
# git ignores, test cases, review records, .env files and everything
# behind a link, list that in COPY-LEFT-OUT.txt, and write a rule into
# the copy that keeps a Claude Code session's file tools out of the
# solutions root. Use the copy only if the last line is `COPY OK`. After
# a failure it is empty.
#
# Needs bash 4.4 or later, git and GNU tar. Git Bash on Windows has them.
set -euo pipefail
die() { echo "COPY FAILED: $*" >&2; exit 1; }
shopt -s nocasematch # Windows and macOS don't tell Files from files

[ $# = 4 ] || die "usage: copy-package.sh bundle|review <package> <empty folder> <solutions root>"
case $1 in bundle|review) ;; *) die "say bundle or review, not $1" ;; esac
[ -d "$3" ] && [ -z "$(ls -A "$3")" ] || die "not an empty folder: $3"
to=$(cd "$3" && pwd -P)
root=$(cd "$4" && pwd -P) || die "no such folder: $4"
cd "$2" || die "no such folder: $2"
here=$(pwd -P)
case $to/ in "$here"/*|"$root"/*) die "the copy can't be in the package or under the solutions root" ;; esac
case $here/ in "$root"/*) die "the package is under the solutions root" ;; esac
case $root/ in "$here"/*) die "the package holds the solutions root" ;; esac
[ ! -e spec/requirements ] && [ ! -e spec/solution-spec.yaml ] || die "this folder holds a plan"

tmp=$(mktemp -d)
trap 's=$?; [ $s = 0 ] || find "$to" -mindepth 1 -delete; rm -rf "$tmp"' EXIT
git ls-files -z -t -co --exclude-standard >"$tmp/all" 2>"$tmp/err" && [ ! -s "$tmp/err" ] || die "git: $(cat "$tmp/err")"
git ls-files -z -o -i --exclude-standard --directory --no-empty-directory >"$tmp/ign" 2>"$tmp/err" && [ ! -s "$tmp/err" ] || die "git: $(cat "$tmp/err")"

# Sets $l to the first link on the way to $1, if there is one.
link() { l=$1; while :; do [ -L "$l" ] && return 0; [[ $l == */* ]] || return 1; l=${l%/*}; done; }

out='(^|/)(review|findings|acceptance|spec/requirements)/|(^|/)(\.env[^/]*|[^/]*\.env|\.claude/settings\.local\.json)$'
: >"$tmp/in"; : >"$tmp/left"; new=() n=0
shopt -s nullglob
while IFS= read -r -d '' e; do
  f=${e#? }
  if [[ $f =~ $out ]]; then echo "${f%%"${BASH_REMATCH[0]}"*}${BASH_REMATCH[0]}" >>"$tmp/left"
  elif link "${f%/}"; then echo "$l (link)" >>"$tmp/left"
  elif [ -d "$f" ]; then echo "$f (another repository)" >>"$tmp/left"
  elif [ -f "$f" ]; then
    if [[ $e == '?'* ]]; then new+=("$f"); else printf '%s\0' "$f" >>"$tmp/in"; n=$((n+1)); fi
  fi
done <"$tmp/all"
[ ${#new[@]} = 0 ] || die "git doesn't track these. Whoever wrote one runs 'git add' on it, or has git ignore it:$(printf '\n  %s' "${new[@]}")"
[ "$n" -gt 0 ] || die "no files to copy"

also=(spec/plan/*/plan-context.yaml)
[ "$1" = review ] || also+=(review/attention.json)
for f in "${also[@]}"; do
  ! link "$f" && [ -f "$f" ] || die "missing or behind a link: $f"
  printf '%s\0' "$f" >>"$tmp/in"
done
# What git ignores, whole folders as one line, but not what was just taken in.
while IFS= read -r -d '' f; do
  for a in "${also[@]}"; do [ "$f" != "$a" ] || continue 2; done
  [[ ! $f =~ $out ]] || f=${f%%"${BASH_REMATCH[0]}"*}${BASH_REMATCH[0]}
  echo "$f (git ignores it)" >>"$tmp/left"
done <"$tmp/ign"

tar --null --verbatim-files-from --no-recursion -T "$tmp/in" -cf - | tar -xf - -C "$to"
if [ "$1" = review ]; then
  [ -d .git ] && [ ! -L .git ] || die "no history of its own to copy"
  cp -R .git "$to/"
fi

# Claude Code writes an absolute path //c/x on Windows and //home/x elsewhere.
# A shell may spell it otherwise, so each spelling gets its own rules.
spell=("$root") win=
if command -v cygpath >/dev/null; then
  win=$(cygpath -m -l "$root") && [[ $win == [a-z]:* ]] || die "no rule can be written for: $root"
elif command -v wslpath >/dev/null; then
  win=$(wslpath -m "$root") || die "wslpath failed on: $root"
fi
if [[ $win == [a-z]:* ]]; then
  d=${win:0:1}; w=/${d,,}${win:2}; w=${w%/}
  [ "$w" = "$root" ] || spell+=("$w")
fi
rules=()
for p in "${spell[@]}"; do rules+=("\"Read(/$p/**)\"" "\"Edit(/$p/**)\""); done
mkdir -p "$to/.claude"
(IFS=,; printf '{"permissions":{"deny":[%s]}}\n' "${rules[*]}") >"$to/.claude/settings.local.json"
sort -u "$tmp/left" >"$to/COPY-LEFT-OUT.txt"
cat "$to/COPY-LEFT-OUT.txt"
echo "COPY OK"

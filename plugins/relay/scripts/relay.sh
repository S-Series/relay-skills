#!/usr/bin/env bash
# relay.sh - claims, digest and archive for the handoff/ folder.
# Needs only bash and common POSIX tools (sed, awk, grep, date). No jq, no node, no python.
#
# Usage: relay.sh <command> [options]
#   init                         create missing handoff/ files (never overwrites)
#   enable | disable | status    turn the hooks on or off for this repository
#   digest [--source S]          short summary of open work (what hooks inject)
#   claim <slug> [--agent A] [--role R] [--session S] [--files a,b] [--note N]
#   release [<slug>] [--status review|done|blocked|todo] [--note N] [--force]
#   log <slug> [--status S] [--note N] [--agent A] [--role R]   add a log row, update the task file
#   mine [--session S]           files this session edited (what /relay:commit stages)
#   check --file PATH [--session S]   print a message if another agent holds PATH
#   touch --file PATH [--session S]   remember that this session edited PATH
#   end [--session S]            end of session: release, add a row if nothing was logged
#   archive [--dry-run]          move finished tasks and their log rows to handoff/archive/
#   hook <event>                 entry point for Claude Code hooks (reads JSON on stdin)
set -u

TTL_HOURS="${RELAY_TTL_HOURS:-6}"
DIGEST_MAX_ITEMS=8
DIGEST_NEW_ROWS=5
LOG_NUDGE_ROWS=200

# ---------------------------------------------------------------- basics
now() { date +%s; }
today() { date +%F; }
die() { printf '%s\n' "$*" >&2; exit 2; }

norm() { # backslashes to slashes, /c/x to C:/x
  printf '%s' "$1" | sed -e 's#\\\\#/#g' -e 's#\\#/#g' -e 's#^/\([a-zA-Z]\)/#\1:/#'
}
lower() { printf '%s' "$1" | tr 'A-Z' 'a-z'; }

init_ctx() { # $1 = start directory (optional)
  local start="${1:-$PWD}" top gcd
  if top=$(cd "$start" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null); then
    ROOT=$(norm "$top")
    gcd=$(cd "$start" && cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd)
    STATE="$(norm "$gcd")/relay"
  else
    ROOT=$(norm "$(cd "$start" 2>/dev/null && pwd || printf '%s' "$start")")
    STATE="$ROOT/.relay"
  fi
  HDIR="$ROOT/handoff"
  CLAIMS="$STATE/claims"
}

rel_path() { # path relative to ROOT when inside it
  local p rl pl
  p=$(norm "$1"); rl=$(lower "$ROOT"); pl=$(lower "$p")
  case "$pl" in
    "$rl"/*) printf '%s' "${p:$((${#ROOT} + 1))}" ;;
    *) printf '%s' "$p" ;;
  esac
}

json_get() { # json_get KEY < json : last string value of KEY
  tr -d '\n\r' | sed -nE 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' | head -n1
}

enabled() { [ -f "$STATE/enabled" ]; }

cget() { sed -n "s/^$2=//p" "$1" | head -n1; }
cfiles() { sed -n -e 's/^file=//p' -e 's/^touched=//p' "$1"; }

ago() { # seconds -> short text
  local s=$1
  if [ "$s" -lt 120 ]; then printf '%ss' "$s"
  elif [ "$s" -lt 7200 ]; then printf '%sm' $((s / 60))
  else printf '%sh' $((s / 3600)); fi
}

is_stale() { # claim file
  local u; u=$(cget "$1" updated); u=${u:-0}
  [ $(( $(now) - u )) -gt $((TTL_HOURS * 3600)) ]
}

set_field() { # file key value : replace the line "key: ..." inside the front matter
  local f=$1 k=$2 v=$3 tmp
  [ -f "$f" ] || return 0
  tmp="$f.relay.$$"
  awk -v k="$k" -v v="$v" '
    NR==1 && $0=="---" { fm=1; print; next }
    fm && $0=="---" { fm=0; print; next }
    fm && index($0, k ":")==1 { print k ": " v; next }
    { print }' "$f" > "$tmp" && mv "$tmp" "$f"
}

task_title() { # first "# " heading of a task file, else slug
  local f=$1 t
  t=$(sed -n 's/^# //p' "$f" 2>/dev/null | head -n1)
  printf '%s' "${t:-$2}"
}

log_rows() { # number of rows in work-log.md
  local n=0
  [ -f "$HDIR/work-log.md" ] && n=$(grep -c '^| 20' "$HDIR/work-log.md" 2> /dev/null)
  printf '%s' "${n:-0}"
}

append_row() { # owner-role slug-or-title slug status note
  local who=$1 title=$2 slug=$3 st=$4 note=$5
  ensure_log
  note=$(printf '%s' "$note" | tr '|\n' '/ ')
  title=$(printf '%s' "$title" | tr '|' '/')
  printf '| %s | %s | [%s](%s.md) | %s | %s |\n' "$(today)" "$who" "$title" "$slug" "$st" "$note" >> "$HDIR/work-log.md"
}

# ---------------------------------------------------------------- templates / init
ensure_log() {
  [ -f "$HDIR/work-log.md" ] && return 0
  mkdir -p "$HDIR"
  cat > "$HDIR/work-log.md" <<'EOF'
# Work log

Who took which task and how far it got, oldest first. The last row for a task is its latest state. Open the task link for the owner, branch, verification and what remains.

- Only `done` means the user checked and committed the work. `review` means the owner has finished and is waiting for review.
- Rows are never edited or deleted. Corrections are new rows. Finished tasks move to `archive/` with their rows.

| Date | Owner | Task | Status | Result or what to check next |
| --- | --- | --- | --- | --- |
EOF
}

write_if_missing() { # path ; content on stdin
  if [ -e "$1" ]; then cat > /dev/null; return 0; fi
  mkdir -p "$(dirname "$1")"; cat > "$1"; printf 'created %s\n' "${1#"$ROOT"/}"
}

cmd_init() {
  mkdir -p "$HDIR"
  write_if_missing "$HDIR/_TEMPLATE.md" <<'EOF'
---
owner: claude        # claude | codex | gemini | human | other agent name
status: todo         # todo | in-progress | blocked | review | done
branch: main         # work branch or worktree branch
updated: YYYY-MM-DD
---

# Task title

One or two lines on the goal.

## Done

-

## Next

-

## Blockers

- None
EOF
  write_if_missing "$HDIR/README.md" <<'EOF'
# handoff/

Agents and the user pass work to each other here.

1. One task, one file: `handoff/<slug>.md`. Copy `_TEMPLATE.md` to start.
2. Take a task with `relay.sh claim <slug>`, finish it with `relay.sh release`. Both update the front matter and `work-log.md` for you.
3. When you stop, fill in Done, Next and Blockers. Mark what you didn't verify.
4. `work-log.md` is append-only. Never edit earlier rows. Corrections are new rows.
5. Don't touch the files of a task another agent holds as `in-progress`.
6. A new session reads the digest first (or `current-state.md`), then only the task file it works on. It does not scan the rest of the repository. Don't read `archive/`.

Status flow: `todo -> in-progress -> review -> done`; `blocked` from and back to `in-progress`. `done` only after the user has checked and committed.
EOF
  write_if_missing "$HDIR/current-state.md" <<'EOF'
---
owner: human
status: todo
branch: main
updated: YYYY-MM-DD
---

# Current state

The summary a new agent reads first. Progress and history are in [work-log.md](work-log.md).

## Rules to keep

- Who commits and pushes, and what agents may do.
- Known failing tests that are expected.
- Environment facts (tool paths, versions, what only runs on the user's machine).

## Verification state

- What was run and what passed. What has not been run.
EOF
  ensure_log
  [ -f "$HDIR/work-log.md" ] && printf 'handoff/ is ready\n'
}

# ---------------------------------------------------------------- enable / status
cmd_enable() { mkdir -p "$STATE"; : > "$STATE/enabled"; printf 'relay hooks: ON (%s)\n' "$ROOT"; }
cmd_disable() { rm -f "$STATE/enabled"; printf 'relay hooks: OFF (%s)\n' "$ROOT"; }
cmd_status() {
  if enabled; then printf 'relay hooks: ON\n'; else printf 'relay hooks: OFF\n'; fi
  printf 'root: %s\nstate: %s\n' "$ROOT" "$STATE"
  local c n=0
  for c in "$CLAIMS"/*.claim; do
    [ -e "$c" ] || continue
    n=$((n + 1))
    printf 'claim: %s by %s (%s) %s ago%s\n' "$(cget "$c" slug)" "$(cget "$c" agent)" "$(cget "$c" role)" \
      "$(ago $(( $(now) - $(cget "$c" updated) )))" "$(is_stale "$c" && printf ' STALE')"
  done
  [ "$n" -eq 0 ] && printf 'claims: none\n'
  return 0
}

# ---------------------------------------------------------------- tasks list
list_tasks() { # slug|owner|status|updated
  ls "$HDIR"/*.md > /dev/null 2>&1 || return 0
  awk '
    FNR==1 { infm=($0=="---"); fn=FILENAME; sub(/.*[\/\\]/,"",fn); sub(/\.md$/,"",fn); o="";st="";u=""; next }
    infm && $0=="---" { infm=0
      if (fn!="README" && fn!="_TEMPLATE" && fn!="current-state" && fn!="work-log") print fn "|" o "|" st "|" u
      next }
    infm && /^owner:/ { sub(/^owner:[ \t]*/,""); sub(/[ \t]*#.*$/,""); o=$0 }
    infm && /^status:/ { sub(/^status:[ \t]*/,""); sub(/[ \t]*#.*$/,""); st=$0 }
    infm && /^updated:/ { sub(/^updated:[ \t]*/,""); sub(/[ \t]*#.*$/,""); u=$0 }
  ' "$HDIR"/*.md
}

# ---------------------------------------------------------------- digest
cmd_digest() {
  local source=startup agent=claude
  while [ $# -gt 0 ]; do case "$1" in
    --source) source=$2; shift 2 ;; --agent) agent=$2; shift 2 ;; *) shift ;; esac; done

  if [ ! -d "$HDIR" ]; then
    printf '[relay] No handoff/ folder yet. If several agents share this repo, run /relay:handoff once to set it up.\n'
    return 0
  fi

  local tasks inprog blocked review todo done_n total
  tasks=$(list_tasks)
  inprog=$(printf '%s\n' "$tasks" | awk -F'|' '$3=="in-progress"')
  blocked=$(printf '%s\n' "$tasks" | awk -F'|' '$3=="blocked"')
  review=$(printf '%s\n' "$tasks" | awk -F'|' '$3=="review"' | grep -c .)
  todo=$(printf '%s\n' "$tasks" | awk -F'|' '$3=="todo"' | grep -c .)
  done_n=$(printf '%s\n' "$tasks" | awk -F'|' '$3=="done"' | grep -c .)

  printf '[relay] handoff/: %s in-progress, %s blocked, %s review, %s todo, %s done.\n' \
    "$(printf '%s\n' "$inprog" | grep -c .)" "$(printf '%s\n' "$blocked" | grep -c .)" "$review" "$todo" "$done_n"

  local c n=0 shown_slugs=" "
  for c in "$CLAIMS"/*.claim; do
    [ -e "$c" ] || continue
    n=$((n + 1)); [ "$n" -gt "$DIGEST_MAX_ITEMS" ] && continue
    local f; f=$(cfiles "$c" | head -n4 | tr '\n' ',' | sed 's/,$//')
    printf 'HELD: %s by %s (%s), %s ago%s. Files: %s\n' "$(cget "$c" slug)" "$(cget "$c" agent)" "$(cget "$c" role)" \
      "$(ago $(( $(now) - $(cget "$c" updated) )))" "$(is_stale "$c" && printf ' [STALE: ask the user before taking it over]')" "${f:-none yet}"
    shown_slugs="$shown_slugs$(cget "$c" slug) "
  done
  [ "$n" -gt "$DIGEST_MAX_ITEMS" ] && printf '+%s more held tasks (relay.sh status)\n' $((n - DIGEST_MAX_ITEMS))

  local line slug owner st
  n=0
  while IFS='|' read -r slug owner st _; do
    [ -z "$slug" ] && continue
    case "$shown_slugs" in *" $slug "*) continue ;; esac
    n=$((n + 1)); [ "$n" -gt "$DIGEST_MAX_ITEMS" ] && continue
    printf '%s (no claim): %s, owner %s\n' "$(printf '%s' "$st" | tr 'a-z' 'A-Z')" "$slug" "$owner"
  done <<EOF
$(printf '%s\n%s\n' "$inprog" "$blocked")
EOF
  [ "$n" -gt "$DIGEST_MAX_ITEMS" ] && printf '+%s more open tasks\n' $((n - DIGEST_MAX_ITEMS))

  # rows added since this agent last looked
  mkdir -p "$STATE/seen"
  local rows seen newn
  rows=$(log_rows); seen=$(cat "$STATE/seen/$agent" 2>/dev/null || printf '%s' "$rows")
  newn=$((rows - seen))
  if [ "$newn" -gt 0 ] && [ "$source" != "clear" ]; then
    printf 'New log rows since you last looked (%s):\n' "$newn"
    grep '^| 20' "$HDIR/work-log.md" | tail -n "$(( newn < DIGEST_NEW_ROWS ? newn : DIGEST_NEW_ROWS ))" | while IFS= read -r row; do
      printf '%s\n' "${row:0:170}"
    done
  fi
  printf '%s' "$rows" > "$STATE/seen/$agent"

  [ "$rows" -gt "$LOG_NUDGE_ROWS" ] && printf 'work-log.md has %s rows. Consider /relay:handoff-compress.\n' "$rows"
  printf 'relay = bash "%s". Before you edit, respect HELD files. Start a task: relay claim <slug> --agent <you> --role "..." --files <paths>. Finish: relay release --status review --note "what was done; what is unverified". Read handoff/current-state.md and only the task files you need. Do not scan the repo or read handoff/archive/.\n' "$(self_path)"
}

self_path() { # absolute path of this script
  local s=${BASH_SOURCE[0]}
  case "$s" in /* | [A-Za-z]:*) printf '%s' "${s//\\//}" ;; *) printf '%s/%s' "$PWD" "$s" ;; esac
}

# ---------------------------------------------------------------- claim / release
my_claim_file() { # session id -> claim file of that session (first match)
  local c
  for c in "$CLAIMS"/*.claim; do
    [ -e "$c" ] || continue
    [ "$(cget "$c" session)" = "$1" ] && { printf '%s' "$c"; return 0; }
  done
  return 1
}

slug_rows() { # rows in work-log.md that mention this task
  local n=0
  [ -f "$HDIR/work-log.md" ] && n=$(grep -cF "($1.md)" "$HDIR/work-log.md" 2> /dev/null)
  printf '%s' "${n:-0}"
}

resolve_session() { printf '%s' "${1:-${RELAY_SESSION:-}}"; }

cmd_claim() {
  local slug="" agent=claude role="" sid="" files="" note="" tmpl_title=""
  [ $# -gt 0 ] && case "$1" in --*) ;; *) slug=$1; shift ;; esac
  while [ $# -gt 0 ]; do case "$1" in
    --agent) agent=$2; shift 2 ;; --role) role=$2; shift 2 ;; --session) sid=$2; shift 2 ;;
    --files) files=$2; shift 2 ;; --note) note=$2; shift 2 ;; --title) tmpl_title=$2; shift 2 ;; *) shift ;; esac; done
  printf '%s' "$slug" | grep -Eq '^[a-z0-9][a-z0-9._-]*$' || die "claim needs a slug like storm-gauge (lowercase, digits, - . _)"
  sid=$(resolve_session "$sid"); sid=${sid:-$agent}
  [ -d "$HDIR" ] || cmd_init > /dev/null
  mkdir -p "$CLAIMS"

  local cf="$CLAIMS/$slug.claim" mine other
  if mine=$(my_claim_file "$sid") && [ "$mine" != "$cf" ]; then
    printf 'You already hold %s. Release it first (relay.sh release).\n' "$(cget "$mine" slug)"; exit 3
  fi
  if [ -f "$cf" ] && [ "$(cget "$cf" session)" != "$sid" ] && ! is_stale "$cf"; then
    printf 'HELD: %s is held by %s (%s) since %s ago. Do not take it. Ask the user.\n' "$slug" "$(cget "$cf" agent)" "$(cget "$cf" role)" "$(ago $(( $(now) - $(cget "$cf" updated) )))"
    exit 3
  fi
  local started; started=$(cget "$cf" started 2> /dev/null); started=${started:-$(now)}
  {
    printf 'slug=%s\nagent=%s\nrole=%s\nsession=%s\nstarted=%s\nupdated=%s\nslug_rows=%s\nbranch=%s\n' \
      "$slug" "$agent" "$(printf '%s' "$role" | tr '\n' ' ')" "$sid" "$started" "$(now)" "$(slug_rows "$slug")" \
      "$(cd "$ROOT" && git branch --show-current 2> /dev/null)"
    printf '%s\n' "$files" | tr ',' '\n' | sed '/^$/d; s/^/file=/'
  } > "$cf.tmp" && mv "$cf.tmp" "$cf"

  # warn when declared files overlap another claim
  local oc
  for oc in "$CLAIMS"/*.claim; do
    [ -e "$oc" ] || continue; [ "$oc" = "$cf" ] && continue; is_stale "$oc" && continue
    local p
    for p in $(printf '%s' "$files" | tr ',' ' '); do
      matches "$p" "$oc" && printf 'WARNING: %s overlaps files held by %s (%s)\n' "$p" "$(cget "$oc" agent)" "$(cget "$oc" slug)"
    done
  done

  # task file: create or update front matter
  local tf="$HDIR/$slug.md"
  if [ ! -f "$tf" ]; then
    cat > "$tf" <<EOF
---
owner: $agent
status: in-progress
branch: $(cget "$cf" branch)
updated: $(today)
---

# ${tmpl_title:-$slug}

${note:-Goal: fill in.}

## Done

-

## Next

-

## Blockers

- None
EOF
  else
    set_field "$tf" owner "$agent"; set_field "$tf" status in-progress
    set_field "$tf" branch "$(cget "$cf" branch)"; set_field "$tf" updated "$(today)"
  fi
  append_row "$agent${role:+ · $role}" "$(task_title "$tf" "$slug")" "$slug" in-progress "Started.${note:+ $note}${files:+ Files: $files}"
  printf 'claimed %s (session %s)\n' "$slug" "$sid"
}

matches() { # relative file, claim file
  local f=$1 pat
  while IFS= read -r pat; do
    [ -z "$pat" ] && continue
    pat=${pat%/}
    case "$f" in "$pat" | "$pat"/*) return 0 ;; esac
    # shellcheck disable=SC2254
    case "$f" in $pat) return 0 ;; esac
  done <<EOF
$(cfiles "$2")
EOF
  return 1
}

cmd_release() {
  local slug="" sid="" status=review note="" force=0
  [ $# -gt 0 ] && case "$1" in --*) ;; *) slug=$1; shift ;; esac
  while [ $# -gt 0 ]; do case "$1" in
    --status) status=$2; shift 2 ;; --note) note=$2; shift 2 ;; --session) sid=$2; shift 2 ;; --force) force=1; shift ;; *) shift ;; esac; done
  sid=$(resolve_session "$sid")
  local cf=""
  if [ -n "$slug" ]; then cf="$CLAIMS/$slug.claim"
  else cf=$(my_claim_file "${sid:-claude}") || die "No claim held by this session."; slug=$(cget "$cf" slug); fi
  [ -f "$cf" ] || die "No claim for $slug."
  if [ "$force" -eq 0 ] && [ -n "$sid" ] && [ "$(cget "$cf" session)" != "$sid" ] && [ "$(cget "$cf" session)" != "claude" ]; then
    printf '%s is held by %s. Use --force only if the user says so.\n' "$slug" "$(cget "$cf" agent)"; exit 3
  fi
  case "$status" in todo | in-progress | blocked | review | done) ;; *) die "bad --status $status" ;; esac
  local agent role n tf files
  agent=$(cget "$cf" agent); role=$(cget "$cf" role); tf="$HDIR/$slug.md"
  n=$(cfiles "$cf" | grep -c .)
  files=$(cfiles "$cf" | head -n5 | tr '\n' ',' | sed 's/,$//')
  set_field "$tf" status "$status"; set_field "$tf" updated "$(today)"
  append_row "$agent${role:+ · $role}" "$(task_title "$tf" "$slug")" "$slug" "$status" "${note:-Released.}${files:+ Files: $files$( [ "$n" -gt 5 ] && printf ' (+%s)' $((n - 5)))}"
  rm -f "$cf"
  printf 'released %s as %s\n' "$slug" "$status"
}

cmd_log() { # add a row for a task without claiming or releasing it
  local slug="" agent=claude role="" status="" note="" sid=""
  [ $# -gt 0 ] && case "$1" in --*) ;; *) slug=$1; shift ;; esac
  while [ $# -gt 0 ]; do case "$1" in
    --agent) agent=$2; shift 2 ;; --role) role=$2; shift 2 ;; --status) status=$2; shift 2 ;; --note) note=$2; shift 2 ;; *) shift ;; esac; done
  local tf="$HDIR/$slug.md"
  [ -f "$tf" ] || die "no task file handoff/$slug.md"
  if [ -n "$status" ]; then
    case "$status" in todo | in-progress | blocked | review | done) ;; *) die "bad --status $status" ;; esac
    set_field "$tf" status "$status"
  else
    status=$(sed -n 's/^status:[ ]*//p' "$tf" | head -n1 | sed 's/[ ]*#.*$//')
  fi
  set_field "$tf" updated "$(today)"
  append_row "$agent${role:+ · $role}" "$(task_title "$tf" "$slug")" "$slug" "${status:-unknown}" "$note"
  printf 'logged %s (%s)\n' "$slug" "$status"
}

cmd_mine() { # files this session edited (for /relay:commit)
  local sid=""
  while [ $# -gt 0 ]; do case "$1" in --session) sid=$2; shift 2 ;; *) shift ;; esac; done
  sid=$(resolve_session "$sid"); [ -z "$sid" ] && die "no session id (set RELAY_SESSION or pass --session)"
  local cf
  if cf=$(my_claim_file "$sid"); then
    printf 'task: %s\n' "$(cget "$cf" slug)"
    sed -n 's/^touched=//p' "$cf"
  elif [ -f "$STATE/session/$sid.touched" ]; then
    printf 'task: (none)\n'; cat "$STATE/session/$sid.touched"
  else
    printf 'task: (none)\n'
  fi
}

# ---------------------------------------------------------------- check / touch / end
cmd_check() {
  local file="" sid=""
  while [ $# -gt 0 ]; do case "$1" in --file) file=$2; shift 2 ;; --session) sid=$2; shift 2 ;; *) shift ;; esac; done
  sid=$(resolve_session "$sid"); [ -z "$file" ] && return 0
  local rel c; rel=$(rel_path "$file")
  case "$rel" in handoff/*) return 0 ;; esac
  for c in "$CLAIMS"/*.claim; do
    [ -e "$c" ] || continue
    [ "$(cget "$c" session)" = "$sid" ] && continue
    is_stale "$c" && continue
    if matches "$rel" "$c"; then
      printf 'relay: %s is held by %s (%s, task %s, %s ago). Another agent may be editing it.' "$rel" "$(cget "$c" agent)" "$(cget "$c" role)" "$(cget "$c" slug)" "$(ago $(( $(now) - $(cget "$c" updated) )))"
      return 0
    fi
  done
  return 0
}

cmd_touch() {
  local file="" sid=""
  while [ $# -gt 0 ]; do case "$1" in --file) file=$2; shift 2 ;; --session) sid=$2; shift 2 ;; *) shift ;; esac; done
  sid=$(resolve_session "$sid"); [ -z "$file" ] || [ -z "$sid" ] && return 0
  local rel cf; rel=$(rel_path "$file")
  case "$rel" in handoff/*) return 0 ;; esac
  mkdir -p "$STATE/session"
  if cf=$(my_claim_file "$sid"); then
    cfiles "$cf" | grep -Fxq "$rel" || printf 'touched=%s\n' "$rel" >> "$cf"
    sed -i.bak "s/^updated=.*/updated=$(now)/" "$cf" 2> /dev/null && rm -f "$cf.bak"
  else
    grep -Fxq "$rel" "$STATE/session/$sid.touched" 2> /dev/null || printf '%s\n' "$rel" >> "$STATE/session/$sid.touched"
  fi
}

cmd_end() {
  local sid=""
  while [ $# -gt 0 ]; do case "$1" in --session) sid=$2; shift 2 ;; *) shift ;; esac; done
  sid=$(resolve_session "$sid"); [ -z "$sid" ] && return 0
  local cf
  if cf=$(my_claim_file "$sid"); then
    local slug rows0 rows1 n
    slug=$(cget "$cf" slug); rows0=$(cget "$cf" slug_rows); rows1=$(slug_rows "$slug")
    n=$(grep -c '^touched=' "$cf")
    # the claim wrote one row itself, so "nothing logged" means no more rows about this task than that
    if [ ! -f "$STATE/no-auto-row" ] && [ "$n" -gt 0 ] && [ "$rows1" -le $((${rows0:-0} + 1)) ]; then
      append_row "$(cget "$cf" agent) (auto) · session ended" "$(task_title "$HDIR/$slug.md" "$slug")" "$slug" in-progress \
        "Session ended without a handoff update. $n file(s) touched: $(sed -n 's/^touched=//p' "$cf" | head -n4 | tr '\n' ',' | sed 's/,$//'). Unverified."
    fi
    rm -f "$cf"
  fi
  rm -f "$STATE/session/$sid.touched" "$STATE/hinted/$sid" 2> /dev/null
  return 0
}

# ---------------------------------------------------------------- archive
cmd_archive() {
  local dry=0; [ "${1:-}" = "--dry-run" ] && dry=1
  [ -d "$HDIR" ] || die "no handoff/ folder"
  local slugs; slugs=$(list_tasks | awk -F'|' '$3=="done" {print $1}')
  [ -z "$slugs" ] && { printf 'nothing to archive (no done tasks)\n'; return 0; }
  local s moved_files=0 moved_rows=0
  local plan="$STATE/archive.plan"; mkdir -p "$STATE"; : > "$plan"
  for s in $slugs; do
    # only when the last log row of the task says done (or there are no rows)
    local last; last=$(grep -F "($s.md)" "$HDIR/work-log.md" 2> /dev/null | tail -n1)
    case "$last" in "" | *"| done |"*) printf '%s\n' "$s" >> "$plan" ;; esac
  done
  [ -s "$plan" ] || { printf 'nothing to archive\n'; return 0; }
  for s in $(cat "$plan"); do
    moved_files=$((moved_files + 1))
    moved_rows=$((moved_rows + $(grep -cF "($s.md)" "$HDIR/work-log.md" 2> /dev/null | head -n1)))
  done
  printf 'archive: %s task file(s), %s log row(s)\n' "$moved_files" "$moved_rows"
  for s in $(cat "$plan"); do printf '  %s\n' "$s"; done
  [ "$dry" -eq 1 ] && { rm -f "$plan"; return 0; }

  mkdir -p "$HDIR/archive"
  local al="$HDIR/archive/work-log.md"
  [ -f "$al" ] || {
    printf '# Archived work log\n\nRows of finished tasks, moved unchanged from ../work-log.md. Agents do not read this folder.\n\n| Date | Owner | Task | Status | Result or what to check next |\n| --- | --- | --- | --- | --- |\n' > "$al"
  }
  local tmp="$HDIR/work-log.md.relay.$$"
  cp "$HDIR/work-log.md" "$tmp"
  for s in $(cat "$plan"); do
    grep -F "($s.md)" "$HDIR/work-log.md" >> "$al"
    grep -vF "($s.md)" "$tmp" > "$tmp.2" || true; mv "$tmp.2" "$tmp"
    [ -f "$HDIR/$s.md" ] && mv "$HDIR/$s.md" "$HDIR/archive/$s.md"
  done
  mv "$tmp" "$HDIR/work-log.md"
  grep -q 'archive/work-log.md' "$HDIR/work-log.md" || printf '\nFinished tasks and their rows: [archive/work-log.md](archive/work-log.md). Agents do not read it.\n' >> "$HDIR/work-log.md"
  rm -f "$plan"
  printf 'archived. Review with git diff, then commit with /relay:commit.\n'
}

# ---------------------------------------------------------------- hook entry (Claude Code)
# Edit hooks run on every file change, so they use only bash builtins (no sed, awk, git, date):
# the common case (hooks off, or no conflict) starts no other process.
fast_now() { if printf -v FAST_NOW '%(%s)T' -1 2> /dev/null; then :; else FAST_NOW=$(date +%s); fi; }

fast_ctx() { # walk up from $1 to find the repository; sets ROOT and STATE
  local d=${1//\\\\//}; d=${d//\\//}
  case "$d" in /[a-zA-Z]/*) d="${d:1:1}:${d:2}" ;; esac
  local start=$d line gd
  ROOT=""; STATE=""
  while :; do
    if [ -d "$d/.git" ]; then ROOT=$d; STATE="$d/.git/relay"; return 0
    elif [ -f "$d/.git" ]; then
      read -r line < "$d/.git"; gd=${line#gitdir: }; gd=${gd//\\//}
      ROOT=$d; STATE="${gd%/worktrees/*}/relay"; return 0
    fi
    case "$d" in */*) d=${d%/*} ;; *) break ;; esac
    [ -z "$d" ] && break
  done
  ROOT=$start; STATE="$start/.relay"
}

fast_hook() { # event, json
  local ev=$1 in=$2 re sid="" cwd="" file="" rel p pl rl
  re='"session_id"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && sid=${BASH_REMATCH[1]}
  re='"cwd"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && cwd=${BASH_REMATCH[1]}
  re='"(file_path|notebook_path)"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && file=${BASH_REMATCH[2]}
  [ -z "$cwd" ] && cwd=${CLAUDE_PROJECT_DIR:-$PWD}
  [ -z "$file" ] && return 0
  fast_ctx "$cwd"
  [ -f "$STATE/enabled" ] || return 0

  p=${file//\\\\//}; p=${p//\\//}
  case "$p" in /[a-zA-Z]/*) p="${p:1:1}:${p:2}" ;; esac
  pl=$p; rl=$ROOT
  if [ "${BASH_VERSINFO[0]}" -ge 4 ]; then pl=${p,,}; rl=${ROOT,,}; fi
  case "$pl" in "$rl"/*) rel=${p:$((${#ROOT} + 1))} ;; *) rel=$p ;; esac
  case "$rel" in handoff/*) return 0 ;; esac

  fast_now
  local c line mine="" mine_lines=() conflict=""
  for c in "$STATE"/claims/*.claim; do
    [ -f "$c" ] || continue
    local c_slug="" c_agent="" c_role="" c_session="" c_updated=0 pats=() lines=()
    while IFS= read -r line || [ -n "$line" ]; do
      lines+=("$line")
      case "$line" in
        slug=*) c_slug=${line#*=} ;; agent=*) c_agent=${line#*=} ;; role=*) c_role=${line#*=} ;;
        session=*) c_session=${line#*=} ;; updated=*) c_updated=${line#*=} ;;
        file=* | touched=*) pats+=("${line#*=}") ;;
      esac
    done < "$c"
    if [ "$c_session" = "$sid" ] && [ -n "$sid" ]; then
      mine=$c; mine_lines=("${lines[@]}"); continue
    fi
    [ $((FAST_NOW - c_updated)) -gt $((TTL_HOURS * 3600)) ] && continue
    if [ -z "$conflict" ]; then
      local pat
      for pat in "${pats[@]}"; do
        pat=${pat%/}
        # shellcheck disable=SC2254
        case "$rel" in "$pat" | "$pat"/*) ;; $pat) ;; *) continue ;; esac
        conflict="relay: $rel is held by $c_agent ($c_role, task $c_slug, $(((FAST_NOW - c_updated) / 60)) min ago). Another agent may be editing it."
        break
      done
    fi
  done

  if [ "$ev" = "pre-edit" ]; then
    if [ -n "$conflict" ]; then emit_ask "$conflict Continue?"; return 0; fi
    if [ -z "$mine" ] && [ -n "$sid" ] && [ ! -f "$STATE/hinted/$sid" ]; then
      mkdir -p "$STATE/hinted" && : > "$STATE/hinted/$sid"
      emit_context PreToolUse "[relay] You hold no task. If this is real work, run: bash \"${BASH_SOURCE[0]//\\//}\" claim <slug> --agent <you> --role \"...\" --files <paths>. Small fixes can skip it."
    fi
    return 0
  fi

  # post-edit: remember the file on the session's claim (or on a loose list)
  [ -z "$sid" ] && return 0
  if [ -n "$mine" ]; then
    local l seen=0 out=()
    for l in "${mine_lines[@]}"; do
      case "$l" in
        updated=*) out+=("updated=$FAST_NOW") ;;
        *) out+=("$l"); [ "$l" = "touched=$rel" ] || [ "$l" = "file=$rel" ] && seen=1 ;;
      esac
    done
    [ "$seen" -eq 0 ] && out+=("touched=$rel")
    printf '%s\n' "${out[@]}" > "$mine"
  else
    mkdir -p "$STATE/session"
    printf '%s\n' "$rel" >> "$STATE/session/$sid.touched"
  fi
}

cmd_hook() {
  local ev=$1 in sid cwd file source
  IFS= read -r -d '' in || true
  case "$ev" in pre-edit | post-edit) fast_hook "$ev" "$in"; exit 0 ;; esac
  cwd=$(printf '%s' "$in" | json_get cwd); [ -z "$cwd" ] && cwd=${CLAUDE_PROJECT_DIR:-$PWD}
  init_ctx "$(norm "$cwd")"
  enabled || exit 0
  sid=$(printf '%s' "$in" | json_get session_id)
  case "$ev" in
    session-start)
      source=$(printf '%s' "$in" | json_get source)
      [ -n "${CLAUDE_ENV_FILE:-}" ] && [ -n "$sid" ] && printf 'export RELAY_SESSION=%s\n' "$sid" >> "$CLAUDE_ENV_FILE"
      local out; out=$(cmd_digest --source "${source:-startup}")
      [ -z "${CLAUDE_ENV_FILE:-}" ] && [ -n "$sid" ] && out="$out Your relay session id: $sid (pass --session $sid to relay.sh)."
      emit_context SessionStart "$out" ;;
    pre-edit)
      file=$(printf '%s' "$in" | json_get file_path); [ -z "$file" ] && file=$(printf '%s' "$in" | json_get notebook_path)
      [ -z "$file" ] && exit 0
      local msg; msg=$(cmd_check --file "$file" --session "$sid")
      if [ -n "$msg" ]; then emit_ask "$msg Continue?"; exit 0; fi
      local rel; rel=$(rel_path "$file")
      case "$rel" in handoff/*) exit 0 ;; esac
      if [ -n "$sid" ] && ! my_claim_file "$sid" > /dev/null; then
        mkdir -p "$STATE/hinted"
        if [ ! -f "$STATE/hinted/$sid" ]; then
          : > "$STATE/hinted/$sid"
          emit_context PreToolUse "[relay] You hold no task. If this is real work, run: relay.sh claim <slug> --agent claude --role \"...\" --files <paths>. Small fixes can skip it."
        fi
      fi ;;
    post-edit)
      file=$(printf '%s' "$in" | json_get file_path); [ -n "$file" ] && cmd_touch --file "$file" --session "$sid" ;;
    session-end)
      cmd_end --session "$sid" ;;
    *) exit 0 ;;
  esac
  exit 0
}

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN{ORS="\\n"} {print}' | sed 's/\\n$//'; }
emit_context() { # event text
  printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$1" "$(json_escape "$2")"
}
emit_ask() { # text
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$(json_escape "$1")"
}

# ---------------------------------------------------------------- main
main() {
  local cmd=${1:-help}; shift || true
  case "$cmd" in
    hook) cmd_hook "${1:-}"; return ;;
    help | -h | --help) sed -n '2,/^set -u/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; return 0 ;;
  esac
  init_ctx "$PWD"
  case "$cmd" in
    init) cmd_init ;; enable) cmd_enable ;; disable) cmd_disable ;; status) cmd_status ;;
    digest) cmd_digest "$@" ;; claim) cmd_claim "$@" ;; release) cmd_release "$@" ;;
    log) cmd_log "$@" ;; mine) cmd_mine "$@" ;;
    check) cmd_check "$@" ;; touch) cmd_touch "$@" ;; end) cmd_end "$@" ;; archive) cmd_archive "$@" ;;
    *) die "unknown command: $cmd (try: relay.sh help)" ;;
  esac
}
main "$@"

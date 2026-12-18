#!/usr/bin/env bash
# relay.sh - claims, digest and archive for the handoff/ folder.
# Needs only bash (3.2 or newer) and common POSIX tools. No jq, no node, no python.
#
# Usage: relay.sh <command> [options]        (every command accepts --agent NAME)
#   init                         create missing handoff/ files (never overwrites)
#   enable | disable | status    turn the hooks on or off for this repository
#   digest [--source S]          short summary of open work (what the hook injects)
#   claim <slug> [--role R] [--files a,b] [--title T] [--note N] [--force]
#   release [<slug>] [--status review|done|blocked|todo] [--note N] [--force]
#   log <slug> [--status S] [--note N] [--role R]    add a log row, update the task file
#   mine                         files you changed (what the commit skill stages)
#   check --file PATH            print a message if another agent holds PATH
#   touch --file PATH            remember that you edited PATH
#   review-old [--days N]        list review tasks not updated for N days (default 30)
#   done <slug>...               mark tasks done (only after the user has checked them)
#   archive [--dry-run]          move done tasks and their log rows to handoff/archive/
#   hook <event>                 entry point for Claude Code hooks (reads JSON on stdin)
#
# Who you are: the agent name (--agent, or $RELAY_AGENT, default "claude") plus the
# folder you work in. One agent holds one task per folder at a time.
set -u

TTL_HOURS=${RELAY_TTL_HOURS:-24}
MAX_ITEMS=8
MAX_NEW_ROWS=5
WARN_STATE_LINES=60
WARN_LOG_ROWS=200
WARN_REVIEW_OLD=20
WARN_TASK_LINES=150
ME=${RELAY_AGENT:-claude}
FORCE=0
LOCKED=0

# ---------------------------------------------------------------- small helpers
die() { printf '%s\n' "$*" >&2; exit 2; }

now() { if printf -v NOW '%(%s)T' -1 2> /dev/null; then :; else NOW=$(date +%s); fi; }
today() { date +%F; }

lc() { # lowercase into LCV
  if [ "${BASH_VERSINFO[0]}" -ge 4 ]; then eval 'LCV=${1,,}'; else LCV=$(printf '%s' "$1" | tr 'A-Z' 'a-z'); fi
}

norm_path() { # normalise a path into NP: slashes, C:/ drive form, no trailing slash
  local p=$1
  p=${p//\\\\//}; p=${p//\\//}
  while [ "${p#?*//}" != "$p" ]; do p="${p%%//*}/${p#*//}"; done
  case "$p" in /[a-zA-Z]/*) p="${p:1:1}:${p:2}" ;; esac
  case "$p" in [a-z]:*) [ "${BASH_VERSINFO[0]}" -ge 4 ] && eval 'p=${p^}' ;; esac
  while [ "${p#./}" != "$p" ]; do p=${p#./}; done
  case "$p" in
    */..* | */./*) # resolve . and .. segments
      local oldifs=$IFS seg out=() i
      IFS=/; set -f
      for seg in $p; do
        if [ "$seg" = ".." ] && [ "${#out[@]}" -gt 0 ]; then
          i=$((${#out[@]} - 1))
          case "${out[$i]}" in .. | "" | [A-Za-z]:) out+=("$seg") ;; *) unset "out[$i]"; out=(${out[@]+"${out[@]}"}) ;; esac
        elif [ "$seg" != "." ]; then out+=("$seg"); fi
      done
      p="${out[*]}"
      IFS=$oldifs; set +f ;;
  esac
  case "$p" in ?*/) p=${p%/} ;; esac
  NP=$p
}

ctx() { # find the repository from a start folder: ROOT, GITDIR, STATE, HDIR, CLAIMS
  norm_path "${1:-$PWD}"
  local d=$NP start=$NP line gd common=""
  ROOT=""; GITDIR=""
  while :; do
    if [ -d "$d/.git" ]; then ROOT=$d; GITDIR="$d/.git"; common=$GITDIR; break
    elif [ -f "$d/.git" ]; then
      line=""; IFS= read -r line < "$d/.git" || true
      line=${line%$'\r'}; gd=${line#gitdir: }
      norm_path "$gd"; gd=$NP
      case "$gd" in /* | [A-Za-z]:*) ;; *) gd="$d/$gd" ;; esac
      ROOT=$d; GITDIR=$gd
      case "$gd" in */worktrees/*) common=${gd%/worktrees/*} ;; *) common=$gd ;; esac
      break
    fi
    case "$d" in */*) d=${d%/*} ;; *) break ;; esac
    [ -z "$d" ] && break
  done
  if [ -z "$ROOT" ]; then ROOT=$start; STATE="$ROOT/.relay"; else STATE="$common/relay"; fi
  HDIR="$ROOT/handoff"; CLAIMS="$STATE/claims"
  lc "$ROOT"; ROOT_LC=$LCV
  IDK="$ME@${ROOT_LC//[^a-z0-9]/_}"
}

rel_of() { # path relative to ROOT, into REL
  norm_path "$1"
  local p=$NP
  lc "$p"
  case "$LCV" in
    "$ROOT_LC") REL="." ;;
    "$ROOT_LC"/*) REL=${p:$((${#ROOT} + 1))} ;;
    *) REL=$p ;;
  esac
}

enabled() { [ -f "$STATE/enabled" ]; }

cur_branch() { # current branch into BR, without starting git
  BR=""
  local l=""
  if [ -n "$GITDIR" ] && [ -f "$GITDIR/HEAD" ]; then
    IFS= read -r l < "$GITDIR/HEAD" || true
    l=${l%$'\r'}
    case "$l" in "ref: refs/heads/"*) BR=${l#ref: refs/heads/} ;; *) BR="(detached)" ;; esac
  fi
}

ago() { # seconds into AGO
  local s=$1
  if [ "$s" -lt 120 ]; then AGO="${s}s"
  elif [ "$s" -lt 7200 ]; then AGO="$((s / 60))m"
  elif [ "$s" -lt 172800 ]; then AGO="$((s / 3600))h"
  else AGO="$((s / 86400))d"; fi
}

# ---------------------------------------------------------------- claim files
read_claim() { # file -> C_* variables
  C_slug=""; C_agent=""; C_role=""; C_root=""; C_session=""; C_started=0; C_updated=0; C_branch=""
  C_files=(); C_touched=()
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case "$line" in
      slug=*) C_slug=${line#*=} ;; agent=*) C_agent=${line#*=} ;; role=*) C_role=${line#*=} ;;
      root=*) C_root=${line#*=} ;; session=*) C_session=${line#*=} ;; started=*) C_started=${line#*=} ;;
      updated=*) C_updated=${line#*=} ;; branch=*) C_branch=${line#*=} ;;
      file=*) C_files+=("${line#*=}") ;; touched=*) C_touched+=("${line#*=}") ;;
    esac
  done < "$1"
}

write_claim() { # file <- C_* variables
  local f
  {
    printf 'slug=%s\nagent=%s\nrole=%s\nroot=%s\nsession=%s\nstarted=%s\nupdated=%s\nbranch=%s\n' \
      "$C_slug" "$C_agent" "$C_role" "$C_root" "$C_session" "$C_started" "$C_updated" "$C_branch"
    for f in ${C_files[@]+"${C_files[@]}"}; do printf 'file=%s\n' "$f"; done
    for f in ${C_touched[@]+"${C_touched[@]}"}; do printf 'touched=%s\n' "$f"; done
  } > "$1.tmp.$$" && mv -f "$1.tmp.$$" "$1"
}

claim_is_mine() { # uses C_agent, C_root
  [ "$C_agent" = "$ME" ] || return 1
  lc "$C_root"; [ "$LCV" = "$ROOT_LC" ]
}
claim_is_stale() { [ $((NOW - C_updated)) -gt $((TTL_HOURS * 3600)) ]; }

covers() { # does file-or-folder $1 cover path $2 ?
  local a b
  lc "$1"; a=$LCV; lc "$2"; b=$LCV
  [ "$a" = "." ] && return 0
  case "$b" in "$a" | "$a"/*) return 0 ;; esac
  return 1
}
overlaps() { covers "$1" "$2" || covers "$2" "$1"; }

claim_holds() { # does the loaded claim hold path $1 ?
  local p
  for p in ${C_files[@]+"${C_files[@]}"} ${C_touched[@]+"${C_touched[@]}"}; do
    covers "$p" "$1" && return 0
  done
  return 1
}

find_mine() { # path of my claim file into MINE (empty if none)
  MINE=""
  local c
  for c in "$CLAIMS"/*.claim; do
    [ -f "$c" ] || continue
    read_claim "$c"
    if claim_is_mine; then MINE=$c; return 0; fi
  done
  return 1
}

find_conflict() { # path -> CONFLICT text (empty if free); also sets MINE
  CONFLICT=""; MINE=""
  local c rel=$1
  now
  for c in "$CLAIMS"/*.claim; do
    [ -f "$c" ] || continue
    read_claim "$c"
    if claim_is_mine; then MINE=$c; continue; fi
    [ -n "$CONFLICT" ] && continue
    claim_is_stale && continue
    if claim_holds "$rel"; then
      ago $((NOW - C_updated))
      CONFLICT="relay: $rel is held by $C_agent (${C_role:-no role}, task $C_slug, last active $AGO ago)."
    fi
  done
}

lock() {
  mkdir -p "$STATE"
  local i=0
  while ! mkdir "$STATE/lock" 2> /dev/null; do
    i=$((i + 1))
    if [ "$i" -gt 40 ]; then rmdir "$STATE/lock" 2> /dev/null; i=0; fi
    sleep 0.1
  done
  LOCKED=1
}
unlock() { [ "$LOCKED" -eq 1 ] && rmdir "$STATE/lock" 2> /dev/null; LOCKED=0; return 0; }

# ---------------------------------------------------------------- handoff files
set_field() { # file key value : replace "key: ..." inside the front matter
  local f=$1 k=$2 v=${3//\\/\\\\} tmp
  [ -f "$f" ] || return 0
  tmp="$f.relay.$$"
  awk -v k="$k" -v v="$v" '
    { cr = sub(/\r$/, "") ? "\r" : "" }
    NR==1 && $0=="---" { fm=1; print $0 cr; next }
    fm && $0=="---" { fm=0; print $0 cr; next }
    fm && index($0, k ":")==1 { print k ": " v cr; next }
    { print $0 cr }' "$f" > "$tmp" && mv -f "$tmp" "$f"
}

get_field() { # file key -> FIELD
  FIELD=$(awk -v k="$2" '
    { sub(/\r$/, "") }
    NR==1 && $0=="---" { fm=1; next }
    fm && $0=="---" { exit }
    fm && index($0, k ":")==1 { sub("^" k ":[ \t]*", ""); sub(/[ \t]*#.*$/, ""); print; exit }' "$1" 2> /dev/null)
}

task_title() { # file slug -> TITLE
  TITLE=$(sed -n 's/^# //p' "$1" 2> /dev/null | head -n1 | tr -d '\r')
  TITLE=${TITLE:-$2}
}

log_rows() { # number of rows in work-log.md -> ROWS
  ROWS=0
  [ -f "$HDIR/work-log.md" ] && ROWS=$(grep -c '^| 20' "$HDIR/work-log.md" 2> /dev/null)
  ROWS=${ROWS:-0}
}

ensure_log() {
  [ -f "$HDIR/work-log.md" ] && return 0
  mkdir -p "$HDIR"
  cat > "$HDIR/work-log.md" << 'EOF'
# Work log

Who did what, oldest first. The last row for a task is its latest state. Open the task link for the owner, branch, verification and what remains.

- Only `done` means the user checked and committed the work. `review` means the owner has finished and is waiting for review.
- Rows are never edited or deleted. Corrections are new rows. Finished tasks move to `archive/` with their rows.

| Date | Owner | Task | Status | Result or what to check next |
| --- | --- | --- | --- | --- |
EOF
}

append_row() { # who title slug status note
  local note=$5 title=$2 row tmp
  ensure_log
  note=$(printf '%s' "$note" | tr '|\n\r' '/  ')
  title=${title//|//}
  row="| $(today) | $1 | [$title]($3.md) | $4 | $note |"
  if grep -q '^Finished tasks and their rows:' "$HDIR/work-log.md" 2> /dev/null; then
    # keep the row inside the table, above the link line that archive leaves at the end
    tmp="$HDIR/work-log.md.relay.$$"
    ROW="$row" awk '
      { sub(/\r$/, ""); lines[NR]=$0 }
      END {
        cut=0
        for (i=1;i<=NR;i++) if (lines[i] ~ /^Finished tasks and their rows:/) cut=i
        last=cut-1; while (last>0 && lines[last] ~ /^[ \t]*$/) last--
        for (i=1;i<=last;i++) print lines[i]
        print ENVIRON["ROW"]
        print ""
        for (i=cut;i<=NR;i++) print lines[i]
      }' "$HDIR/work-log.md" > "$tmp" && mv -f "$tmp" "$HDIR/work-log.md"
  else
    [ -n "$(tail -c1 "$HDIR/work-log.md")" ] && printf '\n' >> "$HDIR/work-log.md"
    printf '%s\n' "$row" >> "$HDIR/work-log.md"
  fi
}

list_tasks() { # slug|owner|status|updated|lines
  ls "$HDIR"/*.md > /dev/null 2>&1 || return 0
  awk '
    function flush() { if (fn!="" && seen && fn!="README" && fn!="_TEMPLATE" && fn!="current-state" && fn!="work-log") print fn "|" o "|" st "|" u "|" n }
    FNR==1 { flush(); fn=FILENAME; sub(/.*[\/\\]/,"",fn); sub(/\.md$/,"",fn); o="";st="";u="";n=0;seen=0 }
    { sub(/\r$/, ""); n=FNR }
    FNR==1 { infm=($0=="---"); next }
    infm && $0=="---" { infm=0; seen=1; next }
    infm && /^owner:/ { sub(/^owner:[ \t]*/,""); sub(/[ \t]*#.*$/,""); o=$0 }
    infm && /^status:/ { sub(/^status:[ \t]*/,""); sub(/[ \t]*#.*$/,""); st=$0 }
    infm && /^updated:/ { sub(/^updated:[ \t]*/,""); sub(/[ \t]*#.*$/,""); u=$0 }
    END { flush() }
  ' "$HDIR"/*.md
}

days_ago() { date -d "$1 days ago" +%F 2> /dev/null || date -v-"$1"d +%F 2> /dev/null || printf '0000-00-00'; }

# ---------------------------------------------------------------- init
write_if_missing() { # path ; content on stdin
  if [ -e "$1" ]; then cat > /dev/null; return 0; fi
  mkdir -p "$(dirname "$1")"; cat > "$1"; printf 'created %s\n' "${1#"$ROOT"/}"
}

cmd_init() {
  mkdir -p "$HDIR"
  write_if_missing "$HDIR/_TEMPLATE.md" << 'EOF'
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
  write_if_missing "$HDIR/README.md" << 'EOF'
# handoff/

Agents and the user pass work to each other here.

1. One task, one file: `handoff/<slug>.md`. Copy `_TEMPLATE.md` to start.
2. Take a task with `relay.sh claim <slug>`, finish it with `relay.sh release`. Both update the front matter and `work-log.md` for you. One agent holds one task per folder at a time.
3. When you stop, fill in Done, Next and Blockers. Mark what you didn't verify.
4. `work-log.md` is append-only. Never edit earlier rows. Corrections are new rows.
5. Don't touch the files of a task another agent holds. Don't switch branches while another agent holds a task in the same folder.
6. A new session reads the digest and only the task file it works on. It does not scan the rest of the repository, read all of `work-log.md`, or read `archive/`.

Status flow: `todo -> in-progress -> review -> done`; `blocked` from and back to `in-progress`. `done` only after the user has checked and committed.
EOF
  write_if_missing "$HDIR/current-state.md" << 'EOF'
---
owner: human
status: todo
branch: main
updated: YYYY-MM-DD
---

# Current state

Background for agents. Keep it under about 40 lines. Rules that must always hold belong in AGENTS.md or CLAUDE.md, not here. Progress and history are in [work-log.md](work-log.md).

## Rules to keep

- Who commits and pushes, and what agents may do.
- Known failing tests that are expected.
- Environment facts (tool paths, versions, what only runs on the user's machine).

## Verification state

- What was run and what passed. What has not been run.
EOF
  ensure_log
  printf 'handoff/ is ready\n'
}

# ---------------------------------------------------------------- enable / status
cmd_enable() { mkdir -p "$STATE"; : > "$STATE/enabled"; printf 'relay hooks: ON (%s)\n' "$ROOT"; }
cmd_disable() { rm -f "$STATE/enabled"; printf 'relay hooks: OFF (%s)\n' "$ROOT"; }

cmd_status() {
  if enabled; then printf 'relay hooks: ON\n'; else printf 'relay hooks: OFF\n'; fi
  printf 'you: %s in %s\n' "$ME" "$ROOT"
  local c n=0
  now
  for c in "$CLAIMS"/*.claim; do
    [ -f "$c" ] || continue
    read_claim "$c"; n=$((n + 1)); ago $((NOW - C_updated))
    printf 'claim: %s by %s (%s) last active %s ago%s%s, %s file(s)\n' "$C_slug" "$C_agent" "${C_role:-no role}" "$AGO" \
      "$(claim_is_stale && printf ' STALE')" "$(claim_is_mine && printf ' [yours]')" "$((${#C_files[@]} + ${#C_touched[@]}))"
  done
  [ "$n" -eq 0 ] && printf 'claims: none\n'
  if [ -d "$HDIR" ]; then
    log_rows
    printf 'handoff/: %s live file(s), %s characters, %s log row(s), current-state.md %s line(s)\n' \
      "$(ls "$HDIR"/*.md 2> /dev/null | wc -l | tr -d ' ')" "$(cat "$HDIR"/*.md 2> /dev/null | wc -m | tr -d ' ')" "$ROWS" \
      "$(wc -l < "$HDIR/current-state.md" 2> /dev/null | tr -d ' ')"
  fi
  return 0
}

# ---------------------------------------------------------------- digest
self_path() { norm_path "${BASH_SOURCE[0]}"; case "$NP" in /* | [A-Za-z]:*) SELF=$NP ;; *) SELF="$PWD/$NP" ;; esac; }

cmd_digest() {
  local source=startup
  while [ $# -gt 0 ]; do case "$1" in --source) source=${2:-startup}; shift 2 ;; *) shift ;; esac; done

  if [ ! -d "$HDIR" ]; then
    [ "$source" = startup ] && printf '[relay] No handoff/ folder yet. If several agents share this repository, run the handoff skill once to set it up.\n'
    return 0
  fi
  now; cur_branch
  local tasks counts
  tasks=$(list_tasks)
  counts=$(printf '%s\n' "$tasks" | awk -F'|' '{c[$3]++} END{printf "%d in-progress, %d blocked, %d review, %d todo, %d done", c["in-progress"],c["blocked"],c["review"],c["todo"],c["done"]}')
  printf '[relay] handoff/: %s.\n' "$counts"

  local c f n=0 shown=" " my_slug="" files i
  for c in "$CLAIMS"/*.claim; do
    [ -f "$c" ] || continue
    read_claim "$c"; ago $((NOW - C_updated)); shown="$shown$C_slug "
    if claim_is_mine; then
      my_slug=$C_slug
      printf 'YOU hold %s (handoff/%s.md), last active %s ago, %s file(s) edited. Continue it, or release it before you take another task.\n' \
        "$C_slug" "$C_slug" "$AGO" "${#C_touched[@]}"
      continue
    fi
    n=$((n + 1)); [ "$n" -gt "$MAX_ITEMS" ] && continue
    files=""; i=0
    for f in ${C_files[@]+"${C_files[@]}"} ${C_touched[@]+"${C_touched[@]}"}; do
      i=$((i + 1)); [ "$i" -le 4 ] && files="$files${files:+, }$f"
    done
    [ "$i" -gt 4 ] && files="$files (+$((i - 4)))"
    printf 'HELD: %s by %s (%s), last active %s ago%s. Files: %s\n' "$C_slug" "$C_agent" "${C_role:-no role}" "$AGO" \
      "$(claim_is_stale && printf ' [STALE: ask the user before taking it over]')" "${files:-none listed}"
    if ! claim_is_stale && [ -n "$BR" ] && [ -n "$C_branch" ] && [ "$C_branch" != "$BR" ]; then
      lc "$C_root"
      [ "$LCV" = "$ROOT_LC" ] && printf 'WARNING: this folder is on branch %s, but %s claimed %s on branch %s. Tell the user before you edit.\n' "$BR" "$C_agent" "$C_slug" "$C_branch"
    fi
  done
  [ "$n" -gt "$MAX_ITEMS" ] && printf '+%s more held tasks (relay status)\n' $((n - MAX_ITEMS))

  local slug owner st upd lines
  n=0
  while IFS='|' read -r slug owner st upd lines; do
    [ -z "$slug" ] && continue
    case "$st" in in-progress | blocked) ;; *) continue ;; esac
    case "$shown" in *" $slug "*) continue ;; esac
    n=$((n + 1)); [ "$n" -gt "$MAX_ITEMS" ] && continue
    if [ "$owner" = "$ME" ]; then printf 'YOURS, not claimed: %s (%s)\n' "$slug" "$st"
    else printf '%s, no claim: %s, owner %s. Ask the user before you take it.\n' "$st" "$slug" "$owner"; fi
  done << EOF
$tasks
EOF
  [ "$n" -gt "$MAX_ITEMS" ] && printf '+%s more open tasks\n' $((n - MAX_ITEMS))

  # log rows added since this agent last looked
  mkdir -p "$STATE/seen"
  local seen newn
  log_rows
  seen=$(cat "$STATE/seen/$IDK.rows" 2> /dev/null); seen=${seen:-$ROWS}
  newn=$((ROWS - seen))
  if [ "$newn" -gt 0 ]; then
    printf 'New log rows since you last looked (%s):\n' "$newn"
    grep '^| 20' "$HDIR/work-log.md" | tail -n "$((newn < MAX_NEW_ROWS ? newn : MAX_NEW_ROWS))" | cut -c1-170
  fi
  printf '%s' "$ROWS" > "$STATE/seen/$IDK.rows"

  # current-state.md: say so only when it changed
  local cs="$HDIR/current-state.md" sum old cslines=0
  if [ -f "$cs" ]; then
    sum=$(cksum < "$cs"); old=$(cat "$STATE/seen/$IDK.state" 2> /dev/null)
    if [ -z "$old" ]; then
      [ "$source" = startup ] && printf 'handoff/current-state.md holds background. Read it only if the task needs it.\n'
    elif [ "$old" != "$sum" ]; then
      printf 'handoff/current-state.md changed since you last looked.\n'
    fi
    printf '%s' "$sum" > "$STATE/seen/$IDK.state"
    cslines=$(wc -l < "$cs" | tr -d ' ')
  fi

  # tell the user when the folder is getting expensive
  local warn="" cutoff oldrev mylines=0
  cutoff=$(days_ago 30)
  oldrev=$(printf '%s\n' "$tasks" | awk -F'|' -v c="$cutoff" '$3=="review" && $4!="" && $4<c' | grep -c .)
  [ -n "$my_slug" ] && mylines=$(printf '%s\n' "$tasks" | awk -F'|' -v s="$my_slug" '$1==s {print $5}')
  [ "$cslines" -gt "$WARN_STATE_LINES" ] && warn="$warn current-state.md has $cslines lines;"
  [ "$ROWS" -gt "$WARN_LOG_ROWS" ] && warn="$warn work-log.md has $ROWS rows;"
  [ "$oldrev" -gt "$WARN_REVIEW_OLD" ] && warn="$warn $oldrev tasks have sat in review for over 30 days;"
  [ "${mylines:-0}" -gt "$WARN_TASK_LINES" ] && warn="$warn your task file has $mylines lines;"
  [ -n "$warn" ] && [ "$source" = startup ] && printf 'TELL THE USER: handoff/ is getting expensive to read:%s. Suggest the handoff-compress skill.\n' "${warn%;}"

  if [ "$source" = startup ]; then
    self_path
    printf 'relay = bash "%s". Before real work: relay claim <slug> --role "..." --files <files or folders>. When you stop: fill in Done/Next/Blockers in the task file, then relay release --status review --note "done; unverified". One task at a time. Do not edit HELD files, switch branches while others hold tasks, read handoff/archive/, or read all of work-log.md.\n' "$SELF"
  fi
  return 0
}

# ---------------------------------------------------------------- claim / release
parse_files() { # "a,b" -> FILES array of relative paths ; refuses patterns
  FILES=()
  local oldifs=$IFS part
  set -f; IFS=,
  for part in $1; do
    IFS=$oldifs
    part=${part#"${part%%[![:space:]]*}"}; part=${part%"${part##*[![:space:]]}"}
    [ -z "$part" ] && continue
    case "$part" in *[\*\?\[]*) set +f; die "--files takes files or folders, not patterns: $part (a folder covers everything under it)" ;; esac
    rel_of "$part"; FILES+=("$REL")
  done
  IFS=$oldifs; set +f
}

changed_files() { # git changes in this folder, one path per line
  [ -n "$GITDIR" ] || return 0
  git -C "$ROOT" status --porcelain --untracked-files=all 2> /dev/null | while IFS= read -r l; do
    l=${l:3}
    case "$l" in *" -> "*) l=${l##* -> } ;; esac
    l=${l#\"}; l=${l%\"}
    printf '%s\n' "$l"
  done
}

add_unique() { # array-name value
  local name=$1 v=$2 x
  eval 'for x in ${'"$name"'[@]+"${'"$name"'[@]}"}; do [ "$x" = "$v" ] && return 0; done'
  eval "$name"'+=("$v")'
}

do_claim() {
  local slug="" role="" files="" note="" title="" f g c
  [ $# -gt 0 ] && case "$1" in --*) ;; *) slug=$1; shift ;; esac
  while [ $# -gt 0 ]; do case "$1" in
    --role) role=${2:-}; shift 2 ;; --files) files=${2:-}; shift 2 ;; --note) note=${2:-}; shift 2 ;;
    --title) title=${2:-}; shift 2 ;; *) shift ;; esac; done
  printf '%s' "$slug" | grep -Eq '^[a-z0-9][a-z0-9._-]*$' || die "claim needs a slug like storm-gauge (lowercase letters, digits, - . _)"
  parse_files "$files"
  [ -d "$HDIR" ] || cmd_init > /dev/null
  mkdir -p "$CLAIMS"
  now; cur_branch

  local cf="$CLAIMS/$slug.claim" tf="$HDIR/$slug.md" started=$NOW
  local keep_files=() keep_touched=()

  if find_mine && [ "$MINE" != "$cf" ]; then
    read_claim "$MINE"
    printf 'REFUSED: you already hold %s. Release it first: relay release --status review (or blocked) --note "...".\n' "$C_slug"; return 3
  fi
  if [ -f "$cf" ]; then
    read_claim "$cf"
    if claim_is_mine; then
      started=$C_started; keep_files=(${C_files[@]+"${C_files[@]}"}); keep_touched=(${C_touched[@]+"${C_touched[@]}"})
    elif [ "$FORCE" -eq 0 ]; then
      ago $((NOW - C_updated))
      printf 'REFUSED: %s is held by %s (%s), last active %s ago%s. Ask the user. They can let you take it with --force.\n' \
        "$slug" "$C_agent" "${C_role:-no role}" "$AGO" "$(claim_is_stale && printf ' (stale)')"; return 3
    fi
  elif [ -f "$tf" ] && [ "$FORCE" -eq 0 ]; then
    local o s
    get_field "$tf" owner; o=$FIELD; get_field "$tf" status; s=$FIELD
    if [ "$s" = "in-progress" ] && [ -n "$o" ] && [ "$o" != "$ME" ]; then
      printf 'REFUSED: handoff/%s.md says %s is working on it (in-progress). Ask the user. They can let you take it with --force.\n' "$slug" "$o"; return 3
    fi
  fi

  # files must not overlap another agent's live claim
  if [ "$FORCE" -eq 0 ]; then
    local clash=""
    for c in "$CLAIMS"/*.claim; do
      [ -f "$c" ] || continue; [ "$c" = "$cf" ] && continue
      read_claim "$c"; claim_is_mine && continue; claim_is_stale && continue
      for f in ${FILES[@]+"${FILES[@]}"}; do
        for g in ${C_files[@]+"${C_files[@]}"} ${C_touched[@]+"${C_touched[@]}"}; do
          overlaps "$f" "$g" && clash="$clash  $f overlaps $g (held by $C_agent, task $C_slug)\n"
        done
      done
    done
    if [ -n "$clash" ]; then
      printf 'REFUSED: these files are held by another agent:\n%b' "$clash"
      printf 'Pick other files, wait, or ask the user. They can allow it with --force.\n'; return 3
    fi
  fi

  # build the claim: keep what was there, add the new files and any edits made before claiming
  C_slug=$slug; C_agent=$ME; C_role=$(printf '%s' "$role" | tr '\n\r' '  '); C_root=$ROOT; C_session=${RELAY_SESSION:-}
  C_started=$started; C_updated=$NOW; C_branch=$BR
  C_files=(${keep_files[@]+"${keep_files[@]}"}); C_touched=(${keep_touched[@]+"${keep_touched[@]}"})
  for f in ${FILES[@]+"${FILES[@]}"}; do add_unique C_files "$f"; done
  if [ -f "$STATE/loose/$IDK" ]; then
    while IFS= read -r f || [ -n "$f" ]; do [ -n "$f" ] && add_unique C_touched "$f"; done < "$STATE/loose/$IDK"
    rm -f "$STATE/loose/$IDK"
  fi
  write_claim "$cf"

  if [ ! -f "$tf" ]; then
    cat > "$tf" << EOF
---
owner: $ME
status: in-progress
branch: ${BR:-main}
updated: $(today)
---

# ${title:-$slug}

${note:-Goal: fill in.}

## Done

-

## Next

-

## Blockers

- None
EOF
  else
    set_field "$tf" owner "$ME"; set_field "$tf" status in-progress
    [ -n "$BR" ] && set_field "$tf" branch "$BR"
    set_field "$tf" updated "$(today)"
  fi
  # with the hooks on, the claim itself shows who is working; without them the log has to
  if ! enabled; then
    task_title "$tf" "$slug"
    append_row "$ME${role:+ · $role}" "$TITLE" "$slug" in-progress "Started.${note:+ $note}"
  fi
  printf 'claimed %s as %s. Task file: handoff/%s.md\n' "$slug" "$ME" "$slug"
  return 0
}

do_release() {
  local slug="" status=review note="" cf f n=0 shown="" mine=1
  [ $# -gt 0 ] && case "$1" in --*) ;; *) slug=$1; shift ;; esac
  while [ $# -gt 0 ]; do case "$1" in
    --status) status=${2:-}; shift 2 ;; --note) note=${2:-}; shift 2 ;; *) shift ;; esac; done
  case "$status" in todo | blocked | review | done) ;; *) die "release --status must be review, blocked, todo or done" ;; esac
  now
  if [ -n "$slug" ]; then
    cf="$CLAIMS/$slug.claim"
    [ -f "$cf" ] || { printf 'No claim on %s. To add a log row without a claim use: relay log %s --note "..."\n' "$slug" "$slug"; return 3; }
    read_claim "$cf"
    if ! claim_is_mine; then
      mine=0
      if [ "$FORCE" -eq 0 ]; then
        printf 'REFUSED: %s is held by %s. Only the user can tell you to release it (--force).\n' "$slug" "$C_agent"; return 3
      fi
    fi
  else
    find_mine || { printf 'You hold no task in this folder.\n'; return 3; }
    cf=$MINE; read_claim "$cf"; slug=$C_slug
  fi
  local tf="$HDIR/$slug.md" who="$C_agent${C_role:+ · $C_role}"
  [ "$mine" -eq 0 ] && who="$ME · released for $C_agent"
  for f in ${C_touched[@]+"${C_touched[@]}"}; do
    n=$((n + 1)); [ "$n" -le 5 ] && shown="$shown${shown:+, }$f"
  done
  [ "$n" -gt 5 ] && shown="$shown (+$((n - 5)))"
  set_field "$tf" status "$status"; set_field "$tf" updated "$(today)"
  task_title "$tf" "$slug"
  append_row "$who" "$TITLE" "$slug" "$status" "${note:-Released.}${shown:+ Files: $shown}"

  # remember what was edited so the commit skill can still ask for it
  if [ "$mine" -eq 1 ]; then
    mkdir -p "$STATE/last"
    { printf 'task=%s\n' "$slug"; my_files; } > "$STATE/last/$IDK"
  fi
  rm -f "$cf"
  printf 'released %s as %s\n' "$slug" "$status"
  [ "$mine" -eq 1 ] && report_untracked
  return 0
}

my_files() { # for the loaded claim: files it recorded, plus changes inside the files and folders it declared
  local f p
  {
    for f in ${C_touched[@]+"${C_touched[@]}"}; do printf '%s\n' "$f"; done
    while IFS= read -r f; do
      [ -z "$f" ] && continue
      case "$f" in handoff/*) continue ;; esac
      for p in ${C_files[@]+"${C_files[@]}"}; do covers "$p" "$f" && { printf '%s\n' "$f"; break; }; done
    done << EOF
$(changed_files)
EOF
  } | awk '!seen[$0]++'
}

report_untracked() { # changes in the folder that no hook recorded as yours
  local known="" f out="" n=0
  [ -f "$STATE/last/$IDK" ] && known=$(sed 1d "$STATE/last/$IDK")
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    case "$f" in handoff/*) continue ;; esac
    printf '%s\n' "$known" | grep -Fxq "$f" && continue
    n=$((n + 1)); [ "$n" -le 10 ] && out="$out  $f\n"
  done << EOF
$(changed_files)
EOF
  if [ "$n" -gt 0 ]; then
    printf 'Changed in this folder but not recorded as yours (edited by a script, by hand, or by another agent):\n%b' "$out"
    [ "$n" -gt 10 ] && printf '  (+%s more)\n' $((n - 10))
    printf 'Do not commit these without asking the user.\n'
  fi
  return 0
}

list_others() { # known-mine list -> classify the remaining git changes
  local f c holder
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    case "$f" in handoff/*) printf 'handoff: %s\n' "$f"; continue ;; esac
    printf '%s\n' "$1" | grep -Fxq "$f" && continue
    holder=""
    for c in "$CLAIMS"/*.claim; do
      [ -f "$c" ] || continue
      read_claim "$c"; claim_is_mine && continue; claim_is_stale && continue
      claim_holds "$f" && { holder="$C_agent ($C_slug)"; break; }
    done
    if [ -n "$holder" ]; then printf 'held-by-other: %s -> %s\n' "$f" "$holder"
    else printf 'unclear: %s\n' "$f"; fi
  done << EOF
$(changed_files)
EOF
  return 0
}

cmd_mine() {
  local f list=""
  now
  if find_mine; then
    read_claim "$MINE"; printf 'task: %s (held)\n' "$C_slug"
    list=$(my_files)
  elif [ -f "$STATE/last/$IDK" ]; then
    printf 'task: %s (released)\n' "$(sed -n '1s/^task=//p' "$STATE/last/$IDK")"
    list=$(sed 1d "$STATE/last/$IDK")
  else
    printf 'task: (none)\n'
    [ -f "$STATE/loose/$IDK" ] && list=$(cat "$STATE/loose/$IDK")
  fi
  printf '%s\n' "$list" | sed '/^$/d; s/^/mine: /'
  list_others "$list"
}

cmd_log() {
  local slug="" role="" status="" note=""
  [ $# -gt 0 ] && case "$1" in --*) ;; *) slug=$1; shift ;; esac
  while [ $# -gt 0 ]; do case "$1" in
    --role) role=${2:-}; shift 2 ;; --status) status=${2:-}; shift 2 ;; --note) note=${2:-}; shift 2 ;; *) shift ;; esac; done
  local tf="$HDIR/$slug.md"
  [ -n "$slug" ] && [ -f "$tf" ] || die "no task file handoff/$slug.md"
  if [ -n "$status" ]; then
    case "$status" in todo | in-progress | blocked | review | done) ;; *) die "bad --status $status" ;; esac
    set_field "$tf" status "$status"
  else
    get_field "$tf" status; status=${FIELD:-unknown}
  fi
  set_field "$tf" updated "$(today)"
  task_title "$tf" "$slug"
  append_row "$ME${role:+ · $role}" "$TITLE" "$slug" "$status" "${note:-Updated.}"
  printf 'logged %s (%s)\n' "$slug" "$status"
}

# ---------------------------------------------------------------- check / touch (for agents without hooks)
cmd_check() {
  local file=""
  while [ $# -gt 0 ]; do case "$1" in --file) file=${2:-}; shift 2 ;; *) shift ;; esac; done
  [ -z "$file" ] && return 0
  rel_of "$file"
  case "$REL" in handoff/*) return 0 ;; esac
  find_conflict "$REL"
  [ -n "$CONFLICT" ] && printf '%s\n' "$CONFLICT"
  return 0
}

record_touch() { # path ; needs MINE and NOW
  local rel=$1 l found=0
  if [ -n "$MINE" ]; then
    read_claim "$MINE"; C_updated=$NOW
    for l in ${C_touched[@]+"${C_touched[@]}"}; do [ "$l" = "$rel" ] && found=1; done
    [ "$found" -eq 0 ] && C_touched+=("$rel")
    write_claim "$MINE"
  else
    mkdir -p "$STATE/loose"
    if [ -f "$STATE/loose/$IDK" ]; then
      while IFS= read -r l || [ -n "$l" ]; do [ "$l" = "$rel" ] && found=1; done < "$STATE/loose/$IDK"
    fi
    [ "$found" -eq 0 ] && printf '%s\n' "$rel" >> "$STATE/loose/$IDK"
  fi
  return 0
}

cmd_touch() {
  local file=""
  while [ $# -gt 0 ]; do case "$1" in --file) file=${2:-}; shift 2 ;; *) shift ;; esac; done
  [ -z "$file" ] && return 0
  rel_of "$file"
  case "$REL" in handoff/*) return 0 ;; esac
  now; find_mine || true
  record_touch "$REL"
}

# ---------------------------------------------------------------- review-old / done / archive
cmd_review_old() {
  local days=30
  while [ $# -gt 0 ]; do case "$1" in --days) days=${2:-30}; shift 2 ;; *) shift ;; esac; done
  list_tasks | awk -F'|' -v c="$(days_ago "$days")" '$3=="review" && $4!="" && $4<c {print $1 "  (owner " $2 ", updated " $4 ")"}'
}

cmd_done() {
  [ $# -gt 0 ] || die "done needs one or more slugs"
  local s tf
  for s in "$@"; do
    case "$s" in --*) continue ;; esac
    tf="$HDIR/$s.md"
    [ -f "$tf" ] || { printf 'skipped %s: no task file\n' "$s"; continue; }
    [ -f "$CLAIMS/$s.claim" ] && { printf 'skipped %s: it is held, release it first\n' "$s"; continue; }
    get_field "$tf" status
    [ "$FIELD" = "done" ] && { printf 'skipped %s: already done\n' "$s"; continue; }
    set_field "$tf" status done; set_field "$tf" updated "$(today)"
    task_title "$tf" "$s"
    append_row "human · check" "$TITLE" "$s" done "Checked by the user."
    printf 'done %s\n' "$s"
  done
}

cmd_archive() {
  local dry=0; [ "${1:-}" = "--dry-run" ] && dry=1
  [ -d "$HDIR" ] || die "no handoff/ folder"
  local s last plan="" count=0 rows=0 r
  for s in $(list_tasks | awk -F'|' '$3=="done" {print $1}'); do
    [ -f "$CLAIMS/$s.claim" ] && continue
    last=$(grep -F "($s.md)" "$HDIR/work-log.md" 2> /dev/null | tail -n1)
    case "$last" in "" | *"| done |"*) ;; *) continue ;; esac
    r=$(grep -cF "($s.md)" "$HDIR/work-log.md" 2> /dev/null); r=${r:-0}
    plan="$plan $s"; count=$((count + 1)); rows=$((rows + r))
  done
  [ "$count" -eq 0 ] && { printf 'nothing to archive: no task is done with a done row and no claim\n'; return 0; }
  printf 'archive: %s task file(s), %s log row(s)\n' "$count" "$rows"
  for s in $plan; do printf '  %s\n' "$s"; done
  [ "$dry" -eq 1 ] && return 0

  mkdir -p "$HDIR/archive"
  local al="$HDIR/archive/work-log.md" tmp="$HDIR/work-log.md.relay.$$" f e
  [ -f "$al" ] || printf '# Archived work log\n\nRows of finished tasks, moved unchanged from ../work-log.md. Agents do not read this folder.\n\n| Date | Owner | Task | Status | Result or what to check next |\n| --- | --- | --- | --- | --- |\n' > "$al"
  cp "$HDIR/work-log.md" "$tmp"
  for s in $plan; do
    grep -F "($s.md)" "$HDIR/work-log.md" >> "$al"
    grep -vF "($s.md)" "$tmp" > "$tmp.2" || true
    mv -f "$tmp.2" "$tmp"
    mv -f "$HDIR/$s.md" "$HDIR/archive/$s.md"
  done
  mv -f "$tmp" "$HDIR/work-log.md"
  grep -q '^Finished tasks and their rows:' "$HDIR/work-log.md" || printf '\nFinished tasks and their rows: [archive/work-log.md](archive/work-log.md). Agents do not read it.\n' >> "$HDIR/work-log.md"

  # keep links working: live files point into archive/, archived files point back out
  for s in $plan; do
    e=${s//./\\.}
    for f in "$HDIR"/*.md; do
      [ "$f" = "$HDIR/work-log.md" ] && continue
      grep -qF "]($s.md" "$f" 2> /dev/null && sed -i.relaybak "s#\](${e}\.md#](archive/${s}.md#g" "$f" && rm -f "$f.relaybak"
    done
    for f in "$HDIR"/archive/*.md; do
      [ "$f" = "$al" ] && continue
      grep -qF "](../$s.md" "$f" 2> /dev/null && sed -i.relaybak "s#\](\.\./${e}\.md#](${s}.md#g" "$f" && rm -f "$f.relaybak"
    done
  done
  for s in $plan; do
    f="$HDIR/archive/$s.md"
    for r in $(grep -o '](\([a-z0-9][a-z0-9._-]*\)\.md' "$f" 2> /dev/null | sed 's/^](//; s/\.md$//' | sort -u); do
      [ -f "$HDIR/$r.md" ] || continue
      e=${r//./\\.}
      sed -i.relaybak "s#\](${e}\.md#](../${r}.md#g" "$f" && rm -f "$f.relaybak"
    done
  done
  printf 'archived. Check with git diff, then commit with the commit skill.\n'
}

# ---------------------------------------------------------------- hook entry (Claude Code)
json_escape() { # into JE, no subprocess
  local s=$1
  s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\r'/}; s=${s//$'\t'/ }; s=${s//$'\n'/\\n}
  JE=$s
}
emit_context() { json_escape "$2"; printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$1" "$JE"; }
emit_ask() { json_escape "$1"; printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$JE"; }

cmd_hook() {
  # Everything up to the "enabled" test, and the edit checks after it, use bash builtins only,
  # so a repository that does not use relay pays for one bash start and nothing else.
  local ev=$1 in="" re sid="" cwd="" file="" source="startup"
  IFS= read -r -d '' in || true
  re='"session_id"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && sid=${BASH_REMATCH[1]}
  re='"cwd"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && cwd=${BASH_REMATCH[1]}
  re='"(file_path|notebook_path)"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && file=${BASH_REMATCH[2]}
  re='"source"[[:space:]]*:[[:space:]]*"([^"]*)"'; [[ $in =~ $re ]] && source=${BASH_REMATCH[1]}
  [ -z "$cwd" ] && cwd=${CLAUDE_PROJECT_DIR:-$PWD}
  ME=claude
  ctx "$cwd"
  enabled || return 0
  sid=${sid//[^A-Za-z0-9_-]/}

  case "$ev" in
    session-start)
      [ "$source" = startup ] && rm -f "$STATE/loose/$IDK" "$STATE"/hinted/* 2> /dev/null
      local out; out=$(cmd_digest --source "$source")
      [ -n "$out" ] && emit_context SessionStart "$out" ;;
    pre-edit)
      [ -z "$file" ] && return 0
      rel_of "$file"
      case "$REL" in handoff/*) return 0 ;; esac
      find_conflict "$REL"
      if [ -n "$CONFLICT" ]; then
        emit_ask "$CONFLICT Confirm only if you know that agent has stopped. If nobody can confirm, leave this file and note it under Blockers in your task file."
      elif [ -z "$MINE" ] && [ -n "$sid" ] && [ ! -f "$STATE/hinted/$sid" ]; then
        mkdir -p "$STATE/hinted" && : > "$STATE/hinted/$sid"
        self_path
        emit_context PreToolUse "[relay] You hold no task. If this is real work, claim it first: bash \"$SELF\" claim <slug> --role \"...\" --files <files or folders>. Small fixes can skip it."
      fi ;;
    post-edit)
      [ -z "$file" ] && return 0
      rel_of "$file"
      case "$REL" in handoff/*) return 0 ;; esac
      now; find_mine || true
      record_touch "$REL" ;;
  esac
  return 0
}

# ---------------------------------------------------------------- main
main() {
  local cmd=${1:-help}; [ $# -gt 0 ] && shift
  case "$cmd" in
    hook) cmd_hook "${1:-}"; return 0 ;;
    help | -h | --help) sed -n '2,/^set -u/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; return 0 ;;
  esac
  # options every command accepts
  local args=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --agent) ME=${2:-$ME}; shift; [ $# -gt 0 ] && shift ;;
      --force) FORCE=1; shift ;;
      --session) shift; [ $# -gt 0 ] && shift ;;
      *) args+=("$1"); shift ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  printf '%s' "$ME" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]*$' || die "agent name must be letters, digits, - . _"
  # Git Bash shows /tmp or /home paths that Windows programs see differently: use the Windows form
  local here; here=$(pwd -W 2> /dev/null) || here=$PWD
  ctx "${here:-$PWD}"
  trap unlock EXIT
  local rc=0
  case "$cmd" in
    init) cmd_init ;; enable) cmd_enable ;; disable) cmd_disable ;; status) cmd_status ;;
    digest) cmd_digest "$@" ;;
    claim) lock; do_claim "$@"; rc=$?; unlock ;;
    release) lock; do_release "$@"; rc=$?; unlock ;;
    log) cmd_log "$@" ;; mine) cmd_mine ;;
    check) cmd_check "$@" ;; touch) cmd_touch "$@" ;;
    review-old) cmd_review_old "$@" ;; done) cmd_done "$@" ;; archive) cmd_archive "$@" ;;
    *) die "unknown command: $cmd (try: relay.sh help)" ;;
  esac
  return $rc
}
main "$@"

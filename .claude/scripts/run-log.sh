#!/usr/bin/env bash
# run-log.sh — append one run record to work/runs/<device>.jsonl (spaceM run-log, CLAUDE.md §9; agent-hub H3).
#
# Called by /run (step 6b) and /run-batch (stops) right before the board commit on main; the record is committed
# with the board (`chore: board — …`). One file per device, so two devices never conflict on the same lines.
# Never commits or pushes. Writes only the fields below (no file contents, no secrets). Bash 3.2; no python/node.
#
# Ticket record (one per /run of a ticket, at its end):
#   bash .claude/scripts/run-log.sh --ticket ABC-12 --state DONE --started 2026-12-12T04:00Z \
#        [--batch 2026-12-12-1] [--pr https://github.com/o/r/pull/3] [--needs-ming "what Ming must do"]
# Batch record (when /run-batch stops and waits):
#   bash .claude/scripts/run-log.sh --batch 2026-12-12-1 --batch-phase WAITING-MERGE --needs-ming "merge PR #3"
set -eu

die() { echo "run-log.sh: $*" >&2; exit 2; }

TICKET="" BATCH="" STATE="" PHASE="" STARTED="" REASON="" TOOL="claude" PRS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --ticket) TICKET="${2:-}"; shift ;;
    --batch) BATCH="${2:-}"; shift ;;
    --state) STATE="$(printf '%s' "${2:-}" | tr '[:lower:]' '[:upper:]')"; shift ;;
    --batch-phase) PHASE="$(printf '%s' "${2:-}" | tr '[:lower:]' '[:upper:]')"; shift ;;
    --started) STARTED="${2:-}"; shift ;;
    --pr) PRS="$PRS ${2:-}"; shift ;;
    --needs-ming) REASON="${2:-}"; shift ;;
    --tool) TOOL="${2:-}"; shift ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
  shift
done

matches() { printf '%s' "$1" | grep -Eq "$2"; }

[ -n "$TICKET$BATCH" ] || die "give --ticket or --batch"
[ -z "$TICKET" ] || matches "$TICKET" '^[A-Za-z][A-Za-z0-9]*-[0-9]+(\.[0-9]+)*[a-z]?$' || die "bad --ticket"
[ -z "$BATCH" ] || matches "$BATCH" '^[0-9A-Za-z._-]{1,40}$' || die "bad --batch"
if [ -n "$TICKET" ]; then
  matches "$STATE" '^(DONE|BLOCKED|ESCALATED|MERGED|REVIEW|IN_PROGRESS|PLANNING)$' || die "--state must be DONE, BLOCKED, ESCALATED, MERGED, REVIEW, IN_PROGRESS or PLANNING"
else
  matches "$PHASE" '^(PLAN|APPROVAL|WAITING-APPROVAL|BUILD|WAITING-MERGE|WAITING-MING|DONE)$' || die "a batch record needs --batch-phase"
fi
matches "$TOOL" '^[a-z][a-z0-9-]{0,19}$' || die "bad --tool"
for pr in $PRS; do matches "$pr" '^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+$' || die "--pr must be a GitHub pull request URL"; done

# --started: 2026-12-12T04:00Z, 2026-12-12T04:00:00Z or 2026-12-12 04:00 (read as UTC, as the kit writes claims).
if [ -n "$STARTED" ]; then
  matches "$STARTED" '^[0-9]{4}-[0-9]{2}-[0-9]{2}[T ][0-9]{2}:[0-9]{2}(:[0-9]{2})?Z?$' || die "--started must be a UTC time like 2026-12-12T04:00Z"
  STARTED="$(printf '%s' "$STARTED" | sed -E 's/ /T/; s/Z$//; s/^([^T]+T[0-9]{2}:[0-9]{2})$/\1:00/')Z"
fi

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || die "run inside the project repository"

# JSON string: escape backslash and quote, turn control characters into spaces, one line (the hub shortens it).
jstr() {
  if [ -z "$1" ]; then printf 'null'; return; fi
  printf '"%s"' "$(printf '%s' "$1" | tr '\000-\037' ' ' | tr -s ' ' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
}

DEVICE="$(hostname 2>/dev/null | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9-]+/-/g; s/^-+//; s/-+$//' | cut -c1-40)"
[ -n "$DEVICE" ] || DEVICE="device"
ENDED="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
RAND="$(od -An -N3 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')"
RUN_ID="$TOOL-$DEVICE-$(printf '%s' "$ENDED" | tr -d ':-')-${RAND:-0}"
PROJECT="$(basename "$ROOT")"
OUTPUTS=""
for pr in $PRS; do OUTPUTS="$OUTPUTS${OUTPUTS:+,}\"$pr\""; done
NEEDS="false"
REASON="$(printf '%s' "$REASON" | tr '\000-\037' ' ' | sed -E 's/^ +//; s/ +$//')"
[ -z "$REASON" ] || NEEDS="true"

LINE="{\"v\":1,\"run_id\":$(jstr "$RUN_ID"),\"tool\":$(jstr "$TOOL"),\"device\":$(jstr "$DEVICE"),\"project\":$(jstr "$PROJECT"),\"ticket\":$(jstr "$TICKET"),\"batch\":$(jstr "$BATCH"),\"status\":$(jstr "$STATE"),\"batch_phase\":$(jstr "$PHASE"),\"started_at\":$(jstr "$STARTED"),\"ended_at\":$(jstr "$ENDED"),\"outputs\":[$OUTPUTS],\"needs_ming\":{\"value\":$NEEDS,\"reason\":$(jstr "$REASON")}}"

mkdir -p "$ROOT/work/runs"
printf '%s\n' "$LINE" >> "$ROOT/work/runs/$DEVICE.jsonl"
echo "work/runs/$DEVICE.jsonl: $RUN_ID"

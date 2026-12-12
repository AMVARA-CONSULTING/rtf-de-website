#!/usr/bin/env bash
# Autoagents loop orchestrator. Run from repo root:
#   ./agents/agent-loop.sh [COMMAND]
# or:
#   cd agents && ./agent-loop.sh [COMMAND]
#
# App stack (Docker/compose) is started separately by the host project.
# Requires: cursor-agent on PATH for steps that invoke it (001 can skip cursor when local; committer uses cursor by default — AGENT_COMMITTER_USE_CURSOR default 1; stamp-only dirty trees never commit/push — see AGENT_001_LOCAL_LOG_REVIEWER).
#
# Project adaptation: see agents/IFNEWMUST.md (fill AGENT_* env / prompts per install).
# Task dir: agents/tasks/ (sibling of this script).

set -euo pipefail

SCRIPTDIR="$(cd "$(dirname "$0")" && pwd)"
TASKDIR="${SCRIPTDIR}/tasks"
REPO_ROOT="$(cd "${SCRIPTDIR}/.." && pwd)"
# Optional project overrides: agents/autoagents.env (never commit secrets).
if [[ -f "${SCRIPTDIR}/autoagents.env" ]]; then
  # shellcheck disable=SC1091
  set -a && source "${SCRIPTDIR}/autoagents.env" && set +a
fi
sleepminutes="${AGENT_LOOP_SLEEP_MINUTES:-5}"
# macOS sleep(1) uses seconds only; convert minutes → seconds.
sleepseconds=$((sleepminutes * 60))
_tdir="${TMPDIR:-/tmp}"
_tdir="${_tdir%/}"
AGENT_LOOP_TMP="${AGENT_LOOP_TMP:-${_tdir}/agent-loop}"
unset _tdir
# owner/repo — set AGENT_GH_REPO in autoagents.env (required for 001 issue sweep).
GH_REPO="${AGENT_GH_REPO:-}"
AGENT_ISSUE_TRACKER="${AGENT_ISSUE_TRACKER:-gitlab}"
AGENT_GITLAB_HOST="${AGENT_GITLAB_HOST:-git.amvara.de}"
# Space-separated Docker container names for 001 log heuristics (override per project).
AGENT_DOCKER_CONTAINERS="${AGENT_DOCKER_CONTAINERS:-}"
LAST_REVIEW_FILE="${SCRIPTDIR}/001-gh-reviewer/time-of-last-review.txt"
MKT_REVIEW_FILE="${SCRIPTDIR}/005-marketing-repos-reviewer/time-of-last-review.txt"
MKT_PREFLIGHT="${REPO_ROOT}/scripts/marketing-repos-preflight.sh"
ENH_REVIEW_FILE="${SCRIPTDIR}/008-enhancement-reviewer/time-of-last-review.txt"
ENH_PREFLIGHT="${REPO_ROOT}/scripts/enhancement-reviewer-preflight.sh"
# Set AGENT_ENABLE_005=0 / AGENT_ENABLE_008=0 to skip optional project-specific steps.
AGENT_ENABLE_005="${AGENT_ENABLE_005:-0}"
AGENT_ENABLE_008="${AGENT_ENABLE_008:-0}"

cd "$SCRIPTDIR" || exit 1

have_cursor_agent() {
  command -v cursor-agent >/dev/null 2>&1
}

# Model id for every cursor-agent step. CLI id `default` is Cursor Auto (not a grok-* sticky).
# Without an explicit --model, cursor-agent can silently bill grok-4.7-high / composer / etc.
# Override with AGENT_CURSOR_MODEL in agents/autoagents.env — do not leave invocations unpinned.
AGENT_CURSOR_MODEL="${AGENT_CURSOR_MODEL:-default}"

# Wall-clock limit for cursor-agent (seconds). 0 = no limit (AGENT_CURSOR_TIMEOUT=0).
# Per-step overrides: AGENT_TESTER_TIMEOUT_MINUTES (default 38), AGENT_FEAT_TIMEOUT_MINUTES,
# AGENT_CODER_TIMEOUT_MINUTES; else AGENT_CURSOR_TIMEOUT_MINUTES (default 25).
cursor_agent_timeout_seconds_for() {
  local step="${1:-default}"
  if [[ "${AGENT_CURSOR_TIMEOUT:-1}" == "0" ]]; then
    echo 0
    return 0
  fi
  local mins
  case "$step" in
    testing) mins="${AGENT_TESTER_TIMEOUT_MINUTES:-32}" ;;
    feat) mins="${AGENT_FEAT_TIMEOUT_MINUTES:-${AGENT_CURSOR_TIMEOUT_MINUTES:-25}}" ;;
    coding) mins="${AGENT_CODER_TIMEOUT_MINUTES:-${AGENT_CURSOR_TIMEOUT_MINUTES:-25}}" ;;
    handoff) mins="${AGENT_HANDOFF_TIMEOUT_MINUTES:-${AGENT_CURSOR_TIMEOUT_MINUTES:-20}}" ;;
    closing) mins="${AGENT_CLOSING_TIMEOUT_MINUTES:-${AGENT_CURSOR_TIMEOUT_MINUTES:-20}}" ;;
    committer) mins="${AGENT_COMMITTER_TIMEOUT_MINUTES:-${AGENT_CURSOR_TIMEOUT_MINUTES:-20}}" ;;
    log|marketing|enhancement) mins="${AGENT_REVIEWER_TIMEOUT_MINUTES:-${AGENT_CURSOR_TIMEOUT_MINUTES:-25}}" ;;
    *) mins="${AGENT_CURSOR_TIMEOUT_MINUTES:-25}" ;;
  esac
  echo $((mins * 60))
}

# Run cursor-agent with a wall-clock cap so the loop never blocks 30+ minutes on a hung step.
invoke_cursor_agent() {
  local step="$1"
  shift
  local secs
  secs=$(cursor_agent_timeout_seconds_for "$step")
  if ((secs <= 0)); then
    cursor-agent "$@"
    return $?
  fi
  local mins=$((secs / 60))
  echo "cursor-agent wall-clock limit: ${mins}m (${secs}s, step=${step}; AGENT_CURSOR_TIMEOUT=0 disables)" >&2
  if command -v timeout >/dev/null 2>&1; then
    timeout --preserve-status --foreground "$secs" cursor-agent "$@"
    return $?
  fi
  if command -v gtimeout >/dev/null 2>&1; then
    gtimeout --preserve-status --foreground "$secs" cursor-agent "$@"
    return $?
  fi
  # macOS / minimal env: poll and SIGTERM, then SIGKILL
  cursor-agent "$@" &
  local pid=$!
  local waited=0
  while kill -0 "$pid" 2>/dev/null && ((waited < secs)); do
    sleep 1
    waited=$((waited + 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    echo "cursor-agent: no GNU timeout on PATH — sending SIGTERM after ${secs}s" >&2
    kill -TERM "$pid" 2>/dev/null || true
    sleep 3
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    return 124
  fi
  wait "$pid"
}

# True if issue #num is already referenced in a root-level task file (dedupe hint for 001 preflight).
issue_linked_in_root_tasks() {
  local num="$1"
  local f bn
  shopt -s nullglob
  for f in "$TASKDIR"/*.md; do
    bn=$(basename "$f")
    [[ "$bn" == "README.md" ]] && continue
    if grep -qE "#${num}([^0-9]|$)|/issues/${num}([^0-9]|$)" "$f" 2>/dev/null; then
      shopt -u nullglob
      return 0
    fi
  done
  shopt -u nullglob
  return 1
}

# ISO timestamp from first line of time-of-last-review.txt, or empty.
# grep exits 1 when no match; with set -o pipefail that must not fail the caller.
last_review_iso_utc() {
  [[ -f "$LAST_REVIEW_FILE" ]] || return 0
  head -1 "$LAST_REVIEW_FILE" | grep -oE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z' | head -1 || true
}

# True if gh stderr file looks like auth failure (401, bad token, not logged in).
gh_stderr_looks_like_auth_failure() {
  local f="$1"
  [[ -f "$f" ]] || return 1
  grep -qiE '401|Bad credentials|bad credentials|not authenticated|Authentication failed|HTTP 401|must be authenticated|not logged in|gh auth login|could not authenticate|invalid.*token' "$f" 2>/dev/null
}

# Write GitHub + Docker log digest for 001; set G001_* variables for gating.
# G001_GH_OK: 1 if gh produced an open-issues list (issue list or api fallback); 0 if gh missing or both failed.
# G001_GH_AUTH_FAILED: 1 if gh stderr indicated 401 / bad credentials (so the loop can warn loudly).
# G001_UNTRACKED_ISSUES: count of open issues with no #NN / issues/NN link in root tasks (0 if gh failed).
# G001_LOG_SIGNALS: 1 if heuristic incident lines found in recent container logs.
prepare_001_preflight_context() {
  local ctx="$1"
  mkdir -p "$(dirname "$ctx")"
  G001_GH_OK=0
  G001_GH_AUTH_FAILED=0
  G001_UNTRACKED_ISSUES=0
  G001_LOG_SIGNALS=0
  local utc
  utc=$(date -u "+%Y-%m-%dT%H:%M:%SZ")
  {
    echo "agent-loop 001 preflight — $utc (UTC)"
    echo "repo: $GH_REPO  tracker: ${AGENT_ISSUE_TRACKER}  tasks: $TASKDIR"
    echo ""
    echo "=== Issues (open, limit 40) ==="
  } >"$ctx"

  local gh_list_err gh_api_err
  gh_list_err="$(dirname "$ctx")/gh-issue-list-stderr.$$"
  gh_api_err="$(dirname "$ctx")/gh-api-stderr.$$"
  rm -f "$gh_list_err" "$gh_api_err"

  if [[ "${AGENT_ISSUE_TRACKER}" == "gitlab" ]]; then
    export GITLAB_HOST="${GITLAB_HOST:-$AGENT_GITLAB_HOST}"
    local project_enc="${GH_REPO//\//%2F}"
    if [[ -z "$GH_REPO" ]]; then
      echo "(AGENT_GH_REPO unset — cannot list GitLab issues; set in agents/autoagents.env)" >>"$ctx"
    elif ! command -v glab >/dev/null 2>&1; then
      echo "(glab not on PATH — install GitLab CLI and auth to https://${AGENT_GITLAB_HOST}/)" >>"$ctx"
    else
      local glab_out
      glab_out="$(dirname "$ctx")/glab-issues-out.$$"
      if glab api --hostname "$AGENT_GITLAB_HOST" \
          "projects/${project_enc}/issues?state=opened&per_page=40" >"$glab_out" 2>"$gh_list_err" \
          && python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if isinstance(d,list) else 1)' "$glab_out" 2>/dev/null; then
        cat "$glab_out" >>"$ctx"
        G001_GH_OK=1
        local num untracked=0
        while IFS= read -r num; do
          [[ -z "${num:-}" ]] && continue
          if ! issue_linked_in_root_tasks "$num"; then
            untracked=$((untracked + 1))
            echo "UNTRACKED_IN_TASKS issue #$num" >>"$ctx"
          fi
        done < <(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); [print(i.get("iid") or "") for i in d]' "$glab_out" 2>/dev/null || true)
        G001_UNTRACKED_ISSUES=$untracked
        rm -f "$gh_list_err" "$glab_out"
      else
        {
          echo "(glab api issues failed — auth or project access)"
          echo "=== glab stderr ==="
          cat "$gh_list_err" 2>/dev/null || true
          echo "=== glab stdout ==="
          cat "$glab_out" 2>/dev/null || true
          echo "Fix: glab auth login --hostname ${AGENT_GITLAB_HOST}"
          echo "     Create a Personal Access Token (api scope) at"
          echo "     https://${AGENT_GITLAB_HOST}/-/user_settings/personal_access_tokens"
          echo "     SSH git access alone cannot list issues."
        } >>"$ctx"
        G001_GH_AUTH_FAILED=1
        rm -f "$gh_list_err" "$glab_out"
      fi
    fi
  elif command -v gh >/dev/null 2>&1; then
    if [[ -z "$GH_REPO" ]]; then
      echo "(AGENT_GH_REPO unset — cannot list issues; set in agents/autoagents.env — see IFNEWMUST.md)" >>"$ctx"
    elif gh issue list --repo "$GH_REPO" --state open -L 40 --json number,title,labels,url,updatedAt >>"$ctx" 2>"$gh_list_err"; then
      rm -f "$gh_list_err"
      G001_GH_OK=1
      local num untracked=0
      while IFS= read -r num; do
        [[ -z "${num:-}" ]] && continue
        if ! issue_linked_in_root_tasks "$num"; then
          untracked=$((untracked + 1))
          echo "UNTRACKED_IN_TASKS issue #$num" >>"$ctx"
        fi
      done < <(gh issue list --repo "$GH_REPO" --state open -L 40 --json number -q '.[].number' 2>/dev/null || true)
      G001_UNTRACKED_ISSUES=$untracked
    else
      {
        echo "(gh issue list failed — see stderr below — trying REST fallback)"
        echo "=== gh issue list stderr ==="
        cat "$gh_list_err" 2>/dev/null || true
      } >>"$ctx"
      if gh_stderr_looks_like_auth_failure "$gh_list_err"; then
        G001_GH_AUTH_FAILED=1
      fi
      rm -f "$gh_list_err"
      {
        echo ""
        echo "=== gh api fallback: repos/${GH_REPO}/issues?state=open&per_page=40 (no PRs) ==="
      } >>"$ctx"
      if gh api "repos/${GH_REPO}/issues?state=open&per_page=40" \
        --jq '.[] | select(.pull_request == null) | {number,title,labels:[.labels[].name],updatedAt,url}' >>"$ctx" 2>"$gh_api_err"; then
        rm -f "$gh_api_err"
        G001_GH_OK=1
        G001_GH_AUTH_FAILED=0
        local num2 untracked2=0
        while IFS= read -r num2; do
          [[ -z "${num2:-}" ]] && continue
          if ! issue_linked_in_root_tasks "$num2"; then
            untracked2=$((untracked2 + 1))
            echo "UNTRACKED_IN_TASKS issue #$num2" >>"$ctx"
          fi
        done < <(gh api "repos/${GH_REPO}/issues?state=open&per_page=40" --jq '.[] | select(.pull_request == null) | .number' 2>/dev/null || true)
        G001_UNTRACKED_ISSUES=$untracked2
      else
        {
          echo "(gh api fallback also failed — stderr:"
          cat "$gh_api_err" 2>/dev/null || true
          echo ")"
          echo "Fix: gh auth login, or GH_TOKEN with repo scope for private repos."
        } >>"$ctx"
        if gh_stderr_looks_like_auth_failure "$gh_api_err"; then
          G001_GH_AUTH_FAILED=1
        fi
        rm -f "$gh_api_err"
      fi
    fi
  else
    echo "(neither glab nor gh on PATH — cannot list issues)" >>"$ctx"
  fi

  {
    echo ""
    echo "=== Docker log incident heuristics (${AGENT_DOCKER_CONTAINERS:-none configured}) ==="
  } >>"$ctx"

  local last_iso
  last_iso=$(last_review_iso_utc)
  local log_args=()
  if [[ -n "$last_iso" ]]; then
    log_args=(--since "$last_iso")
  else
    log_args=(--tail 800)
  fi

  if [[ -z "${AGENT_DOCKER_CONTAINERS// }" ]]; then
    echo "AGENT_DOCKER_CONTAINERS unset — Docker log pass skipped (see agents/IFNEWMUST.md)." >>"$ctx"
  elif docker info >/dev/null 2>&1; then
    local c raw hits
    # shellcheck disable=SC2086
    for c in ${AGENT_DOCKER_CONTAINERS}; do
      if docker inspect "$c" >/dev/null 2>&1; then
        echo "" >>"$ctx"
        echo "--- $c (${log_args[*]}) ---" >>"$ctx"
        raw=$(docker logs "$c" "${log_args[@]}" 2>&1 || true)
        hits=$(printf '%s\n' "$raw" | grep -iE \
          'traceback|Exception in ASGI|Internal Server|Application bundle generation failed|TS[0-9]{4}|NG[0-9]{4}|\bFATAL\b' \
          | head -n 80 || true)
        if [[ -z "$hits" ]]; then
          hits=$(printf '%s\n' "$raw" | grep -E ' [45][0-9][0-9] ' | grep -vE ':[0-9]{5} -' | head -n 80 || true)
        fi
        if [[ -n "$hits" ]]; then
          G001_LOG_SIGNALS=1
          printf '%s\n' "$hits" >>"$ctx"
        else
          echo "(no heuristic matches in sampled window)" >>"$ctx"
        fi
      else
        echo "" >>"$ctx"
        echo "--- $c (container not present) ---" >>"$ctx"
      fi
    done
  else
    echo "Docker not available or not running — log pass skipped." >>"$ctx"
  fi

  {
    echo ""
    echo "=== Preflight summary ==="
    echo "G001_GH_OK=$G001_GH_OK G001_GH_AUTH_FAILED=$G001_GH_AUTH_FAILED G001_UNTRACKED_ISSUES=$G001_UNTRACKED_ISSUES G001_LOG_SIGNALS=$G001_LOG_SIGNALS"
  } >>"$ctx"
}

# After prepare_001_preflight_context: should we invoke cursor-agent for 001?
should_run_001_cursor_agent() {
  if [[ "${AGENT_001_SKIP_PREFLIGHT:-0}" == "1" ]]; then
    return 0
  fi
  if [[ "${AGENT_LOG_REVIEWER_ALWAYS:-0}" == "1" ]]; then
    return 0
  fi
  if [[ "$G001_LOG_SIGNALS" == "1" ]]; then
    # Default: do not spend cursor-agent on log-only noise when GitHub queue is empty.
    if [[ "${AGENT_001_LOCAL_LOG_REVIEWER:-1}" != "0" ]] && [[ "$G001_GH_OK" == "1" ]] && [[ "${G001_UNTRACKED_ISSUES:-0}" -eq 0 ]]; then
      return 1
    fi
    return 0
  fi
  if [[ "$G001_GH_OK" == "1" ]] && [[ "${G001_UNTRACKED_ISSUES:-0}" -gt 0 ]]; then
    return 0
  fi
  if [[ "$G001_GH_OK" == "0" ]] && [[ "${AGENT_001_RUN_WHEN_GH_UNKNOWN:-0}" == "1" ]]; then
    return 0
  fi
  return 1
}

# True when local LLM triage can run: llama.cpp OpenAI API up (/v1/models) + python3, or Ollama with ≥1 model.
# Disable triage entirely with AGENT_001_OLLAMA_LOG_TRIAGE=0.
# Ollama checks use OLLAMA_HOST (default http://127.0.0.1:11434) to match scripts/agent-ollama-log-triage.sh.
local_llm_triage_available() {
  [[ "${AGENT_001_OLLAMA_LOG_TRIAGE:-}" != "0" ]] || return 1
  local base="${LLAMA_CPP_BASE_URL:-http://127.0.0.1:8080/v1}"
  local oh="${OLLAMA_HOST:-http://127.0.0.1:11434}"
  base="${base%/}"
  if curl -sfS -m 3 -o /dev/null "${base}/models" 2>/dev/null && command -v python3 >/dev/null 2>&1; then
    return 0
  fi
  if command -v ollama >/dev/null 2>&1 && OLLAMA_HOST="$oh" ollama list 2>/dev/null | tail -n +2 | head -1 | grep -q '[[:graph:]]'; then
    return 0
  fi
  return 1
}

# If only Docker heuristics fired (no untracked issues), local LLM may clear G001_LOG_SIGNALS.
# Default: Ollama first, then llama.cpp (AGENT_001_LLAMA_CPP_FIRST=1 for legacy llama-first order).
maybe_local_llm_downgrade_log_signals() {
  local ctx="$1"
  local ollama_model="${OLLAMA_MODEL:-Gemma4:latest}"
  local llama_model="${LLAMA_CPP_MODEL:-Bonsai-8B.gguf}"
  local llama_base="${LLAMA_CPP_BASE_URL:-http://127.0.0.1:8080/v1}"
  local triage_label
  if [[ "${AGENT_001_LLAMA_CPP_FIRST:-}" == "1" ]]; then
    triage_label="llama.cpp @ ${llama_base} (${llama_model}) → Ollama (${ollama_model})"
  else
    triage_label="Ollama (${ollama_model}) → llama.cpp @ ${llama_base} (${llama_model})"
  fi
  local_llm_triage_available || return 0
  [[ "$G001_LOG_SIGNALS" == "1" ]] || return 0
  [[ "${G001_UNTRACKED_ISSUES:-0}" -eq 0 ]] || return 0
  local triage_script="${REPO_ROOT}/scripts/agent-ollama-log-triage.sh"
  [[ -f "$triage_script" ]] || return 0
  echo "----- 001 local LLM log triage: auto (${triage_label})"
  set +e
  OLLAMA_MODEL="$ollama_model" bash "$triage_script" "$ctx"
  local trc=$?
  set -e
  if ((trc == 1)); then
    G001_LOG_SIGNALS=0
    echo "----- 001 local LLM log triage: SKIP (log heuristics downgraded by local model)"
    {
      echo ""
      echo "=== Local LLM log triage (${triage_label}) ==="
      echo "SKIP — Docker incident flag cleared (local triage)."
    } >>"$ctx"
  elif ((trc == 2)); then
    echo "----- 001 local LLM log triage: error or empty output — keeping Docker heuristics"
  fi
}

# Integrate latest origin/development before any step that may edit the repo.
sync_repo() {
  if [[ "${AGENT_GIT_SYNC:-1}" == "0" ]]; then
    echo "----- git sync (skip: AGENT_GIT_SYNC=0)"
    return 0
  fi
  echo "-----> git sync development $(date "+%Y-%m-%d %H:%M:%S") <----"
  if ! bash "${REPO_ROOT}/scripts/git-sync-development.sh"; then
    echo "ERROR: git sync failed (conflicts, network, or missing origin/development). Resolve and retry." >&2
    return 1
  fi
}

# True if agents/tasks/ root has ≥1 file matching any glob (e.g. NEW-*.md WIP-*.md).
any_root_task_glob() {
  shopt -s nullglob
  local g matches
  for g in "$@"; do
    matches=("$TASKDIR"/$g)
    if (( ${#matches[@]} > 0 )); then
      shopt -u nullglob
      return 0
    fi
  done
  shopt -u nullglob
  return 1
}

has_repo_uncommitted_changes() {
  ( cd "$REPO_ROOT" && { ! git diff --quiet 2>/dev/null || ! git diff --staged --quiet 2>/dev/null; } )
}

# Paths changed vs HEAD plus untracked (excluding ignored), one per line.
committer_changed_paths() {
  ( cd "$REPO_ROOT" && {
    git diff --name-only HEAD 2>/dev/null || true
    git ls-files --others --exclude-standard 2>/dev/null || true
  } | sort -u )
}

# True when every changed path is a reviewer stamp/scan file (no real task or app work).
# Used to avoid commit+push spam that would trigger GitLab CI / Actions on idle loops.
committer_paths_all_stamp_only() {
  local f had=0
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    had=1
    case "$f" in
      agents/001-gh-reviewer/time-of-last-review.txt) ;;
      agents/005-marketing-repos-reviewer/time-of-last-review.txt) ;;
      agents/005-marketing-repos-reviewer/last-scan.json) ;;
      agents/008-enhancement-reviewer/time-of-last-review.txt) ;;
      agents/008-enhancement-reviewer/last-scan.json) ;;
      *) return 1 ;;
    esac
  done < <(committer_changed_paths)
  ((had == 1))
}

# True when the dirty tree has at least one “real” path (tasks, site code, docs — not stamps alone).
committer_has_real_work_changes() {
  has_repo_uncommitted_changes || return 1
  ! committer_paths_all_stamp_only
}

# After committer created a new commit, comment on linked GitHub issues (non-fatal).
committer_notify_github_issues_if_new_commit() {
  local before="${1:-}"
  local after
  [[ -n "$before" ]] || return 0
  after=$(cd "$REPO_ROOT" && git rev-parse HEAD 2>/dev/null) || return 0
  [[ "$before" != "$after" ]] || return 0
  if [[ -x "$REPO_ROOT/scripts/link-commit-to-github-issues.sh" ]]; then
    "$REPO_ROOT/scripts/link-commit-to-github-issues.sh" "$after" || true
  fi
}

# Only invoke agent if condition is true and prompt file exists.
# Usage: run_agent "description" "condition_cmd" "prompt_relative_path" "message" [step_key]
# step_key selects per-step timeout (testing, feat, coding, …); default "default".
# For coding|handoff|testing|closing, wall-clock seconds are accumulated onto the
# active task file (Agent runtime sec) for honest Redmine time_entry.
run_agent() {
  local desc="$1" cond="$2" prompt="$3" msg="$4"
  local step="${5:-default}"
  local p="${SCRIPTDIR}/${prompt}"
  if [[ ! -f "$p" ]]; then
    echo "----- $desc (skip: missing prompt $prompt — see docs/agent-loop.md)"
    return 0
  fi
  if ! have_cursor_agent; then
    echo "----- $desc (skip: cursor-agent not on PATH)"
    return 0
  fi
  if eval "$cond" 2>/dev/null; then
    echo "-----> $desc $(date "+%Y-%m-%d %H:%M:%S") <----"
    echo "starting cursor-agent with prompt: $prompt"
    echo "msg: $msg"
    echo "---"
    local _t0 _t1 _elapsed
    _t0=$(date +%s)
    set +e
    echo "cursor-agent model: ${AGENT_CURSOR_MODEL} (AGENT_CURSOR_MODEL)" >&2
    invoke_cursor_agent "$step" --model "$AGENT_CURSOR_MODEL" --yolo -p "$prompt" "$msg"
    local _ca_rc=$?
    set -e
    _t1=$(date +%s)
    _elapsed=$((_t1 - _t0))
    case "$step" in
      feat|coding|handoff|testing|closing)
        if ((_elapsed > 0)) && command -v python3 >/dev/null 2>&1 && [[ -f "${SCRIPTDIR}/lib/agent_runtime.py" ]]; then
          python3 "${SCRIPTDIR}/lib/agent_runtime.py" accumulate --step "$step" --seconds "$_elapsed" || true
        fi
        # Chrome MCP: prune leftover CDP tabs (keep 1) — avoids host RAM saturation
        if [[ -x "${REPO_ROOT}/../chrome-mcp/scripts/close-extra-tabs.sh" ]]; then
          "${REPO_ROOT}/../chrome-mcp/scripts/close-extra-tabs.sh" || true
        elif [[ -x /home/amvara/projects/chrome-mcp/scripts/close-extra-tabs.sh ]]; then
          /home/amvara/projects/chrome-mcp/scripts/close-extra-tabs.sh || true
        fi
        ;;
    esac
    if ((_ca_rc == 124)); then
      echo "----- $desc: cursor-agent TIMED OUT (wall-clock limit; continuing loop — non-fatal)" >&2
      echo "----- $desc: if a task stayed TESTING-/WIP-, the next cycle will retry or finish it" >&2
    elif ((_ca_rc != 0)); then
      echo "----- $desc: cursor-agent exited ${_ca_rc} (continuing loop — non-fatal)" >&2
    fi
  else
    echo "----- $desc (skip: nothing to do)"
  fi
  echo "<-- end of $desc $(date "+%Y-%m-%d %H:%M:%S") -->"
  echo "--------------------------------"
  echo ""
}

# One-line stamp when 001 skips cursor-agent (local log reviewer path).
append_001_local_no_cursor_stamp() {
  local ctx="$1"
  local iso line
  iso=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  line="${iso} UTC | 001 local (no cursor-agent) | FEAT: 0 | NEW: 0 | G001_GH_OK=${G001_GH_OK} G001_UNTRACKED_ISSUES=${G001_UNTRACKED_ISSUES} G001_LOG_SIGNALS=${G001_LOG_SIGNALS} | digest: ${ctx}"
  mkdir -p "$(dirname "$LAST_REVIEW_FILE")"
  printf '%s\n\n' "$line" >>"$LAST_REVIEW_FILE"
  {
    echo ""
    echo "=== 001 cursor-agent skipped (local log reviewer) ==="
    echo "$line"
    echo "cursor-agent was not invoked: GitHub preflight succeeded, zero untracked issues, and AGENT_001_LOCAL_LOG_REVIEWER is not 0 (default 1). Set AGENT_001_LOCAL_LOG_REVIEWER=0 to allow cursor-agent when Docker log heuristics fire alone."
  } >>"$ctx"
}

warn_001_github_auth_if_needed() {
  local d="${AGENT_LOOP_TMP:-${TMPDIR:-/tmp}/agent-loop}"
  if [[ "${G001_GH_AUTH_FAILED:-0}" == "1" ]]; then
    echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!" >&2
    echo "!!! 001 / Issues: NOT AUTHENTICATED (401/404 — missing or bad token). !!!" >&2
    echo "!!! Open issues are NOT visible to the preflight — no FEAT queue. !!!" >&2
    if [[ "${AGENT_ISSUE_TRACKER}" == "gitlab" ]]; then
      echo "!!! Fix: glab auth login --hostname ${AGENT_GITLAB_HOST:-git.amvara.de}  (PAT with api scope) !!!" >&2
    else
      echo "!!! Fix: gh auth login   or   export GH_TOKEN=<token with repo scope>          !!!" >&2
    fi
    echo "!!! Digest: $d/001-latest-context.txt                                                    !!!" >&2
    echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!" >&2
  fi
}

step_log_reviewer() {
  echo "-----> log reviewer (001) <----"
  mkdir -p "$AGENT_LOOP_TMP"
  local ctx="${AGENT_LOOP_TMP}/001-latest-context.txt"
  prepare_001_preflight_context "$ctx"
  maybe_local_llm_downgrade_log_signals "$ctx"
  echo "----- 001 preflight digest: $ctx"
  warn_001_github_auth_if_needed
  if should_run_001_cursor_agent; then
    if ! have_cursor_agent; then
      echo "----- log reviewer (001) (skip: cursor-agent not on PATH — this run wanted cursor-agent)" >&2
      return 0
    fi
    if ! sync_repo; then
      echo "----- log reviewer (001) (skip this run: git sync failed — loop continues)" >&2
      return 0
    fi
    prepare_001_preflight_context "$ctx"
    maybe_local_llm_downgrade_log_signals "$ctx"
    warn_001_github_auth_if_needed
    if ! should_run_001_cursor_agent; then
      echo "----- log reviewer (001) (skip after sync+preflight: gate closed — e.g. local LLM downgraded logs only)"
      return 0
    fi
    local msg
    msg="Run 001: Read the preflight digest first (absolute path): $ctx
Then follow 001-gh-reviewer.md — (A) GitLab issues → up to 3 × FEAT-*.md (dedupe as documented; use ./scripts/gitlab-issue.sh). (B) Docker logs → NEW-*.md only for real standing incidents (this install has no app containers). Task conventions: TASKS-README.md. Do your job."
    run_agent "log reviewer (001)" \
      "true" \
      "001-gh-reviewer.md" \
      "$msg" \
      "log"
  elif [[ "$G001_LOG_SIGNALS" == "1" ]] && [[ "$G001_GH_OK" == "1" ]] && [[ "${G001_UNTRACKED_ISSUES:-0}" -eq 0 ]] && [[ "${AGENT_001_LOCAL_LOG_REVIEWER:-1}" != "0" ]]; then
    echo "----- log reviewer (001) (skip cursor-agent: local log review — Docker heuristics only, GitHub ok, zero untracked issues)"
    append_001_local_no_cursor_stamp "$ctx"
  else
    echo "----- log reviewer (001) (skip: nothing for 001 — no open issues missing a task link, no log incident heuristics)"
    echo "----- Override: AGENT_LOG_REVIEWER_ALWAYS=1 or AGENT_001_SKIP_PREFLIGHT=1 (always invoke); AGENT_001_RUN_WHEN_GH_UNKNOWN=1 if gh failed but you still want a run; AGENT_001_LOCAL_LOG_REVIEWER=0 to invoke cursor-agent when only Docker heuristics fire."
  fi
}

# G005_* set by scripts/marketing-repos-preflight.sh (sourced via eval of Summary lines).
prepare_005_preflight_context() {
  local ctx="$1"
  G005_GH_OK=0
  G005_GH_AUTH_FAILED=0
  G005_NEW_REPOS=0
  G005_CHANGED_REPOS=0
  G005_UNTRACKED_ISSUES=0
  G005_DEPLOY_CANDIDATES=0
  mkdir -p "$(dirname "$ctx")"
  if [[ ! -x "$MKT_PREFLIGHT" ]]; then
    echo "G005 preflight script missing: $MKT_PREFLIGHT" >"$ctx"
    return 0
  fi
  MARKETING_PREFLIGHT_READONLY="${2:-0}" AGENT_REPO_ROOT="$REPO_ROOT" bash "$MKT_PREFLIGHT" "$ctx" || true
  local line
  while IFS= read -r line; do
    case "$line" in
      G005_GH_OK=*) eval "$line" 2>/dev/null || true ;;
      G005_GH_AUTH_FAILED=*) eval "$line" 2>/dev/null || true ;;
      G005_NEW_REPOS=*) eval "$line" 2>/dev/null || true ;;
      G005_CHANGED_REPOS=*) eval "$line" 2>/dev/null || true ;;
      G005_UNTRACKED_ISSUES=*) eval "$line" 2>/dev/null || true ;;
      G005_DEPLOY_CANDIDATES=*) eval "$line" 2>/dev/null || true ;;
    esac
  done < <(grep -E '^G005_' "$ctx" 2>/dev/null || true)
}

should_run_005_cursor_agent() {
  [[ "${AGENT_MARKETING_REVIEWER_ALWAYS:-0}" == "1" ]] && return 0
  [[ "${AGENT_005_SKIP_PREFLIGHT:-0}" == "1" ]] && return 0
  [[ "${G005_GH_OK:-0}" != "1" ]] && return 1
  (( G005_NEW_REPOS + G005_CHANGED_REPOS + G005_UNTRACKED_ISSUES + G005_DEPLOY_CANDIDATES > 0 ))
}

step_marketing_repos() {
  if [[ "${AGENT_ENABLE_005}" == "0" ]]; then
    echo "----- satellite/marketing repos reviewer (005) (skip: AGENT_ENABLE_005=0)"
    return 0
  fi
  echo "-----> satellite/marketing repos reviewer (005) <----"
  mkdir -p "$AGENT_LOOP_TMP"
  local ctx="${AGENT_LOOP_TMP}/005-latest-context.txt"
  prepare_005_preflight_context "$ctx" 1
  echo "----- 005 preflight digest: $ctx"
  if [[ "${G005_GH_AUTH_FAILED:-0}" == "1" ]]; then
    echo "!!! 005 / GitHub: auth failed — marketing repo scan incomplete. Fix gh auth login !!!" >&2
  fi
  if should_run_005_cursor_agent; then
    if ! have_cursor_agent; then
      echo "----- marketing repos (005) (skip: cursor-agent not on PATH)" >&2
      MARKETING_PREFLIGHT_READONLY=0 AGENT_REPO_ROOT="$REPO_ROOT" bash "$MKT_PREFLIGHT" "$ctx" >/dev/null 2>&1 || true
      return 0
    fi
    if ! sync_repo; then
      echo "----- marketing repos (005) (skip: git sync failed)" >&2
      return 0
    fi
    local msg
    msg="Run 005: Read the preflight digest first (absolute path): $ctx
Then follow 005-marketing-repos-reviewer.md — satellite/marketing role is disabled on this install (AGENT_ENABLE_005=0). If enabled later, use project manifests. Task conventions: TASKS-README.md. Do your job."
    run_agent "marketing repos reviewer (005)" \
      "true" \
      "005-marketing-repos-reviewer.md" \
      "$msg" \
      "marketing"
    MARKETING_PREFLIGHT_READONLY=0 AGENT_REPO_ROOT="$REPO_ROOT" bash "$MKT_PREFLIGHT" "$ctx" >/dev/null 2>&1 || true
  else
    echo "----- marketing repos (005) (skip: no new/changed repos, deploy candidates, or untracked marketing issues)"
    echo "----- Override: AGENT_MARKETING_REVIEWER_ALWAYS=1 or AGENT_005_SKIP_PREFLIGHT=1"
    MARKETING_PREFLIGHT_READONLY=0 AGENT_REPO_ROOT="$REPO_ROOT" bash "$MKT_PREFLIGHT" "$ctx" >/dev/null 2>&1 || true
  fi
}

# G008_* set by scripts/enhancement-reviewer-preflight.sh (sourced via eval of Summary lines).
prepare_008_preflight_context() {
  local ctx="$1"
  G008_OK=0
  G008_DAYS_SINCE_LAST_REVIEW=999
  G008_WEEKLY_DUE=0
  G008_DOC_DRIFT=0
  G008_TASK_SIGNALS=0
  G008_DEMO_SIGNALS=0
  G008_SIGNALS=0
  mkdir -p "$(dirname "$ctx")"
  if [[ ! -x "$ENH_PREFLIGHT" ]]; then
    echo "G008 preflight script missing: $ENH_PREFLIGHT" >"$ctx"
    return 0
  fi
  ENHANCEMENT_PREFLIGHT_READONLY="${2:-1}" AGENT_REPO_ROOT="$REPO_ROOT" bash "$ENH_PREFLIGHT" "$ctx" || true
  local line
  while IFS= read -r line; do
    case "$line" in
      G008_OK=*) eval "$line" 2>/dev/null || true ;;
      G008_DAYS_SINCE_LAST_REVIEW=*) eval "$line" 2>/dev/null || true ;;
      G008_WEEKLY_DUE=*) eval "$line" 2>/dev/null || true ;;
      G008_DOC_DRIFT=*) eval "$line" 2>/dev/null || true ;;
      G008_TASK_SIGNALS=*) eval "$line" 2>/dev/null || true ;;
      G008_DEMO_SIGNALS=*) eval "$line" 2>/dev/null || true ;;
      G008_SIGNALS=*) eval "$line" 2>/dev/null || true ;;
    esac
  done < <(grep -E '^G008_' "$ctx" 2>/dev/null || true)
}

should_run_008_cursor_agent() {
  [[ "${AGENT_ENHANCEMENT_REVIEWER_ALWAYS:-0}" == "1" ]] && return 0
  [[ "${AGENT_008_SKIP_PREFLIGHT:-0}" == "1" ]] && return 0
  [[ "${G008_OK:-0}" != "1" ]] && return 1
  (( G008_WEEKLY_DUE + G008_DOC_DRIFT + G008_TASK_SIGNALS + G008_DEMO_SIGNALS > 0 ))
}

step_enhancement_reviewer() {
  if [[ "${AGENT_ENABLE_008}" == "0" ]]; then
    echo "----- enhancement reviewer (008) (skip: AGENT_ENABLE_008=0)"
    return 0
  fi
  echo "-----> enhancement reviewer (008) <----"
  local ctx="${AGENT_LOOP_TMP}/008-latest-context.txt"
  prepare_008_preflight_context "$ctx"
  echo "----- 008 preflight digest: $ctx"
  if should_run_008_cursor_agent; then
    if ! have_cursor_agent; then
      echo "----- enhancement (008) (skip: cursor-agent not on PATH)" >&2
      ENHANCEMENT_PREFLIGHT_READONLY=0 AGENT_REPO_ROOT="$REPO_ROOT" prepare_008_preflight_context "$ctx" 0
      return 0
    fi
    if ! sync_repo; then
      echo "----- enhancement (008) (skip: git sync failed)" >&2
      return 0
    fi
    local msg="Run 008: Read the preflight digest first (absolute path): $ctx
Then follow 008-enhancement-reviewer.md — weekly improvement sweep; create up to 3 FEAT-0-* or NEW-0-* tasks from SIGNAL lines (no bulk doc rewrites). Task conventions: TASKS-README.md. Do your job."
    run_agent "enhancement reviewer (008)" \
      "true" \
      "008-enhancement-reviewer.md" \
      "$msg" \
      "enhancement"
    ENHANCEMENT_PREFLIGHT_READONLY=0 AGENT_REPO_ROOT="$REPO_ROOT" prepare_008_preflight_context "$ctx" 0
  else
    echo "----- enhancement (008) (skip: weekly not due and no preflight signals; days=${G008_DAYS_SINCE_LAST_REVIEW:-?})"
    echo "----- Override: AGENT_ENHANCEMENT_REVIEWER_ALWAYS=1 or AGENT_008_SKIP_PREFLIGHT=1"
    ENHANCEMENT_PREFLIGHT_READONLY=0 AGENT_REPO_ROOT="$REPO_ROOT" prepare_008_preflight_context "$ctx" 0
  fi
}

step_feat() {
  if ! any_root_task_glob 'FEAT-*.md'; then
    echo "----- feature coding (FEAT) (skip: no FEAT-*.md — no sync, no agent)"
    return 0
  fi
  if ! sync_repo; then
    echo "----- feature coding (FEAT) (skip: git sync failed)" >&2
    return 0
  fi
  echo "-----> feature coding (FEAT) <----"
  run_agent "feature coding (FEAT)" \
    "any_root_task_glob 'FEAT-*.md'" \
    "010-feature-coder.md" \
    "Start feature coding now. Pick up a FEAT task if any. Do your job." \
    "feat"
}

step_feature_coder_handoff() {
  if ! any_root_task_glob 'WIP-*.md'; then
    echo "----- feature coder handoff (012) (skip: no WIP-*.md — no sync, no agent)"
    return 0
  fi
  if ! sync_repo; then
    echo "----- feature coder handoff (012) (skip: git sync failed)" >&2
    return 0
  fi
  echo "-----> feature coder handoff (012: WIP → UNTESTED check) <----"
  run_agent "feature coder handoff (012)" \
    "any_root_task_glob 'WIP-*.md'" \
    "012-feature-coder-handoff.md" \
    "Handoff pass: review WIP-*.md in agents/tasks/; if implementation is complete per TASKS-README.md, rename to UNTESTED-*.md and apply gh labels as in the prompt. Do your job." \
    "handoff"
}

step_coder() {
  if ! any_root_task_glob 'NEW-*.md' 'WIP-*.md'; then
    echo "----- coding (skip: no NEW-*.md or WIP-*.md — no sync, no agent)"
    return 0
  fi
  if ! sync_repo; then
    echo "----- coding (skip: git sync failed)" >&2
    return 0
  fi
  echo "-----> coding (NEW / WIP) <----"
  run_agent "coding" \
    "any_root_task_glob 'NEW-*.md' 'WIP-*.md'" \
    "002-coder/CODER.md" \
    "Start coding now. Prefer a NEW task if any (rename to WIP on start); otherwise continue an existing WIP to UNTESTED. Implement in this repo under the project app dirs (see AGENTS.md / IFNEWMUST). Do your job." \
    "coding"
}

step_tester() {
  if ! any_root_task_glob 'UNTESTED-*.md' 'TESTING-*.md'; then
    echo "----- testing (skip: no UNTESTED-*.md or TESTING-*.md — no sync, no agent)"
    return 0
  fi
  if ! sync_repo; then
    echo "----- testing (skip: git sync failed)" >&2
    return 0
  fi
  echo "-----> testing <----"
  run_agent "testing" \
    "any_root_task_glob 'UNTESTED-*.md' 'TESTING-*.md'" \
    "020-test.md" \
    "Start testing now. Prefer an UNTESTED task (rename to TESTING on start); if only TESTING-*.md remains, finish it — append Test report, then CLOSED (pass) or WIP (fail). Do your job." \
    "testing"
}

step_closing_review() {
  if ! any_root_task_glob 'CLOSED-*.md'; then
    echo "----- closing reviewer (skip: no CLOSED-*.md in tasks/ — no sync, no agent)"
    return 0
  fi
  if ! sync_repo; then
    echo "----- closing reviewer (skip: git sync failed)" >&2
    return 0
  fi
  echo "-----> closing reviewer (CLOSED in tasks/) <----"
  run_agent "closing" \
    "any_root_task_glob 'CLOSED-*.md'" \
    "030-closing-reviewer.md" \
    "Start closing review now. Process CLOSED-*.md in agents/tasks/; prepend summary; move to done/YYYY/MM/DD with scripts/move-agent-task-to-done.sh when done. Do your job." \
    "closing"
}

step_committer() {
  if ! has_repo_uncommitted_changes; then
    echo "----- committer (changelog + commit) (skip: no uncommitted changes — no sync, no agent)"
    return 0
  fi
  # Idle loops often dirty only time-of-last-review / last-scan stamps. Never commit+push
  # those alone — it floods GitLab CI/Actions without real task or site work.
  if committer_paths_all_stamp_only; then
    echo "----- committer (skip: stamp-only changes — leave local, no commit/push, avoids CI noise)"
    return 0
  fi
  if ! sync_repo; then
    echo "----- committer (skip: git sync failed)" >&2
    return 0
  fi
  if ! has_repo_uncommitted_changes; then
    echo "----- committer (skip after sync: working tree clean)"
    return 0
  fi
  if committer_paths_all_stamp_only; then
    echo "----- committer (skip after sync: stamp-only — leave local, no commit/push)"
    return 0
  fi
  echo "-----> committer (changelog + commit) <----"

  local head_before=""
  head_before=$(cd "$REPO_ROOT" && git rev-parse HEAD 2>/dev/null) || head_before=""

  if [[ "${AGENT_COMMITTER_USE_CURSOR:-1}" != "1" ]]; then
    echo "----- committer (skip cursor-agent: AGENT_COMMITTER_USE_CURSOR=0 — commit manually or set AGENT_COMMITTER_USE_CURSOR=1)"
    ( cd "$REPO_ROOT" && git status -sb ) || true
    return 0
  fi

  if ! have_cursor_agent; then
    echo "----- committer (skip: cursor-agent not on PATH — install cursor-agent or commit manually; then run scripts/link-commit-to-github-issues.sh)"
    return 0
  fi
  run_agent "committer (changelog + commit)" \
    "committer_has_real_work_changes" \
    "040-committer.md" \
    "Run the 040-committer role on main (see AGENTS.md / autoagents.env). Commit ONLY (no push unless AGENT_GIT_PUSH=1). ONLY when there is real work (agents/tasks/*, site HTML/CSS/JS/assets, docs). If the ONLY dirty files are reviewer stamps (time-of-last-review.txt / last-scan.json), do nothing — no commit, no push, no CHANGELOG, no version bumps (avoids GitLab CI spam). Before any commit: run git var GIT_AUTHOR_IDENT — author must be Luipy56 (or configured GIT_AUTHOR_*), NEVER root/root@…. Static site — optional CHANGELOG.md [Unreleased] only for real user-facing changes; no package version required. Commit message: concise subject plus Refs #N for related GitHub issues. Do NOT push unless AGENT_GIT_PUSH=1. Do NOT run link-commit-to-github-issues.sh (the loop runs it once after you finish, and skips when Refs already auto-links). Do not merge/push prod unless the user explicitly requests production promotion (prod may not exist yet)." \
    "committer"
  committer_notify_github_issues_if_new_commit "$head_before"
}


step_closure_notify() {
  # Optional post-committer client closure: screenshot + mail (see agents/035-closure-notify.md).
  if [[ "${AGENT_ENABLE_035_CLOSURE:-0}" != "1" ]]; then
    echo "----- closure notify (035) (skip: AGENT_ENABLE_035_CLOSURE=0)"
    return 0
  fi
  if ! have_cursor_agent; then
    echo "----- closure notify (035) (skip: cursor-agent not on PATH)"
    return 0
  fi
  local queue
  queue="$(find "$TASKDIR/done" -type f -name "CLOSED-*.md" -mtime -1 2>/dev/null | head -20 || true)"
  if [[ -z "$queue" ]]; then
    echo "----- closure notify (035) (skip: no recent CLOSED tasks in done/)"
    return 0
  fi
  local need=0
  local f
  for f in $queue; do
    if ! grep -qiE 'closure_notified:[[:space:]]*yes' "$f" 2>/dev/null; then
      need=1
      break
    fi
  done
  if [[ "$need" != "1" ]]; then
    echo "----- closure notify (035) (skip: recent CLOSED already notified)"
    return 0
  fi
  echo "-----> closure notify (035) <----"
  run_agent "closure notify (035)" \
    "true" \
    "035-closure-notify.md" \
    "Run the 035 closure notify role. For each recent CLOSED task in agents/tasks/done/ (last day) that lacks Meta closure_notified: yes, pick the GitHub issue number and the best https://rtf.de URL, write a one-paragraph client summary, then run ./scripts/cambios-closure-notify.py --url ... --issue N --summary \"...\". On success, set closure_notified: yes in that task file. Do not use --test-mail-only unless the operator explicitly asked for a test. Keep chrome tabs to 1." \
    "closing"
}


run_full_cycle() {
  echo "$(date)"
  step_log_reviewer
  step_marketing_repos
  step_enhancement_reviewer
  local i=0
  local has_feat
  while (( i < 5 )); do
    has_feat=false
    shopt -s nullglob
    for _ in "$TASKDIR"/FEAT-*.md; do has_feat=true; break; done
    shopt -u nullglob
    if ! $has_feat; then
      (( i == 0 )) && echo "----- feature coding (FEAT): queue empty, skipping up to 5 batch slots (saves git sync)"
      break
    fi
    step_feat
    ((i++)) || true
  done
  step_coder
  step_feature_coder_handoff
  step_tester
  step_closing_review
  step_committer
  step_closure_notify
}

usage() {
  cat >&2 <<EOF
Usage: $(basename "$0") [COMMAND]

  (no args)       Run full agent cycle every ${AGENT_LOOP_SLEEP_MINUTES:-5} minutes (loop; sleep is minute-based via conversion to seconds).

  Single run:
    log, log-reviewer, 001   Issue / log incident reviewer (001; GitLab via glab; runs first in full cycle)
    marketing, mkt, 005      Satellite/marketing repos reviewer (optional; AGENT_ENABLE_005=0 to disable)
    enhancement, enhance, 008  Enhancement reviewer (weekly docs/demo/queue sweep → FEAT-0 / NEW-0)
    feat, feature   Feature coder (FEAT-*.md in agents/tasks/)
    coder           Coder (NEW-*.md or WIP-*.md)
    handoff, 012    Feature-coder handoff (WIP-*.md → verify complete → UNTESTED-*.md)
    tester          Tester (UNTESTED-*.md or in-progress TESTING-*.md)
    closing-review  Closing reviewer (CLOSED-*.md still in agents/tasks/)
    committer       Changelog + commit when the repo has local changes
    closure-notify, 035  Client closure screenshot + mail (after committer)

    help, -h, --help   Show this help

Environment (see agents/IFNEWMUST.md and agents/autoagents.env.example):
  AGENT_GH_REPO              GitLab/GitHub project path (Robotic-Tech-Frox/robotic-tech-frox.github.io).
  AGENT_ISSUE_TRACKER        gitlab (default here) or github.
  AGENT_GITLAB_HOST          Self-hosted GitLab host (git.amvara.de).
  AGENT_DOCKER_CONTAINERS    Space-separated container names for 001 log heuristics (empty = skip).
  AGENT_ENABLE_005           If 0, skip satellite/marketing reviewer (default: 0).
  AGENT_ENABLE_008           If 0, skip enhancement reviewer (default: 1).
  AGENT_LOOP_SLEEP_MINUTES   Sleep between full cycles when looping (default: 5).
  AGENT_GIT_SYNC             If 0, skip git fetch/pull before each step (default: 1).
  AGENT_LOOP_TMP             Directory for preflight digests (default: \$TMPDIR/agent-loop).
  AGENT_LOG_REVIEWER_ALWAYS  If 1, always invoke 001 cursor-agent (skip preflight gate).
  AGENT_001_SKIP_PREFLIGHT   If 1, always invoke 001 (legacy); digest still written when built.
  AGENT_001_RUN_WHEN_GH_UNKNOWN  If 1, run 001 when gh failed/missing and digest otherwise empty.
  AGENT_COMMITTER_USE_CURSOR   If 1 (default), run 040-committer via cursor-agent when there is real (non-stamp) dirty work. Stamp-only dirty trees never commit/push.
  AGENT_001_LOCAL_LOG_REVIEWER  If not 0 (default 1), never invoke cursor-agent for 001 when only Docker log heuristics fired and GitHub is clean.
  AGENT_CURSOR_MODEL               cursor-agent --model id (default: default = Cursor Auto; pin required — without --model the CLI can bill grok-4.7-high).
  AGENT_CURSOR_TIMEOUT             If 0, no wall-clock limit on cursor-agent (default: on).
  Redmine time_entry               Uses only task Meta "Agent runtime (sec)" (sum of feat/coding/handoff/testing/closing wall-clock). Never invents hours from FEAT stamp → Closed at.
  AGENT_CURSOR_TIMEOUT_MINUTES     Default max minutes per step (default: 25).
  AGENT_TESTER_TIMEOUT_MINUTES     Tester step limit (default: 32).
  AGENT_FEAT_TIMEOUT_MINUTES       Feature coder limit.
  AGENT_CODER_TIMEOUT_MINUTES      Main coder limit.
  AGENT_REVIEWER_TIMEOUT_MINUTES   001 / 005 / 008 limit.
  AGENT_MARKETING_REVIEWER_ALWAYS / AGENT_005_SKIP_PREFLIGHT / AGENT_ENHANCEMENT_REVIEWER_ALWAYS / AGENT_008_SKIP_PREFLIGHT
  On timeout the loop continues (exit 124); TESTING-/WIP- tasks are retried on the next cycle.

App stack: start separately (project run/dev script). Adaptation guide: agents/IFNEWMUST.md

Git: FEAT/NEW-WIP/tester/closing/committer run scripts/git-sync-development.sh only when that step has work. 001 syncs when its gate opens.

Prompt files in this directory (agents/): 001-gh-reviewer.md, 005-marketing-repos-reviewer.md (optional), 008-enhancement-reviewer.md, 010-feature-coder.md, 012-feature-coder-handoff.md, 020-test.md, 030-closing-reviewer.md, 040-committer.md; task naming: TASKS-README.md. Main coder (NEW/WIP): 002-coder/CODER.md if present.
EOF
}

if [[ -n "${1:-}" ]]; then
  case "$1" in
    help | -h | --help)
      usage
      exit 0
      ;;
    log | log-reviewer | 001) step_log_reviewer ;;
    marketing | mkt | 005) step_marketing_repos ;;
    enhancement | enhance | 008) step_enhancement_reviewer ;;
    feat | feature) step_feat ;;
    coder) step_coder ;;
    handoff | 012 | feature-handoff) step_feature_coder_handoff ;;
    tester) step_tester ;;
    closing-review | closing-closed) step_closing_review ;;
    committer) step_committer ;;
    closure-notify|closure|035) step_closure_notify ;;
    *)
      usage
      exit 1
      ;;
  esac
  exit 0
fi

if ! have_cursor_agent; then
  echo "cursor-agent not found on PATH. Install Cursor CLI or add to PATH." >&2
  echo "Loop aborted. Single commands will no-op until cursor-agent is available." >&2
  exit 1
fi

# Local wall-clock when the current sleep ends (GNU date first, then BSD/macOS).
next_cycle_eta_local() {
  local end_epoch=$(( $(date +%s) + sleepseconds ))
  local fmt='+%Y-%m-%d %H:%M:%S %z'
  date -d "@$end_epoch" "$fmt" 2>/dev/null || date -r "$end_epoch" "$fmt" 2>/dev/null || echo "epoch ${end_epoch}"
}

while true; do
  run_full_cycle
  echo "----- sleeping ${sleepminutes}m (${sleepseconds}s); next cycle ~ $(next_cycle_eta_local)"
  sleep "$sleepseconds"
done

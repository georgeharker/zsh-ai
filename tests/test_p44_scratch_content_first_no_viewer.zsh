#!/usr/bin/env zsh
# tests/test_p44_scratch_content_first_no_viewer.zsh — a phase-aware bridge
# whose answer starts with no thinking (e.g. Claude with thinking omitted)
# must NOT open the thinking viewer: there's nothing to show, and an empty
# modal sitting over the prompt until the answer is complete is the bug.

source ${0:A:h}/lib/pty_harness.zsh
trap 'pty_cleanup_all; rm -f "$content_file" "$view_log"' EXIT

repo_root=${0:A:h:h}
export ZSH_AI_BRIDGE_BIN="${repo_root}/tests/mocks/zsh-ai-llm-mock"
export ZSH_AI_MDVIEW_BIN="${repo_root}/tests/mocks/zsh-ai-view-mock"

content_file=$(mktemp -t zshai-content.XXXXXX)
view_log=$(mktemp -t zshai-viewlog.XXXXXX)
print -l 'ls -la' 'ls -A' 'exa -la' >"$content_file"
export ZSH_AI_TEST_CONTENT_FILE="$content_file"
export ZSH_AI_TEST_PHASES=content
export ZSH_AI_TEST_DELAY=0.5
export ZSH_AI_TEST_VIEW_LOG="$view_log"

pty_spawn shellA
pty_press_keys shellA $'\030a'
pty_press_keys shellA 'list files'
pty_press_keys shellA $'\r'

pty_drain shellA 1.5
pty_inspect shellA || pty_fail "inspect failed"

pty_assert_eq "scratch state is select" \
    "select" "${_pty_fields[SCRATCH_STATE]}" || pty_fail
pty_assert_eq "candidate count = 3" "3" "${_pty_fields[CAND_COUNT]}" || pty_fail
[[ ! -s "$view_log" ]] || pty_fail "thinking viewer opened with no thinking"

pty_pass

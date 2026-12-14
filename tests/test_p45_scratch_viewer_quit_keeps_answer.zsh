#!/usr/bin/env zsh
# tests/test_p45_scratch_viewer_quit_keeps_answer.zsh — closing the thinking
# viewer before the bridge has finished must NOT cancel the request: the
# widget keeps waiting and the answer still arrives. Uses the older bridge
# shape ('streaming' only) — the path where the viewer always opens.

source ${0:A:h}/lib/pty_harness.zsh
trap 'pty_cleanup_all; rm -f "$content_file" "$thinking_file" "$view_log"' EXIT

repo_root=${0:A:h:h}
export ZSH_AI_BRIDGE_BIN="${repo_root}/tests/mocks/zsh-ai-llm-mock"
export ZSH_AI_MDVIEW_BIN="${repo_root}/tests/mocks/zsh-ai-view-mock"

content_file=$(mktemp -t zshai-content.XXXXXX)
thinking_file=$(mktemp -t zshai-thinking.XXXXXX)
view_log=$(mktemp -t zshai-viewlog.XXXXXX)
print -l 'git status' 'git status -sb' 'git st' >"$content_file"
print 'Considering git commands.' >"$thinking_file"
export ZSH_AI_TEST_CONTENT_FILE="$content_file"
export ZSH_AI_TEST_THINKING_FILE="$thinking_file"
export ZSH_AI_TEST_DELAY=1.5          # bridge still running when viewer quits
export ZSH_AI_TEST_VIEW_QUIT_EARLY=1  # user presses q straight away
export ZSH_AI_TEST_VIEW_LOG="$view_log"

pty_spawn shellA
pty_press_keys shellA $'\030a'
pty_press_keys shellA 'repo status'
pty_press_keys shellA $'\r'

pty_drain shellA 3
pty_inspect shellA || pty_fail "inspect failed"

[[ -s "$view_log" ]] || pty_fail "thinking viewer never opened"
pty_assert_eq "scratch state is select (not cancelled)" \
    "select" "${_pty_fields[SCRATCH_STATE]}" || pty_fail
pty_assert_eq "candidate count = 3" "3" "${_pty_fields[CAND_COUNT]}" || pty_fail

pty_pass

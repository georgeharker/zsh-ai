#!/usr/bin/env zsh
# tests/test_p48_scratch_viewer_ctrl_c_cancels.zsh — ^C inside the thinking
# viewer (which exits 130 for it, vs 0 for q / Esc) cancels the request
# outright: no "answering…" wait, no candidates.

source ${0:A:h}/lib/pty_harness.zsh
trap 'pty_cleanup_all; rm -f "$content_file" "$thinking_file"' EXIT

repo_root=${0:A:h:h}
export ZSH_AI_BRIDGE_BIN="${repo_root}/tests/mocks/zsh-ai-llm-mock"
export ZSH_AI_MDVIEW_BIN="${repo_root}/tests/mocks/zsh-ai-view-mock"

content_file=$(mktemp -t zshai-content.XXXXXX)
thinking_file=$(mktemp -t zshai-thinking.XXXXXX)
print -l 'uptime' >"$content_file"
print 'Hmm.' >"$thinking_file"
export ZSH_AI_TEST_CONTENT_FILE="$content_file"
export ZSH_AI_TEST_THINKING_FILE="$thinking_file"
export ZSH_AI_TEST_PHASES=thinking
export ZSH_AI_TEST_DELAY=5
export ZSH_AI_TEST_VIEW_QUIT_EARLY=1
export ZSH_AI_TEST_VIEW_RC=130

pty_spawn shellA
pty_press_keys shellA $'\030a'
pty_press_keys shellA 'load'
pty_press_keys shellA $'\r'

pty_drain shellA 1.2                  # well short of the 5s bridge delay
pty_inspect shellA || pty_fail "inspect failed"

pty_assert_eq "scratch closed by ^C in viewer" \
    "0" "${_pty_fields[SCRATCH_ACTIVE]}" || pty_fail
pty_assert_eq "no candidates" "0" "${_pty_fields[CAND_COUNT]:-0}" || pty_fail

pty_pass

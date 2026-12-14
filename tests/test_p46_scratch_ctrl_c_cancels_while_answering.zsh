#!/usr/bin/env zsh
# tests/test_p46_scratch_ctrl_c_cancels_while_answering.zsh — once the thinking
# viewer is gone, ^C during the "answering…" wait is the way to cancel: the
# bridge is killed and the scratchpad closes without candidates. Esc there
# must NOT cancel (Esc / q only dismiss) — checked first.

source ${0:A:h}/lib/pty_harness.zsh
trap 'pty_cleanup_all; rm -f "$content_file" "$thinking_file"' EXIT

repo_root=${0:A:h:h}
export ZSH_AI_BRIDGE_BIN="${repo_root}/tests/mocks/zsh-ai-llm-mock"
export ZSH_AI_MDVIEW_BIN="${repo_root}/tests/mocks/zsh-ai-view-mock"

content_file=$(mktemp -t zshai-content.XXXXXX)
thinking_file=$(mktemp -t zshai-thinking.XXXXXX)
print -l 'du -sh *' >"$content_file"
print 'Hmm.' >"$thinking_file"
export ZSH_AI_TEST_CONTENT_FILE="$content_file"
export ZSH_AI_TEST_THINKING_FILE="$thinking_file"
export ZSH_AI_TEST_PHASES=thinking
export ZSH_AI_TEST_DELAY=5
export ZSH_AI_TEST_VIEW_QUIT_EARLY=1

pty_spawn shellA
pty_press_keys shellA $'\030a'
pty_press_keys shellA 'disk usage'
pty_press_keys shellA $'\r'

pty_drain shellA 0.8                  # now in the answering wait
pty_press_keys shellA $'\e'           # Esc: ignored while answering
pty_drain shellA 0.5
pty_press_keys shellA $'\003'         # ^C: cancel
pty_drain shellA 1.2
pty_inspect shellA || pty_fail "inspect failed"

pty_assert_eq "scratch closed by ^C" \
    "0" "${_pty_fields[SCRATCH_ACTIVE]}" || pty_fail
pty_assert_eq "no candidates" "0" "${_pty_fields[CAND_COUNT]:-0}" || pty_fail

pty_pass

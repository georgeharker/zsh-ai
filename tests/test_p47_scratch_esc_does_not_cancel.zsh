#!/usr/bin/env zsh
# tests/test_p47_scratch_esc_does_not_cancel.zsh — Esc (like q) only
# dismisses: pressed during the "answering…" wait it must not cancel, and the
# answer still lands as candidates.

source ${0:A:h}/lib/pty_harness.zsh
trap 'pty_cleanup_all; rm -f "$content_file" "$thinking_file"' EXIT

repo_root=${0:A:h:h}
export ZSH_AI_BRIDGE_BIN="${repo_root}/tests/mocks/zsh-ai-llm-mock"
export ZSH_AI_MDVIEW_BIN="${repo_root}/tests/mocks/zsh-ai-view-mock"

content_file=$(mktemp -t zshai-content.XXXXXX)
thinking_file=$(mktemp -t zshai-thinking.XXXXXX)
print -l 'df -h' 'df -h /' 'duf' >"$content_file"
print 'Hmm.' >"$thinking_file"
export ZSH_AI_TEST_CONTENT_FILE="$content_file"
export ZSH_AI_TEST_THINKING_FILE="$thinking_file"
export ZSH_AI_TEST_PHASES=thinking
export ZSH_AI_TEST_DELAY=1.5
export ZSH_AI_TEST_VIEW_QUIT_EARLY=1

pty_spawn shellA
pty_press_keys shellA $'\030a'
pty_press_keys shellA 'free space'
pty_press_keys shellA $'\r'

pty_drain shellA 0.6                  # in the answering wait
pty_press_keys shellA $'\e'
pty_drain shellA 2.5
pty_inspect shellA || pty_fail "inspect failed"

pty_assert_eq "still select after Esc" \
    "select" "${_pty_fields[SCRATCH_STATE]}" || pty_fail
pty_assert_eq "candidate count = 3" "3" "${_pty_fields[CAND_COUNT]}" || pty_fail

pty_pass

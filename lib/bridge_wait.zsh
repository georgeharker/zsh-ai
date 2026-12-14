#!/usr/bin/env zsh
# lib/bridge_wait.zsh — spinner-driven waits on a running bridge, shared by
# the ask/modify flow (scratchpad.zsh kick_off) and the question flow
# (scratchpad_question.zsh).
#
# Both read the bridge's status fifo (--status-file), one event per line:
#
#   phases       capability marker, first line — this bridge (polyllmkit
#                >= 0.2.6) sends the two phase events below
#   streaming    first chunk of any kind (may carry no text at all)
#   thinking     first reasoning text
#   content      first answer text; the bridge closes the thinking sink
#                here, so a thinking viewer gets EOF and dismisses itself
#   complete / error / interrupted   terminal
#
# Spinner styles: `zle` draws in the ZLE message line (kick_off runs inside
# the widget); `tty` overstrikes a stderr line (the question flow has
# already printed below the prompt).

typeset -ga _zsh_ai_spin_frames=("⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧" "⠇" "⠏")

# $1 style, $2 text ("" clears).
_zsh_ai_spin_show() {
    if [[ "$1" == zle ]]; then
        zle -M -- "$2"
        zle -R 2>/dev/null
    elif [[ -n "$2" ]]; then
        print -nu2 -- $'\r'"$2"$'\e[K'
    else
        print -nu2 -- $'\r\e[K'
    fi
}

# Wait until it's clear whether to open the thinking viewer.
#   $1 status fd, $2 bridge pid, $3 spinner style, $4 spinner label
# Sets REPLY to:
#   thinking  reasoning is streaming — open the viewer
#   content   the answer started with no thinking — skip the viewer
#   done      the bridge finished, failed or died first
# An older bridge (no `phases` marker) can't tell thinking from content;
# its `streaming` maps to `thinking`, which is the pre-phase behaviour.
_zsh_ai_bridge_await_phase() {
    local sfd="$1" pid="$2" style="$3" label="$4"
    local line="" phased=0 i=0
    REPLY=done
    _zsh_ai_spin_show "$style" "${_zsh_ai_spin_frames[1]} $label…"
    while :; do
        # 100ms read timeout doubles as the spinner tick.
        if IFS= read -t 0.1 -u "$sfd" line 2>/dev/null; then
            case "$line" in
                phases)    phased=1; continue ;;
                streaming) (( phased )) && continue
                           REPLY=thinking; break ;;
                thinking)  REPLY=thinking; break ;;
                content)   REPLY=content;  break ;;
                complete|error|interrupted) REPLY=done; break ;;
                *) continue ;;   # be liberal: unknown future events
            esac
        fi
        kill -0 "$pid" 2>/dev/null || { REPLY=done; break; }
        i=$(( (i + 1) % 10 ))
        _zsh_ai_spin_show "$style" "${_zsh_ai_spin_frames[i + 1]} $label…"
    done
    _zsh_ai_spin_show "$style" ""
}

# Wait for the bridge to exit, with a spinner, letting the user cancel.
#   $1 status fd, $2 bridge pid, $3 spinner style, $4 spinner label
# Returns 0 once the bridge has exited on its own; 1 if the user pressed
# ^C (the bridge is then sent SIGTERM — the caller still `wait`s). Esc and
# q only ever dismiss the viewer; ^C is the one cancel key.
# Used once the thinking viewer is gone (dismissed by hand, or closed by
# EOF when the answer started) or was never opened: either way the answer
# is still coming, and closing a viewer must not cost the user the answer.
_zsh_ai_bridge_await_exit() {
    setopt LOCAL_OPTIONS LOCAL_TRAPS
    local sfd="$1" pid="$2" style="$3" label="$4"
    local line="" key="" i=0 cancelled=0
    # ^C as a signal (ISIG on) — handled, so the widget isn't torn down
    # mid-flight with the bridge and its fifos left behind.
    TRAPINT() { cancelled=1; return 0 }
    local hint="$label… (^C: cancel)"
    while kill -0 "$pid" 2>/dev/null; do
        _zsh_ai_spin_show "$style" "${_zsh_ai_spin_frames[i + 1]} $hint"
        # Drain status lines (not needed here — the pid is the truth — but
        # keeps the fifo from filling); the read timeout is the tick.
        IFS= read -t 0.1 -u "$sfd" line 2>/dev/null
        # ^C as a byte (raw tty, ISIG off) cancels; other keys are dropped.
        if read -s -t 0 -k 1 key </dev/tty 2>/dev/null; then
            [[ "$key" == $'\x03' ]] && cancelled=1
        fi
        (( cancelled )) && break
        i=$(( (i + 1) % 10 ))
    done
    _zsh_ai_spin_show "$style" ""
    if (( cancelled )); then
        kill "$pid" 2>/dev/null
        return 1
    fi
    return 0
}

# After the thinking viewer exits, keep the drainer (`tee log < bridge_fifo
# > viewer_fifo`) from wedging. If the viewer quit before ever opening
# viewer_fifo, tee is still blocked in its write-open — and `wait`ing on it
# would hang the widget. A throwaway reader unblocks it (tee then feeds it
# until the bridge closes thinking). If tee already had the fifo, this
# reader just sits in its own open; the caller kills it after the drainer
# is done.
#   $1 viewer fifo, $2 drainer pid. Sets REPLY to the reader's pid (or 0).
_zsh_ai_viewer_fifo_unwedge() {
    REPLY=0
    (( $2 > 0 )) && kill -0 "$2" 2>/dev/null || return 0
    ( cat < "$1" > /dev/null 2>&1 ) &
    REPLY=$!
}

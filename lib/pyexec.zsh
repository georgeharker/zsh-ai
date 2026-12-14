#!/usr/bin/env zsh
# lib/pyexec.zsh — pick the Python that runs the bridge / viewer / renderer,
# then exec a module with it. Sourced by the bin/* shims (zsh-ai-llm, mdview,
# mdrender, zsh-ai-models), which run as separate processes — so the choice
# travels in the environment, not a zstyle:
#
#   $ZSH_AI_VENV   a virtualenv directory; its bin/python is used. The plugin
#                  exports it from `zstyle ':zsh-ai:*' venv` at source time
#                  (see zsh-ai.plugin.zsh); set it directly to use the shims
#                  outside a configured shell.
#   (unset)        the plugin's own .venv (built by `uv sync`).
#
# The plugin's own `zsh_ai` package (src/) is put on PYTHONPATH so an external
# venv needs only polyllmkit installed, not this repo.

# $1 = plugin root, $2 = module, $3.. = module args. Never returns.
_zsh_ai_pyexec() {
    local root="$1" module="$2"
    shift 2
    local venv="$root/.venv"
    if [[ -n "${ZSH_AI_VENV:-}" ]]; then
        venv="${ZSH_AI_VENV/#\~/$HOME}"   # allow a literal ~
        if [[ ! -d "$venv" || ! -x "$venv/bin/python" ]]; then
            print -ru2 -- "zsh-ai: ZSH_AI_VENV=$ZSH_AI_VENV is not a virtualenv (no bin/python)"
            exit 127
        fi
    elif [[ ! -x "$venv/bin/python" ]]; then
        print -ru2 -- "zsh-ai: no venv at $venv — run \`uv sync\` there, or set zstyle ':zsh-ai:*' venv"
        exit 127
    fi
    export PYTHONPATH="$root/src${PYTHONPATH:+:$PYTHONPATH}"
    exec "$venv/bin/python" -m "$module" "$@"
}

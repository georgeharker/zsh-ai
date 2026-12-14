#!/usr/bin/env zsh
# lib/pyexec.zsh — pick the Python that runs the bridge / viewer / renderer,
# then exec a module with it. Sourced by the bin/* shims (zsh-ai-llm, mdview,
# mdrender, zsh-ai-models), which run as separate processes — so the choice
# travels in the environment, not a zstyle:
#
#   $ZSH_AI_PYTHON   an interpreter (…/bin/python) OR a venv directory. The
#                    plugin exports it from `zstyle ':zsh-ai:*' python` at
#                    source time (see zsh-ai.plugin.zsh); set it directly to
#                    use the shims outside a configured shell.
#   (unset)          the plugin's own .venv (built by `uv sync`).
#
# The plugin's own `zsh_ai` package (src/) is put on PYTHONPATH so an external
# interpreter needs only polyllmkit installed, not this repo.

# $1 = plugin root, $2 = module, $3.. = module args. Never returns.
_zsh_ai_pyexec() {
    local root="$1" module="$2"
    shift 2
    local py="${ZSH_AI_PYTHON:-$root/.venv/bin/python}"
    py="${py/#\~/$HOME}"                # allow a literal ~ (e.g. quoted in a zstyle)
    [[ -d "$py" ]] && py="$py/bin/python"
    if [[ ! -x "$py" ]]; then
        if [[ -n "${ZSH_AI_PYTHON:-}" ]]; then
            print -ru2 -- "zsh-ai: ZSH_AI_PYTHON=$ZSH_AI_PYTHON is not a python interpreter or venv"
        else
            print -ru2 -- "zsh-ai: no venv at $root/.venv — run \`uv sync\` there, or set zstyle ':zsh-ai:*' python"
        fi
        exit 127
    fi
    export PYTHONPATH="$root/src${PYTHONPATH:+:$PYTHONPATH}"
    exec "$py" -m "$module" "$@"
}

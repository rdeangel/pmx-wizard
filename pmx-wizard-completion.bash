# Bash completion for pmx-wizard.sh
# Install: source /path/to/pmx-wizard-completion.bash   (e.g. from ~/.bashrc)
#      or: sudo cp pmx-wizard-completion.bash /etc/bash_completion.d/pmx-wizard
_pmx_wizard() {
    local cur prev dir t name
    cur="${COMP_WORDS[COMP_CWORD]:-}"
    prev="${COMP_WORDS[COMP_CWORD-1]:-}"
    dir="$HOME/.pmx-wizard"
    case "$prev" in
        --template)
            COMPREPLY=()
            for t in "$dir/templates"/*.conf; do
                [ -e "$t" ] || continue
                name="${t##*/}"
                name="${name%.conf}"
                [[ "$name" == "$cur"* ]] && COMPREPLY+=("$name")
            done
            return
            ;;
        --cloudinit-template)
            COMPREPLY=()
            for t in "$dir/cloud-init-templates"/*.yaml; do
                [ -e "$t" ] || continue
                name="${t##*/}"
                name="${name%.yaml}"
                [[ "$name" == "$cur"* ]] && COMPREPLY+=("$name")
            done
            return
            ;;
        --password-file|--ssh-key-file)
            COMPREPLY=($(compgen -f -- "$cur")); return ;;
        --network-type) COMPREPLY=($(compgen -W "dhcp static" -- "$cur")); return ;;
        --arch) COMPREPLY=($(compgen -W "amd64 arm64" -- "$cur")); return ;;
        --tui|--ui) COMPREPLY=($(compgen -W "auto gum dialog whiptail plain" -- "$cur")); return ;;
        --theme) COMPREPLY=($(compgen -W "dark light" -- "$cur")); return ;;
        --execution-mode) COMPREPLY=($(compgen -W "local ssh api" -- "$cur")); return ;;
        --network-template-type) COMPREPLY=($(compgen -W "simple advanced" -- "$cur")); return ;;
    esac
    if [[ "$cur" == -* ]]; then
        # ponytail: flags scraped from --help once per shell; re-source to refresh after upgrades
        [ -z "${_PMXWIZ_FLAGS:-}" ] && _PMXWIZ_FLAGS=$("${COMP_WORDS[0]}" --help 2>/dev/null \
            | grep -oE -- '(^|[ ,])--?[a-zA-Z][a-zA-Z0-9-]*' | tr -d ' ,' | sort -u)
        COMPREPLY=($(compgen -W "${_PMXWIZ_FLAGS:-}" -- "$cur"))
    fi
}
complete -F _pmx_wizard pmx-wizard.sh ./pmx-wizard.sh pmx-wizard

#!/bin/bash

# ui.sh — wizard widgets: whiptail, dialog, gum or plain bash.
# Precedence: --tui flag / PMXWIZ_UI env > saved choice (main menu → Wizard UI, stored in
# $PMXWIZ_UI_PREF_FILE) > auto. Values: gum|dialog|whiptail|plain|auto; auto (the first-run default) = whiptail → dialog → gum → plain.
# PMXWIZ_UI_STDIN=1 reads from stdin instead of /dev/tty (for automated tests).

PMXWIZ_UI_PREF_FILE="${PMXWIZ_UI_PREF_FILE:-$HOME/.pmx-wizard/ui}"

# Themes for whiptail/dialog: dark (default) or light. Precedence: --theme / PMXWIZ_THEME > saved
# choice ($PMXWIZ_THEME_PREF_FILE, main menu → Wizard UI) > dark. The tools' stock blue palette is
# unreadable on many terminals. A user's own NEWT_COLORS / DIALOGRC / ~/.dialogrc always wins.
PMXWIZ_THEME_PREF_FILE="${PMXWIZ_THEME_PREF_FILE:-${PMXWIZ_UI_PREF_FILE%/*}/ui-theme}"

_UI_NEWT_DARK='root=lightgray,black border=lightgray,black window=lightgray,black shadow=black,black
title=brightcyan,black textbox=lightgray,black roottext=lightgray,black helpline=lightgray,black
label=lightgray,black button=black,cyan actbutton=black,brightcyan compactbutton=lightgray,black
listbox=lightgray,black actlistbox=black,cyan sellistbox=brightcyan,black actsellistbox=black,brightcyan
checkbox=lightgray,black actcheckbox=black,cyan entry=white,black disentry=gray,black
emptyscale=,gray fullscale=,cyan'

_UI_NEWT_LIGHT='root=black,lightgray border=black,lightgray window=black,lightgray shadow=gray,gray
title=black,lightgray textbox=black,lightgray roottext=black,lightgray helpline=black,lightgray
label=black,lightgray button=black,cyan actbutton=white,black compactbutton=black,lightgray
listbox=black,lightgray actlistbox=white,black sellistbox=red,lightgray actsellistbox=white,black
checkbox=black,lightgray actcheckbox=white,black entry=black,white disentry=gray,lightgray
emptyscale=,gray fullscale=,cyan'

# dialog only reads a theme file (DIALOGRC); both palettes are written to ~/.pmx-wizard/dialogrc-<theme>.
_UI_DIALOGRC_DARK='use_shadow = OFF
use_colors = ON
screen_color = (WHITE,BLACK,ON)
shadow_color = (BLACK,BLACK,OFF)
dialog_color = (WHITE,BLACK,ON)
title_color = (CYAN,BLACK,ON)
border_color = (WHITE,BLACK,ON)
border2_color = (WHITE,BLACK,ON)
button_active_color = (BLACK,CYAN,ON)
button_inactive_color = (WHITE,BLACK,ON)
button_key_active_color = (BLACK,CYAN,ON)
button_key_inactive_color = (CYAN,BLACK,ON)
button_label_active_color = (BLACK,CYAN,ON)
button_label_inactive_color = (WHITE,BLACK,ON)
inputbox_color = (WHITE,BLACK,ON)
inputbox_border_color = (WHITE,BLACK,ON)
inputbox_border2_color = (WHITE,BLACK,ON)
searchbox_color = (WHITE,BLACK,ON)
searchbox_title_color = (CYAN,BLACK,ON)
searchbox_border_color = (WHITE,BLACK,ON)
searchbox_border2_color = (WHITE,BLACK,ON)
position_indicator_color = (CYAN,BLACK,ON)
menubox_color = (WHITE,BLACK,ON)
menubox_border_color = (WHITE,BLACK,ON)
menubox_border2_color = (WHITE,BLACK,ON)
item_color = (WHITE,BLACK,ON)
item_selected_color = (BLACK,CYAN,ON)
tag_color = (CYAN,BLACK,ON)
tag_selected_color = (BLACK,CYAN,ON)
tag_key_color = (CYAN,BLACK,ON)
tag_key_selected_color = (BLACK,CYAN,ON)
check_color = (WHITE,BLACK,ON)
check_selected_color = (BLACK,CYAN,ON)
uarrow_color = (CYAN,BLACK,ON)
darrow_color = (CYAN,BLACK,ON)
itemhelp_color = (WHITE,BLACK,ON)
form_active_text_color = (BLACK,CYAN,ON)
form_text_color = (WHITE,BLACK,ON)
form_item_readonly_color = (CYAN,BLACK,ON)
gauge_color = (CYAN,BLACK,ON)'

_ui_theme() {   # prints dark|light
    local t="${PMXWIZ_THEME:-}"
    [ -z "$t" ] && [ -r "$PMXWIZ_THEME_PREF_FILE" ] && read -r t < "$PMXWIZ_THEME_PREF_FILE"
    case "$t" in light) echo light ;; *) echo dark ;; esac
}

ui_save_theme() {   # $1 = dark|light
    mkdir -p "${PMXWIZ_THEME_PREF_FILE%/*}" && printf '%s\n' "$1" > "$PMXWIZ_THEME_PREF_FILE"
}

# Light (matches whiptail light): black on light grey; selection/active button bright white on black;
# inactive buttons black on cyan; hotkeys red; no blue at all
# (many terminals render ANSI blue light, unreadable on grey).
_UI_DIALOGRC_LIGHT='use_shadow = OFF
use_colors = ON
screen_color = (BLACK,WHITE,OFF)
shadow_color = (BLACK,BLACK,OFF)
dialog_color = (BLACK,WHITE,OFF)
title_color = (BLACK,WHITE,OFF)
border_color = (BLACK,WHITE,OFF)
border2_color = (BLACK,WHITE,OFF)
button_active_color = (WHITE,BLACK,ON)
button_inactive_color = (BLACK,CYAN,OFF)
button_key_active_color = (WHITE,BLACK,ON)
button_key_inactive_color = (RED,CYAN,OFF)
button_label_active_color = (WHITE,BLACK,ON)
button_label_inactive_color = (BLACK,CYAN,OFF)
inputbox_color = (BLACK,WHITE,OFF)
inputbox_border_color = (BLACK,WHITE,OFF)
inputbox_border2_color = (BLACK,WHITE,OFF)
searchbox_color = (BLACK,WHITE,OFF)
searchbox_title_color = (BLACK,WHITE,OFF)
searchbox_border_color = (BLACK,WHITE,OFF)
searchbox_border2_color = (BLACK,WHITE,OFF)
position_indicator_color = (BLACK,WHITE,OFF)
menubox_color = (BLACK,WHITE,OFF)
menubox_border_color = (BLACK,WHITE,OFF)
menubox_border2_color = (BLACK,WHITE,OFF)
item_color = (BLACK,WHITE,OFF)
item_selected_color = (WHITE,BLACK,ON)
tag_color = (BLACK,WHITE,OFF)
tag_selected_color = (WHITE,BLACK,ON)
tag_key_color = (RED,WHITE,OFF)
tag_key_selected_color = (WHITE,BLACK,ON)
check_color = (BLACK,WHITE,OFF)
check_selected_color = (WHITE,BLACK,ON)
uarrow_color = (BLACK,WHITE,OFF)
darrow_color = (BLACK,WHITE,OFF)
itemhelp_color = (BLACK,WHITE,OFF)
form_active_text_color = (WHITE,BLACK,ON)
form_text_color = (BLACK,WHITE,OFF)
form_item_readonly_color = (BLACK,WHITE,OFF)
gauge_color = (BLACK,CYAN,OFF)'


_ui_apply_theme() {   # export NEWT_COLORS / DIALOGRC for the active backend + theme
    local theme dir f
    theme=$(_ui_theme)
    dir="${PMXWIZ_THEME_PREF_FILE%/*}"
    if [ "$UI_BACKEND" = whiptail ]; then
        case "${NEWT_COLORS:-}" in ""|"$_UI_NEWT_DARK"|"$_UI_NEWT_LIGHT") ;; *) return 0 ;; esac   # user's own
        if [ "$theme" = light ]; then export NEWT_COLORS="$_UI_NEWT_LIGHT"; else export NEWT_COLORS="$_UI_NEWT_DARK"; fi
    elif [ "$UI_BACKEND" = dialog ]; then
        case "${DIALOGRC:-}" in ""|"$dir"/dialogrc-dark|"$dir"/dialogrc-light) ;; *) return 0 ;; esac
        [ -z "${DIALOGRC:-}" ] && [ -e "$HOME/.dialogrc" ] && return 0
        f="$dir/dialogrc-$theme"
        # Rewritten every run (our file, not the user's) so palette fixes reach existing installs.
        mkdir -p "$dir" 2>/dev/null || return 0
        { if [ "$theme" = light ]; then printf '%s' "$_UI_DIALOGRC_LIGHT"; else printf '%s' "$_UI_DIALOGRC_DARK"; fi; printf '\n'; } > "$f" 2>/dev/null || return 0
        export DIALOGRC="$f"
    fi
}

ui_saved_backend() {   # prints the saved choice, or nothing
    local v=""
    [ -r "$PMXWIZ_UI_PREF_FILE" ] && read -r v < "$PMXWIZ_UI_PREF_FILE"
    printf '%s' "$v"
}

ui_save_backend() {    # $1 = gum|dialog|whiptail|plain|auto
    mkdir -p "$(dirname "$PMXWIZ_UI_PREF_FILE")" && printf '%s\n' "$1" > "$PMXWIZ_UI_PREF_FILE"
}

_ui_detect() {
    local want="${PMXWIZ_UI:-$(ui_saved_backend)}" b chain
    want="${want:-auto}"
    case "$want" in gum|dialog|whiptail|plain|auto) ;; *) echo "pmx-wizard: unknown PMXWIZ_UI '$want', using auto" >&2; want=auto ;; esac
    UI_BACKEND=plain
    case "$want" in
        plain) UI_GUM=false; return 0 ;;
        auto) chain="whiptail dialog gum" ;;       # first-run default: whiptail
        gum) chain="gum dialog whiptail" ;;        # forced gum degrades through the TUIs
        *) chain=$want ;;                          # forced dialog/whiptail: that one or plain
    esac
    for b in $chain; do command -v "$b" >/dev/null 2>&1 && { UI_BACKEND=$b; break; }; done
    if [ "$want" != auto ] && [ "$UI_BACKEND" != "$want" ]; then
        echo "pmx-wizard: '$want' not found, using $UI_BACKEND" >&2
    fi
    UI_GUM=false; [ "$UI_BACKEND" = gum ] && UI_GUM=true   # compat alias, delete once nothing reads it
}
_ui_detect

_ui_read_fd() {
    if [ "${PMXWIZ_UI_STDIN:-}" = "1" ]; then
        echo 0
    elif [ -r /dev/tty ]; then
        echo "/dev/tty"
    else
        echo 0
    fi
}

_ui_tty_out() {
    if [ "${PMXWIZ_UI_STDIN:-}" != "1" ] && [ -r /dev/tty ]; then
        echo "/dev/tty"
    else
        echo "/dev/stderr"
    fi
}

# Runs dialog/whiptail; result → caller's stdout, UI → terminal. rc: 0 OK, 1 cancel/no, 255 ESC.
_ui_tui() {
    _ui_apply_theme
    if [ "$(_ui_read_fd)" = "/dev/tty" ]; then
        "$UI_BACKEND" --clear --output-fd 3 "$@" 3>&1 1>/dev/tty 2>/dev/tty </dev/tty
    else
        "$UI_BACKEND" --clear --output-fd 3 "$@" 3>&1 1>&2
    fi
}

_ui_gauge_to_tui() {   # our protocol on stdin → dialog/whiptail's on stdout
    local pct=0 line
    while IFS= read -r line; do
        if [[ "$line" =~ ^#[[:space:]]*(.*)$ ]]; then
            printf 'XXX\n%s\n%s\nXXX\n' "$pct" "${BASH_REMATCH[1]}"
        elif [[ "$line" =~ ^[0-9]+$ ]]; then
            pct=$line; printf '%s\n' "$pct"
        fi
    done
}

_ui_clear() {
    if [ "${PMXWIZ_UI_STDIN:-}" != "1" ] && [ -t 2 ]; then
        clear -x >&2
    fi
}

_ui_accent_color() {
    local combined="$1 $2"
    case "$combined" in
        *Error*|*error*|*❌*|*Failed*|*failed*) echo "196" ;;
        *Warning*|*warning*|*⚠*) echo "214" ;;
        *Success*|*success*|*✅*) echo "42" ;;
        *) echo "39" ;;
    esac
}

ui_title() {
    local title="$1"
    local formatted
    formatted=$(printf '%b' "$title")
    if [ "$UI_BACKEND" = gum ]; then
        gum style --bold --foreground 39 -- "$formatted" >&2
    else
        printf '\n=== %s ===\n' "$formatted" >&2
    fi
}

ui_msg() {
    local title="$1"
    local text="$2"
    local f_title f_text tty_src color
    f_title=$(printf '%b' "$title")
    f_text=$(printf '%b' "$text")
    tty_src=$(_ui_read_fd)
    color=$(_ui_accent_color "$f_title" "$f_text")

    _ui_clear
    if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
        gum style --border rounded --padding "0 1" --border-foreground "$color" -- "$(printf '%s\n\n%s' "$f_title" "$f_text")" >&2
    elif [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        _ui_tui --title "$f_title" --msgbox "$f_text" 0 0 >/dev/null
        return 0
    else
        printf '\n=== %s ===\n%s\n' "$f_title" "$f_text" >&2
    fi

    if [ "$tty_src" = "/dev/tty" ]; then
        read -r -n 1 -s -p "Press any key to continue..." </dev/tty >&2
        printf '\n' >/dev/tty
    else
        read -r -n 1 -s -p "Press any key to continue..." >&2 || true
        printf '\n' >&2
    fi
    return 0
}

ui_confirm() {
    local default_no=false
    local yes_label="Yes"
    local no_label="No"

    while [ $# -gt 0 ]; do
        case "$1" in
            --default-no) default_no=true; shift ;;
            --yes) yes_label="$2"; shift 2 ;;
            --no) no_label="$2"; shift 2 ;;
            *) break ;;
        esac
    done

    local title="$1"
    local text="$2"
    local f_title f_text tty_src
    f_title=$(printf '%b' "$title")
    f_text=$(printf '%b' "$text")
    tty_src=$(_ui_read_fd)

    _ui_clear
    if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
        local args=(--affirmative "$yes_label" --negative "$no_label" --prompt.foreground 39 --selected.background 39)
        [ "$default_no" = true ] && args+=(--default=false)
        if [ "$tty_src" = "/dev/tty" ]; then
            gum confirm "${args[@]}" -- "$(printf '%s\n\n%s' "$f_title" "$f_text")" </dev/tty
        else
            gum confirm "${args[@]}" -- "$(printf '%s\n\n%s' "$f_title" "$f_text")"
        fi
        return $?
    elif [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        local yl=--yes-label nl=--no-label
        [ "$UI_BACKEND" = whiptail ] && { yl=--yes-button; nl=--no-button; }
        local args=(--title "$f_title" "$yl" "$yes_label" "$nl" "$no_label")
        [ "$default_no" = true ] && args+=(--defaultno)
        _ui_tui "${args[@]}" --yesno "$f_text" 0 0 >/dev/null
        return $?
    fi

    printf '\n=== %s ===\n%s\n' "$f_title" "$f_text" >&2
    local prompt="[Y/n]"
    [ "$default_no" = true ] && prompt="[y/N]"
    local ans=""
    if [ "$tty_src" = "/dev/tty" ]; then
        read -r -p "$yes_label/$no_label $prompt: " ans </dev/tty || return 1
    else
        read -r -p "$yes_label/$no_label $prompt: " ans || return 1
    fi

    case "$ans" in
        [Yy]|[Yy][Ee][Ss]) return 0 ;;
        [Nn]|[Nn][Oo]) return 1 ;;
        "")
            [ "$default_no" = true ] && return 1 || return 0
            ;;
        *) return 1 ;;
    esac
}

ui_input() {
    local title="$1"
    local text="$2"
    local init="${3:-}"
    local f_title f_text tty_src val=""
    f_title=$(printf '%b' "$title")
    f_text=$(printf '%b' "$text")
    tty_src=$(_ui_read_fd)

    _ui_clear
    if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
        local args=(--char-limit 0 --header "$(printf '%s\n%s' "$f_title" "$f_text")" --header.foreground 39 --prompt.foreground 39 --cursor.foreground 39)
        [ -n "$init" ] && args+=(--value "$init")
        if [ "$tty_src" = "/dev/tty" ]; then
            val=$(gum input "${args[@]}" </dev/tty) || return $?
        else
            val=$(gum input "${args[@]}") || return $?
        fi
        printf '%s\n' "$val"
        return 0
    elif [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        val=$(_ui_tui --title "$f_title" --inputbox "$f_text" 0 0 "$init") || return $?
        printf '%s\n' "$val"
        return 0
    fi

    printf '\n=== %s ===\n%s\n' "$f_title" "$f_text" >&2
    if [ "$tty_src" = "/dev/tty" ]; then
        read -e -i "$init" -r -p "> " val </dev/tty || return 1
    else
        read -r -p "> " val || return 1
        [ -z "$val" ] && [ -n "$init" ] && val="$init"
    fi
    printf '%s\n' "$val"
    return 0
}

ui_password() {
    local title="$1"
    local text="$2"
    local f_title f_text tty_src val=""
    f_title=$(printf '%b' "$title")
    f_text=$(printf '%b' "$text")
    tty_src=$(_ui_read_fd)

    if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
        if [ "$tty_src" = "/dev/tty" ]; then
            val=$(gum input --password --char-limit 0 --header "$(printf '%s\n%s' "$f_title" "$f_text")" </dev/tty) || return $?
        else
            val=$(gum input --password --char-limit 0 --header "$(printf '%s\n%s' "$f_title" "$f_text")") || return $?
        fi
        printf '%s\n' "$val"
        return 0
    elif [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        local pwargs=(--title "$f_title")
        [ "$UI_BACKEND" = dialog ] && pwargs+=(--insecure)   # whiptail rejects --insecure
        val=$(_ui_tui "${pwargs[@]}" --passwordbox "$f_text" 0 0) || return $?
        printf '%s\n' "$val"
        return 0
    fi

    printf '\n=== %s ===\n%s\n' "$f_title" "$f_text" >&2
    if [ "$tty_src" = "/dev/tty" ]; then
        read -r -s -p "> " val </dev/tty || return 1
        printf '\n' >/dev/tty
    else
        read -r -s -p "> " val || return 1
        printf '\n' >&2
    fi
    printf '%s\n' "$val"
    return 0
}

ui_menu() {
    local default_tag=""
    if [ "${1:-}" = "--default" ]; then
        default_tag="$2"
        shift 2
    fi

    local title="$1"
    local text="$2"
    shift 2

    local tags=() items=() labels=()
    while [ $# -ge 2 ]; do
        # ponytail: options must come first; a stray --flag here would reach gum as a bogus flag and exit non-zero
        case "$1" in --*) echo "ui_menu: option '$1' must precede title" >&2; return 2 ;; esac
        tags+=("$1")
        items+=("$2")
        labels+=("$1  $2")
        shift 2
    done

    [ ${#tags[@]} -eq 0 ] && return 1

    local f_title f_text tty_src
    f_title=$(printf '%b' "$title")
    f_text=$(printf '%b' "$text")
    tty_src=$(_ui_read_fd)

    if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
        local default_label="" i
        if [ -n "$default_tag" ]; then
            for i in "${!tags[@]}"; do
                if [ "${tags[$i]}" = "$default_tag" ]; then
                    default_label="${labels[$i]}"
                    break
                fi
            done
        fi
        local args=(--header "$(printf '%s\n%s' "$f_title" "$f_text")")
        [ -n "$default_label" ] && args+=(--selected "$default_label")
        local chosen=""
        if [ "$tty_src" = "/dev/tty" ]; then
            chosen=$(gum choose "${args[@]}" "${labels[@]}" </dev/tty) || return $?
        else
            chosen=$(gum choose "${args[@]}" "${labels[@]}") || return $?
        fi
        for i in "${!labels[@]}"; do
            if [ "${labels[$i]}" = "$chosen" ]; then
                printf '%s\n' "${tags[$i]}"
                return 0
            fi
        done
        return 1
    elif [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        local pairs=() i
        for i in "${!tags[@]}"; do
            pairs+=("${tags[$i]}" "${items[$i]}")
        done
        local args=(--title "$f_title")
        [ -n "$default_tag" ] && args+=(--default-item "$default_tag")
        local chosen=""
        # List height = item count: dialog's auto (0) can show a single row of a short menu;
        # an oversized height is clipped to the screen by both dialog and whiptail.
        chosen=$(_ui_tui "${args[@]}" --menu "$f_text" 0 0 $(( ${#pairs[@]} / 2 )) "${pairs[@]}") || return $?
        printf '%s\n' "$chosen"
        return 0
    fi

    printf '\n=== %s ===\n%s\n' "$f_title" "$f_text" >&2
    local i default_idx=""
    for i in "${!labels[@]}"; do
        printf '  %d) %s\n' "$((i + 1))" "${labels[$i]}" >&2
        if [ -n "$default_tag" ] && [ "${tags[$i]}" = "$default_tag" ]; then
            default_idx=$((i + 1))
        fi
    done

    local prompt="Select [1-${#labels[@]}]"
    [ -n "$default_idx" ] && prompt="$prompt (default $default_idx)"
    prompt="$prompt (or q to cancel): "

    local choice=""
    while true; do
        if [ "$tty_src" = "/dev/tty" ]; then
            read -r -p "$prompt" choice </dev/tty || return 1
        else
            read -r -p "$prompt" choice || return 1
        fi

        [ -z "$choice" ] && [ -n "$default_idx" ] && choice="$default_idx"
        case "$choice" in
            [Qq]) return 1 ;;
        esac
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#labels[@]}" ]; then
            printf '%s\n' "${tags[$((choice - 1))]}"
            return 0
        fi
        printf 'Invalid selection. Enter 1-%d or q to cancel.\n' "${#labels[@]}" >&2
    done
}

ui_pager() {
    local title="$1"
    local file="$2"
    if [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        if [ -t 1 ] || [ -r /dev/tty ]; then
            local tmp rc
            tmp=$(mktemp)
            cat "$file" >"$tmp"
            if [ "$UI_BACKEND" = whiptail ]; then
                # Enter doesn't close whiptail's textbox (focus starts on the text), hence the title hint
                _ui_tui --title "$title  (Tab+Enter or Esc to close)" --scrolltext --ok-button Close --textbox "$tmp" 0 0 >/dev/null
                rc=0   # Esc → 255 is a normal close
            else
                _ui_tui --title "$title" --exit-label Close --textbox "$tmp" 0 0 >/dev/null
                rc=$?
            fi
            rm -f "$tmp"
            return $rc
        else
            cat "$file"
        fi
    else
        ui_title "$title"
        if [ "$UI_BACKEND" = gum ]; then
            gum pager < "$file"
        elif [ -t 1 ]; then
            "${PAGER:-less}" "$file"
        else
            cat "$file"
        fi
    fi
}

ui_file() {
    local title="$1"
    local start_dir="${2:-.}"
    local f_title tty_src val=""
    f_title=$(printf '%b' "$title")
    tty_src=$(_ui_read_fd)

    if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
        printf '%s\n' "$f_title" >&2
        if [ "$tty_src" = "/dev/tty" ]; then
            val=$(gum file "$start_dir" </dev/tty) || return $?
        else
            val=$(gum file "$start_dir") || return $?
        fi
        printf '%s\n' "$val"
        return 0
    elif [ "$UI_BACKEND" = dialog ]; then
        val=$(_ui_tui --title "$f_title" --fselect "$start_dir" 0 0) || return $?
        printf '%s\n' "$val"
        return 0
    fi

    printf '\n=== %s ===\n' "$f_title" >&2
    if [ "$tty_src" = "/dev/tty" ]; then
        read -e -i "$start_dir" -r -p "Path: " val </dev/tty || return 1
    else
        read -r -p "Path: " val || return 1
        [ -z "$val" ] && val="$start_dir"
    fi
    printf '%s\n' "$val"
    return 0
}

ui_gauge() {
    local title="${1:-}"
    if [ "$UI_BACKEND" = dialog ] || [ "$UI_BACKEND" = whiptail ]; then
        local f_title=""
        [ -n "$title" ] && f_title=$(printf '%b' "$title")
        _ui_gauge_to_tui | "$UI_BACKEND" --clear --title "${f_title:-Progress}" --gauge "" 0 0 0 >"$(_ui_tty_out)"
        return 0
    fi

    if [ -n "$title" ]; then
        local f_title
        f_title=$(printf '%b' "$title")
        ui_title "$f_title"
    fi

    local pct=0 msg="" line=""
    while IFS= read -r line; do
        if [[ "$line" =~ ^#[[:space:]]*(.*)$ ]]; then
            msg="${BASH_REMATCH[1]}"
            if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
                gum style --foreground 245 -- "[$pct%] $msg" >&2
            else
                printf '[%3d%%] %s\n' "$pct" "$msg" >&2
            fi
        elif [[ "$line" =~ ^[0-9]+$ ]]; then
            pct="$line"
            if [ -n "$msg" ]; then
                if [ "${color:-}" != "196" ]; then _ui_clear; fi
    if [ "$UI_BACKEND" = gum ]; then
                    gum style --foreground 245 -- "[$pct%] $msg" >&2
                else
                    printf '[%3d%%] %s\n' "$pct" "$msg" >&2
                fi
            fi
        fi
    done
    return 0
}

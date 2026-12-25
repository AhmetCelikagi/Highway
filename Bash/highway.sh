# Highway: Bash Script

# shellcheck shell=bash

_HIGHWAY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_HIGHWAY_FILE="$_HIGHWAY_DIR/../shortcuts.txt"

_HW_KEYS=()
_HW_VALS=()
_HW_IDX=-1

_highway_trim() {
    local s=$1
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

_highway_load() {
    _HW_KEYS=()
    _HW_VALS=()

    [[ -f $_HIGHWAY_FILE ]] || : > "$_HIGHWAY_FILE"

    local line key value
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        line=${line#$'\xef\xbb\xbf'}

        [[ $line =~ ^[[:space:]]*'#' ]] && continue
        [[ $line != *=* ]] && continue
        key=${line%%=*}
        value=${line#*=}
        _HW_KEYS+=("$(_highway_trim "$key")")
        _HW_VALS+=("$(_highway_trim "$value")")
    done < "$_HIGHWAY_FILE"
}

_highway_find() {
    local name=${1,,} i
    for i in "${!_HW_KEYS[@]}"; do
        if [[ ${_HW_KEYS[i],,} == "$name" ]]; then
            _HW_IDX=$i
            return 0
        fi
    done
    return 1
}

_highway_resolve() {
    local p
    p=$(_highway_trim "$1")
    [[ -z $p ]] && return 1

    if [[ $p =~ ^[A-Za-z]:[\\/] || $p == \\\\* ]] && command -v wslpath >/dev/null 2>&1; then
        p=$(wslpath -u "$p")
    fi

    [[ -d $p ]] || return 1
    (cd -- "$p" 2>/dev/null && pwd)
}

_highway_valid_name() {
    local name=$1 allow=$2

    if [[ -z ${name//[[:space:]]/} ]]; then
        echo "Name of the new shortcut cannot be empty!" >&2
        return 1
    fi
    if [[ $name =~ [=#[:space:]] || $name == -* ]]; then
        echo "Name of the new shortcut cannot contain ('=', ' ', '#') or start with '-' !" >&2
        return 1
    fi
    if [[ $allow != allow ]] && _highway_find "$name"; then
        echo "Given name already exists in the shortcut list!" >&2
        return 1
    fi
    return 0
}

_highway_is_empty() {
    if (( ${#_HW_KEYS[@]} == 0 )); then
        echo "No shortcuts in the list."
        return 0
    fi
    return 1
}

_highway_rewrite() {
    local action=$1 name=${2,,} arg=$3
    local tmp="$_HIGHWAY_FILE.tmp"
    local line key value matched found=1

    : > "$tmp" || return 1

    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        line=${line#$'\xef\xbb\xbf'}

        if [[ $line =~ ^[[:space:]]*'#' || $line != *=* ]]; then
            printf '%s\n' "$line" >> "$tmp"
            continue
        fi

        key=$(_highway_trim "${line%%=*}")
        value=$(_highway_trim "${line#*=}")

        matched=0
        if [[ $action == clear || ${key,,} == "$name" ]]; then
            matched=1
        fi

        if (( matched == 0 )); then
            printf '%s\n' "$line" >> "$tmp"
            continue
        fi

        found=0
        case $action in
            delete|clear) ;;
            rename)  printf '%s=%s\n' "$arg" "$value" >> "$tmp" ;;
            setpath) printf '%s=%s\n' "$key" "$arg"   >> "$tmp" ;;
        esac
    done < "$_HIGHWAY_FILE"

    if (( found == 0 )); then
        mv -f -- "$tmp" "$_HIGHWAY_FILE"
    else
        rm -f -- "$tmp"
    fi
    return $found
}

_highway_sibling() {
    local direction=$1 parent base d i n target
    local current=-1
    local -a sibs=()

    if [[ $PWD == / ]]; then
        echo "Already at root folder; no parent directory found!" >&2
        return 1
    fi

    base=${PWD##*/}
    parent=${PWD%/*}

    if [[ $base == .* ]]; then
        echo "Current folder is hidden. -nf, -pf feature does not support hidden folders." >&2
        return 1
    fi

    for d in "$parent"/*/; do
        [[ -d $d ]] || continue
        sibs+=("${d%/}")
    done

    n=${#sibs[@]}
    if (( n <= 1 )); then
        echo "No other sibling directories found!" >&2
        printf '%s\n' "$PWD"
        return 0
    fi

    for i in "${!sibs[@]}"; do
        if [[ ${sibs[i]} == "$PWD" ]]; then
            current=$i
            break
        fi
    done

    if (( current == -1 )); then
        echo "Current folder could not be found in parent listing." >&2
        return 1
    fi

    target=$(( ((current + direction) % n + n) % n ))
    printf '%s\n' "${sibs[target]}"
}

_highway_open() {
    local folder=$1 new_tab=$2 win

    if [[ ! -d $folder ]]; then
        echo "Folder not found: $folder!" >&2
        return 1
    fi

    if (( new_tab )); then
        if ! command -v wt.exe >/dev/null 2>&1; then
            echo "Windows Terminal (wt.exe) is required for opening shortcuts in new tab!" >&2
            return 1
        fi
        win=$folder
        if command -v wslpath >/dev/null 2>&1; then
            win=$(wslpath -w "$folder")
        fi
        win=${win//;/\\;}
        wt.exe -w 0 new-tab -d "$win"
    else
        cd -- "$folder"
    fi
}

_highway_help() {
    cat <<'EOF'
highway - folder shortcut manager

USAGE
    highway <name>                     Jump to the shortcut's folder
    highway -n <name>                  Open the shortcut in a new terminal tab
    highway -v                         Show version information
    highway -w                         Show the current folder's name(s) in the shortcut list
    highway -l                         List all shortcuts
    highway -l -o                      List all shortcuts alphabetically
    highway -a <name> [path]           Add a shortcut (no path = current folder)
    highway -d <name>                  Delete a shortcut
    highway -p                         Find and remove invalid shortcuts
    highway -ra                        Delete ALL shortcuts (asks for confirmation)
    highway -ep <name> <newpath>       Change the path of a shortcut
    highway -en <name> <newname>       Rename an existing shortcut
    highway -h                         Show this help
    highway -nf [count]                Jump to the next sibling folder (or [count] forward)
    highway -pf [count]                Jump to the previous sibling folder (or [count] back)
    highway -n -nf [count]             Open the next sibling folder in a new terminal tab
    highway -n -pf [count]             Open the previous sibling folder in a new terminal tab

SWITCHES AND ALIASES
    -l   -list                         List shortcuts
    -v   -version                      Show version information
    -w   -where                        Show the current folder's shortcut name(s)
    -o   -order, -sort                 Sort the listed shortcuts alphabetically
    -n   -new_tab                      Open in a new Windows Terminal tab
    -a   -add, -append                 Add a shortcut
    -d   -r, -delete, -remove          Delete a shortcut
    -p   -prune                        Prune invalid shortcuts from the list
    -ra  -clear                        Clear the whole list
    -ep  -edit_path                    Edit the path of a shortcut
    -en  -edit_name                    Edit the name of a shortcut
    -h   -help                         Show this help
    -nf  -next_folder                  Go to the next sibling folder
    -pf  -previous_folder              Go to the previous sibling folder

NAME RULES
    Names cannot be empty, cannot contain spaces, '=' or '#',
    cannot start with '-', and must be unique (case-insensitive).

NOTES
    Paths are saved as full paths. Shortcuts are stored in shortcuts.txt
    next to the script; lines starting with # are comments.
    -nf and -pf wrap around: going past the last sibling folder returns
    to the first one, and the reverse.
EOF
}

_highway_version() {
    cat <<'EOF'
Name: Highway
Version: 1.3.7
Last Updated: 2026-11-30
Developer: Alafrano
EOF
}

_highway_where() {
    _highway_is_empty && return 0

    local i names=""
    for i in "${!_HW_VALS[@]}"; do
        if [[ $(_highway_resolve "${_HW_VALS[i]}") == "$PWD" ]]; then
            names+="${names:+, }${_HW_KEYS[i]}"
        fi
    done

    if [[ -n $names ]]; then
        echo "This directory is saved as '$names' in the shortcut list."
    else
        echo "This directory is not saved in shortcut list."
    fi
}

_highway_list() {
    local order=$1 i
    _highway_is_empty && return 0

    local -a idx=("${!_HW_KEYS[@]}")

    if (( order )); then
        mapfile -t idx < <(
            for i in "${!_HW_KEYS[@]}"; do
                printf '%s\t%s\n' "${_HW_KEYS[i]}" "$i"
            done | sort -f | cut -f2
        )
    fi

    for i in "${idx[@]}"; do
        printf '%-15s %s\n' "${_HW_KEYS[i]}" "${_HW_VALS[i]}"
    done
}

_highway_prune() {
    _highway_is_empty && return 0

    local i choice key
    local -a invalid=()

    for i in "${!_HW_KEYS[@]}"; do
        if ! _highway_resolve "${_HW_VALS[i]}" >/dev/null; then
            invalid+=("${_HW_KEYS[i]}")
            echo "Invalid shortcut '${_HW_KEYS[i]}' -> '${_HW_VALS[i]}'"
        fi
    done

    if (( ${#invalid[@]} == 0 )); then
        echo "No invalid shortcuts found."
        return 0
    fi

    read -r -p "Choose action Prune All [A] | Cancel [X]: " choice
    if [[ ${choice^^} != A ]]; then
        echo "Pruning canceled."
        return 0
    fi

    local removed=0
    for key in "${invalid[@]}"; do
        _highway_rewrite delete "$key" && removed=$((removed + 1))
    done
    echo "Pruned $removed invalid shortcut(s) successfully."
}

_highway_add() {
    local name=$1 path=$2 resolved

    _highway_valid_name "$name" || return 1

    [[ -z $path ]] && path=$PWD

    if ! resolved=$(_highway_resolve "$path"); then
        echo "Folder not found: $path" >&2
        return 1
    fi

    if [[ -s $_HIGHWAY_FILE && -n $(tail -c1 "$_HIGHWAY_FILE") ]]; then
        printf '\n' >> "$_HIGHWAY_FILE"
    fi

    printf '%s=%s\n' "$name" "$(_highway_to_windows "$resolved")" >> "$_HIGHWAY_FILE"
    echo "New shortcut named $name added to shortcut list successfully."
}

_highway_delete() {
    local name=$1
    if [[ -z ${name//[[:space:]]/} ]]; then
        echo "Deleting requires name entry!" >&2
        return 1
    fi
    if ! _highway_rewrite delete "$name"; then
        echo "No shortcut with given name found!" >&2
        return 1
    fi
    echo "Shortcut named $name removed from shortcut list successfully."
}

_highway_clear() {
    _highway_is_empty && return 0
    local answer
    read -r -p "This action will clear all of the shortcut list. Are you sure? (y/n) " answer
    if [[ ${answer,,} != y && ${answer,,} != yes ]]; then
        echo "Clearing canceled."
        return 0
    fi
    _highway_rewrite clear
    echo "Shortcut list cleared."
}

_highway_edit_name() {
    local name=$1 new=$2 allow=""

    if [[ $name == "$new" ]]; then
        echo "New name is identical to the current name!" >&2
        return 1
    fi

    [[ ${name,,} == "${new,,}" ]] && allow=allow
    _highway_valid_name "$new" "$allow" || return 1

    if ! _highway_rewrite rename "$name" "$new"; then
        echo "No shortcut with given name found!" >&2
        return 1
    fi
    echo "Renamed shortcut $name to $new successfully."
}

_highway_edit_path() {
    local name=$1 path=$2 resolved

    if ! resolved=$(_highway_resolve "$path"); then
        echo "Folder not found: $path" >&2
        return 1
    fi
    if ! _highway_rewrite setpath "$name" "$(_highway_to_windows "$resolved")"; then
        echo "No shortcut with given name found!" >&2
        return 1
    fi
    echo "Path of shortcut named $name changed to $resolved successfully."
}

_highway_move() {
    local sign=$1 count=$2 new_tab=$3 step=1 target

    if [[ -n $count ]]; then
        if [[ ! $count =~ ^[0-9]+$ ]] || (( 10#$count < 1 )); then
            echo "Invalid step count: '$count'. Must be a positive integer!" >&2
            return 1
        fi
        step=$(( 10#$count ))
    fi

    target=$(_highway_sibling $(( sign * step ))) || return 1
    _highway_open "$target" "$new_tab"
}

_highway_goto() {
    local name=$1 new_tab=$2
    if [[ -z ${name//[[:space:]]/} ]]; then
        echo "Shortcut name cannot be empty. Run 'highway -h' for usage." >&2
        return 1
    fi
    if ! _highway_find "$name"; then
        echo "No shortcut named \"$name\". Run 'highway -h' for usage." >&2
        return 1
    fi

    local target
    if ! target=$(_highway_resolve "${_HW_VALS[_HW_IDX]}"); then
        echo "Folder not found: ${_HW_VALS[_HW_IDX]}" >&2
        return 1
    fi
    _highway_open "$target" "$new_tab"
}

_highway_to_windows() {
    if command -v wslpath >/dev/null 2>&1; then
        wslpath -w "$1"
    else
        printf '%s\n' "$1"
    fi
}

highway() {
    local mode="" newmode="" new_tab=0 order=0 arg
    local -a pos=()

    while (( $# )); do
        arg=${1,,}
        newmode=""

        case $arg in
            -n|-new_tab)             new_tab=1 ;;
            -o|-order|-sort)         order=1 ;;

            -h|-help)                newmode=help ;;
            -v|-version)             newmode=version ;;
            -w|-where)               newmode=where ;;
            -l|-list)                newmode=list ;;
            -p|-prune)               newmode=prune ;;
            -a|-add|-append)         newmode=add ;;
            -d|-r|-delete|-remove)   newmode=delete ;;
            -ra|-clear)              newmode=clear ;;
            -en|-edit_name)          newmode=editname ;;
            -ep|-edit_path)          newmode=editpath ;;
            -nf|-next_folder)        newmode=next ;;
            -pf|-previous_folder)    newmode=prev ;;

            -*)  echo "Unknown option: $1. Run 'highway -h' for usage." >&2
                 return 1 ;;
            *)   pos+=("$1") ;;
        esac

        if [[ -n $newmode ]]; then
            if [[ -n $mode ]]; then
                echo "Only one action can be used at a time. Run 'highway -h' for usage." >&2
                return 1
            fi
            mode=$newmode
        fi
        shift
    done

    case ${mode:-open} in
        open|next|prev) ;;
        *) if (( new_tab )); then
               echo "-n can only be used when opening a folder." >&2
               return 1
           fi ;;
    esac
    if (( order )) && [[ $mode != list ]]; then
        echo "-o can only be used together with -l." >&2
        return 1
    fi

    _highway_load

    case ${mode:-open} in
        help)     _highway_help ;;
        version)  _highway_version ;;
        where)    _highway_where ;;
        list)     _highway_list "$order" ;;
        prune)    _highway_prune ;;
        add)      _highway_add "${pos[0]}" "${pos[1]}" ;;
        delete)   _highway_delete "${pos[0]}" ;;
        clear)    _highway_clear ;;
        editname) [[ -n ${pos[0]} && -n ${pos[1]} ]] \
                      || { echo "Usage: highway -en <name> <newname>" >&2; return 1; }
                  _highway_edit_name "${pos[0]}" "${pos[1]}" ;;
        editpath) [[ -n ${pos[0]} && -n ${pos[1]} ]] \
                      || { echo "Usage: highway -ep <name> <newpath>" >&2; return 1; }
                  _highway_edit_path "${pos[0]}" "${pos[1]}" ;;
        next)     _highway_move 1  "${pos[0]}" "$new_tab" ;;
        prev)     _highway_move -1 "${pos[0]}" "$new_tab" ;;
        open)     _highway_goto "${pos[0]}" "$new_tab" ;;
    esac
}

_highway_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]}
    local i w npos=0 action=""

    for (( i = 1; i < COMP_CWORD; i++ )); do
        w=${COMP_WORDS[i],,}
        case $w in
            -a|-add|-append)       action=add ;;
            -ep|-edit_path)        action=editpath ;;
            -en|-edit_name)        action=editname ;;
            -nf|-pf|-next_folder|-previous_folder|-l|-list|-v|-version|\
            -h|-help|-w|-where|-p|-prune|-ra|-clear)
                                   action=none ;;
            -*)                    ;;
            *)                     npos=$((npos + 1)) ;;
        esac
    done

    COMPREPLY=()

    if [[ $cur == -* ]]; then
        mapfile -t COMPREPLY < <(compgen -W "-n -v -w -l -o -a -d -p -ra -ep -en -h -nf -pf" -- "$cur")
        return 0
    fi

    case $action in
        none) return 0 ;;
        add)  if (( npos >= 1 )); then
                  mapfile -t COMPREPLY < <(compgen -d -- "$cur")
              fi
              return 0 ;;
        editpath)
              if (( npos >= 1 )); then
                  mapfile -t COMPREPLY < <(compgen -d -- "$cur")
                  return 0
              fi ;;
        editname)
              (( npos >= 1 )) && return 0 ;;
    esac

    if (( npos == 0 )); then
        _highway_load
        mapfile -t COMPREPLY < <(compgen -W "${_HW_KEYS[*]}" -- "$cur")
    fi
}

complete -F _highway_complete highway
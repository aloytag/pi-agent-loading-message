#!/bin/sh
set -eu

start_marker='# >>> pi-agent-loading-message >>>'
end_marker='# <<< pi-agent-loading-message <<<'
bash_block=$(cat <<'BASH_BLOCK'
# >>> pi-agent-loading-message >>>
pi() {
    printf '%s\n' 'Loading Pi Agent...' >&2
    command pi "$@"
}
# <<< pi-agent-loading-message <<<
BASH_BLOCK
)
fish_block=$(cat <<'FISH_BLOCK'
# >>> pi-agent-loading-message >>>
function pi --description 'Start Pi Agent with a startup notice'
    printf '%s\n' 'Loading Pi Agent...' >&2
    command pi $argv
end
# <<< pi-agent-loading-message <<<
FISH_BLOCK
)

if [ "$(uname -s)" != Linux ]; then
    printf '%s\n' 'This script supports Linux only.' >&2
    exit 1
fi
if [ -z "${HOME:-}" ]; then
    printf '%s\n' 'HOME must be set to install or uninstall the Pi startup message.' >&2
    exit 1
fi

while :; do
    printf '%s' 'Choose an action: [i]nstall or [u]ninstall? '
    if ! IFS= read -r answer; then
        printf '\n%s\n' 'No action selected; nothing was changed.' >&2
        exit 1
    fi
    answer=$(printf '%s' "$answer" | tr '[:upper:]' '[:lower:]')
    case "$answer" in
        i|install) action=install; break ;;
        u|uninstall) action=uninstall; break ;;
        *) printf '%s\n' 'Please enter install (i) or uninstall (u).' ;;
    esac
done

transform_config() {
    file=$1
    block=$2

    if [ -L "$file" ]; then
        printf 'Refusing to replace symbolic-link configuration: %s\n' "$file" >&2
        return 1
    fi
    if [ ! -e "$file" ]; then
        if [ "$action" = uninstall ]; then
            return 0
        fi
        parent=${file%/*}
        mkdir -p "$parent"
        : > "$file"
    fi

    tmp_file=$(mktemp "${file}.pi-agent-loading-message.XXXXXX")
    if ! awk -v start="$start_marker" -v end="$end_marker" \
        -v action="$action" -v block="$block" '
        {
            if ($0 == start) {
                if (inside || found) bad = 1
                found = 1
                inside = 1
                if (action == "install") print
                next
            }
            if ($0 == end) {
                if (!inside) bad = 1
                inside = 0
                if (action == "install") print
                next
            }
            if (inside) {
                if (action == "install") print
                next
            }
            print
        }
        END {
            if (inside || bad) exit 2
            if (action == "install" && !found) {
                count = split(block, lines, "\n")
                for (i = 1; i <= count; i++) print lines[i]
            }
        }
    ' "$file" > "$tmp_file"; then
        rm -f "$tmp_file"
        printf 'Invalid or incomplete installation markers in %s; no changes were made.\n' "$file" >&2
        return 1
    fi

    if cmp -s "$file" "$tmp_file"; then
        rm -f "$tmp_file"
        return 0
    fi
    if ! chmod --reference="$file" "$tmp_file"; then
        rm -f "$tmp_file"
        printf 'Could not preserve permissions for %s; no changes were made.\n' "$file" >&2
        return 1
    fi
    if ! mv "$tmp_file" "$file"; then
        rm -f "$tmp_file"
        printf 'Could not update %s.\n' "$file" >&2
        return 1
    fi
}

bash_config=$HOME/.bashrc
if [ "$action" = install ]; then
    transform_config "$bash_config" "$bash_block"
    printf 'Updated %s.\n' "$bash_config"
else
    transform_config "$bash_config" "$bash_block"
    printf 'Removed the message from %s if it was installed.\n' "$bash_config"
fi

fish_config=${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish
if [ "$action" = install ]; then
    if command -v fish >/dev/null 2>&1; then
        transform_config "$fish_config" "$fish_block"
        printf 'Updated %s.\n' "$fish_config"
    else
        printf '%s\n' 'Fish was not found; only the Bash configuration was updated.'
    fi
else
    transform_config "$fish_config" "$fish_block"
    printf 'Removed the message from %s if it was installed.\n' "$fish_config"
fi

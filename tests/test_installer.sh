#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
installer=$project_dir/pi-agent-loading-message.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

export HOME=$tmp/home
export XDG_CONFIG_HOME=$tmp/config
mkdir -p "$HOME" "$XDG_CONFIG_HOME/fish"
printf '# keep bash config\n' > "$HOME/.bashrc"
printf '# keep fish config\n' > "$XDG_CONFIG_HOME/fish/config.fish"
cp "$HOME/.bashrc" "$tmp/bash.before"
cp "$XDG_CONFIG_HOME/fish/config.fish" "$tmp/fish.before"

run_installer() {
    action=$1
    shell_name=$2
    if [ "$shell_name" = fish ]; then
        printf '%s\n' "$action" | fish -c '"$argv[1]"' "$installer"
    else
        printf '%s\n' "$action" | bash -c '"$1"' bash "$installer"
    fi
}

marker_count() {
    grep -Fxc "$2" "$1" || true
}

run_installer install bash > "$tmp/install.out"
grep -Fq 'Choose an action' "$tmp/install.out"
grep -Fq 'Loading Pi Agent...' "$HOME/.bashrc"
test "$(marker_count "$HOME/.bashrc" '# >>> pi-agent-loading-message >>>')" -eq 1

if command -v fish >/dev/null 2>&1; then
    grep -Fq 'Loading Pi Agent...' "$XDG_CONFIG_HOME/fish/config.fish"
    test "$(marker_count "$XDG_CONFIG_HOME/fish/config.fish" '# >>> pi-agent-loading-message >>>')" -eq 1
    fish -n "$XDG_CONFIG_HOME/fish/config.fish"
else
    cmp "$tmp/fish.before" "$XDG_CONFIG_HOME/fish/config.fish"
fi

if command -v fish >/dev/null 2>&1; then
    run_installer i fish > "$tmp/reinstall.out"
else
    run_installer i bash > "$tmp/reinstall.out"
fi
test "$(marker_count "$HOME/.bashrc" '# >>> pi-agent-loading-message >>>')" -eq 1

run_installer uninstall bash > "$tmp/uninstall.out"
grep -Fq 'Choose an action' "$tmp/uninstall.out"
cmp "$tmp/bash.before" "$HOME/.bashrc"
cmp "$tmp/fish.before" "$XDG_CONFIG_HOME/fish/config.fish"
run_installer u bash > /dev/null
cmp "$tmp/bash.before" "$HOME/.bashrc"

# Verify Fish is optional by hiding it while keeping the script's utilities available.
no_fish_bin=$tmp/no-fish-bin
mkdir -p "$no_fish_bin"
for utility in awk cat chmod cmp mkdir mktemp mv rm tr uname; do
    ln -s "$(command -v "$utility")" "$no_fish_bin/$utility"
done
export HOME=$tmp/no-fish-home
export XDG_CONFIG_HOME=$tmp/no-fish-config
mkdir -p "$HOME"
printf '# keep bash config\n' > "$HOME/.bashrc"
printf 'install\n' | PATH="$no_fish_bin" /bin/bash -c 'PATH=$1; "$2"' bash "$no_fish_bin" "$installer" > "$tmp/no-fish.out"
grep -Fq 'Fish was not found' "$tmp/no-fish.out"
test ! -e "$XDG_CONFIG_HOME/fish/config.fish"
grep -Fq 'Loading Pi Agent...' "$HOME/.bashrc"

# Refuse a damaged marker block without changing the existing configuration.
export HOME=$tmp/damaged-home
export XDG_CONFIG_HOME=$tmp/damaged-config
mkdir -p "$HOME"
printf '# >>> pi-agent-loading-message >>>\n' > "$HOME/.bashrc"
cp "$HOME/.bashrc" "$tmp/damaged.before"
if run_installer install bash > "$tmp/damaged.out" 2> "$tmp/damaged.err"; then
    printf '%s\n' 'Expected malformed markers to be rejected.' >&2
    exit 1
fi
cmp "$tmp/damaged.before" "$HOME/.bashrc"
grep -Fq 'Invalid or incomplete installation markers' "$tmp/damaged.err"

# Refuse symlinked configuration files without touching their targets.
export HOME=$tmp/symlink-home
export XDG_CONFIG_HOME=$tmp/symlink-config
mkdir -p "$HOME"
printf '# keep target\n' > "$tmp/bash-target"
cp "$tmp/bash-target" "$tmp/target.before"
ln -s "$tmp/bash-target" "$HOME/.bashrc"
if run_installer install bash > "$tmp/symlink.out" 2> "$tmp/symlink.err"; then
    printf '%s\n' 'Expected symbolic-link configuration to be rejected.' >&2
    exit 1
fi
test -L "$HOME/.bashrc"
cmp "$tmp/target.before" "$tmp/bash-target"
grep -Fq 'Refusing to replace symbolic-link configuration' "$tmp/symlink.err"

printf 'PASS: install, idempotency, uninstall, optional Fish, malformed markers, symlink safety, and config preservation\n'

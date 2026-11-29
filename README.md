# Pi Agent startup message

In some cases, if you add many extensios or MCP servers to Pi Agent, you need to wait for a few seconds to load.
This Linux-only project adds the message `Loading Pi Agent...` immediately before the `pi` command starts. It supports Bash and Fish: Bash is required, while Fish is optional and is configured automatically when installed.

## Quick start

Run the installer from either Bash or Fish:

```sh
./pi-agent-loading-message.sh
```

When prompted, enter `install` (or `i`) to add the message, or `uninstall` (or `u`) to remove it. Open a new shell after installing, or reload the relevant startup file in the current shell.

## What it changes

- Bash: adds a marked function to `~/.bashrc`.
- Fish, when `fish` is found on `PATH`: adds a marked function to `${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish`.
- Uninstall removes only the block managed by this project. Repeating install or uninstall is safe. The script refuses malformed marker blocks rather than risk changing unrelated configuration.

## Requirements

- Linux with Bash and a POSIX-compatible `/bin/sh`.
- Standard Linux utilities: `awk`, `cat`, `chmod`, `cmp`, `mkdir`, `mktemp`, `mv`, `rm`, `tr`, and `uname`.
- Fish is optional. The script detects it automatically and skips Fish configuration when it is not installed.

## Tests

Run the installer tests with:

```sh
./tests/test_installer.sh
```

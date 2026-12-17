# dotlocal

A lightweight Zsh utility for managing relative symbolic links from personal or third-party project directories into your `~/.local` hierarchy.



## Features

- **Data-driven presets:** Automatically detects and links executables, Zsh completions, man pages (`man1`–`man8`), `.desktop` entries, `systemd` user units, fonts, GNU Info manuals, and shared libraries.
- **Relative symlinks:** Creates clean, portable relative symlinks (`../../Projects/...`) using pure Zsh path math with zero external subprocesses.
- **Safe uninstallation:** Removes only symlinks that resolve back to your project's source files, cleans up broken symlinks, and leaves unrelated files untouched.
- **Project-wide audit & cleanup:** Recursively scan `~/.local` to `list` or `purge` all symlinks belonging to a project—including broken links left behind after renaming or deleting source files.
- **Caller-aware execution:** When invoked from a project's `.install` or `.uninstall` script, `dotlocal` automatically detects and changes to the calling script's directory.
- **Cross-platform:** Works on both Linux and macOS using standard Zsh builtins and POSIX `ps`.



## Requirements

- **Zsh** (5.0 or newer)
- `~/.local/bin` in your `$PATH`
- `~/.local/share/zsh/site-functions` in your `$fpath` (for Zsh tab completion)



## Installation

Clone or copy the repository and run its `.install` script:

```zsh
git clone https://github.com/heckman/dotlocal.git
./dotlocal/.install
```

To enable tab completion immediately, rebuild Zsh's completion cache:

```zsh
rm -f ~/.zcompdump* && exec zsh
```

### Shell Configuration

Ensure your `~/.zshrc` includes your `~/.local` paths:

```zsh
export PATH="$HOME/.local/bin:$PATH"
fpath=(~/.local/share/zsh/site-functions $fpath)
autoload -Uz compinit && compinit
```



## Usage

```text
dotlocal [options] <command> -a | -p <preset...> | <target> <files...>```

### Commands

| Command         | Description                                              |
| --------------- | -------------------------------------------------------- |
| **`install`**   | Create relative symlinks in `~/.local` for matched files |
| **`uninstall`** | Remove symlinks pointing to this project's source files  |
| **`list`**  | Recursively list all symlinks in `~/.local` pointing to this project |
| **`purge`** | Recursively remove all symlinks in `~/.local` pointing to this project |


### Options

| Flag                     | Description                       |
| ------------------------ | --------------------------------- |
| **`-C`, `--dir <path>`** | Run as if started in `<path>`     |
| **`-a`, `--all`**        | Process all presets               |
| **`-p`, `--presets`**    | Treat positional arguments as preset names |
| **`-h`, `--help`**       | Show help message and exit        |
| **`-v`, `--version`**    | Show version information and exit |

### ### Presets (use with `-p` / `--presets`)

| Preset                    | Target Directory                    | Matched Project Paths                                        |
| ------------------------- | ----------------------------------- | ------------------------------------------------------------ |
| **`all`**                 | All targets below                   | Scans every preset                                           |
| **`bin`, `scripts`** | `~/.local/bin` | Executables in `bin/` (or `./` if no `bin/` directory exists, excluding `_*`) |
| **`completions`**         | `~/.local/share/zsh/site-functions` | `_*` in `./`, `completions/`, `site-functions/`, or `share/zsh/site-functions/` |
| **`man`, `man1`..`man8`** | `~/.local/share/man/man<1-8>`       | `*.<1-8>` in `./`, `man/`, or `man/man<1-8>/`                |
| **`desktop`**             | `~/.local/share/applications`       | `*.desktop` in `./`, `desktop/`, or `applications/`          |
| **`systemd`**             | `~/.local/share/systemd/user`       | `*.{service,timer,socket,path}` in `./`, `systemd/`, or `units/` |
| **`fonts`**               | `~/.local/share/fonts`              | `*.{ttf,otf}` in `./` or `fonts/`                            |
| **`info`**                | `~/.local/share/info`               | `*.info` in `./` or `info/`                                  |
| **`lib`**                 | `~/.local/lib`                      | `*.{so,dylib}` in `./`, or any file in `lib/`                |



## Examples

### Direct CLI Usage

```zsh
# Install all matching project files from the current directory
dotlocal install --all

# Install specific presets
dotlocal install --presets bin completions man

# Install from another directory without cd'ing first
dotlocal -C ~/projects/mytool install --all

# Install specific files into a custom directory
dotlocal install ~/.local/share/mytool config.toml theme.json

# Uninstall everything linked from the current project
dotlocal uninstall --all

# List all symlinks in ~/.local pointing to the current project
dotlocal list

# Remove all symlinks in ~/.local pointing to the current project (including broken links)
dotlocal purge

```

### Inside a Project `.install` Script

Because `dotlocal` automatically resolves the calling script's directory, project setup scripts stay minimal. An executable installation file in your project's root can often be as simple as this:

```zsh
#!/usr/bin/env zsh
dotlocal install all
```



## License

MIT

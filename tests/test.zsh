#!/usr/bin/env zsh
set -euo pipefail

readonly DOTLOCAL=${0:A:h:h}/dotlocal
readonly TMP_HOME=$(mktemp -d)
trap "rm -rf $TMP_HOME" EXIT

export HOME=$TMP_HOME
mkdir -p "$HOME/.local"

integer passed=0 failed=0

assert() {
	local desc=$1
	shift
	if { "$@" } {
		print -r -- "  PASS: $desc"
		(( ++passed ))
	} else {
		print -u2 -r -- "  FAIL: $desc"
		(( ++failed ))
	}
}

# Create a mock project with files across all presets (including spaces in filenames)
proj=$HOME/projects/demo
mkdir -p "$proj/bin" "$proj/completions" "$proj/man/man5" "$proj/systemd" \
         "$proj/desktop" "$proj/fonts" "$proj/info" "$proj/lib"
print -r -- '#!/bin/sh' > "$proj/bin/demo-tool"
print -r -- '#!/bin/sh' > "$proj/bin/my spaced tool"
print -r -- '#!/bin/sh' > "$proj/build.sh"
chmod +x "$proj/bin/demo-tool" "$proj/bin/my spaced tool" "$proj/build.sh"
print -r -- 'not executable' > "$proj/README.md"
print -r -- '#compdef demo-tool' > "$proj/completions/_demo-tool"
print -r -- '.TH DEMO 1' > "$proj/demo-tool.1"
print -r -- '.TH DEMO 5' > "$proj/man/man5/demo.5"
print -r -- '[Unit]' > "$proj/systemd/demo.service"
print -r -- '[Desktop Entry]' > "$proj/desktop/demo.desktop"
print -r -- 'fontdata' > "$proj/fonts/DemoFont.otf"
print -r -- 'infodata' > "$proj/info/demo.info"
print -r -- 'libdata' > "$proj/lib/libdemo.so"
print -r -- 'custom' > "$proj/custom.conf"

# 1. Test `install -a` via -C
"$DOTLOCAL" -C "$proj" install -a >/dev/null
assert "links executable into ~/.local/bin"              test -L "$HOME/.local/bin/demo-tool"
assert "links executable with spaces in name"            test -L "$HOME/.local/bin/my spaced tool"
assert "ignores non-executable README.md"                test ! -e "$HOME/.local/bin/README.md"
assert "ignores top-level executable when bin/ exists"   test ! -e "$HOME/.local/bin/build.sh"
assert "links completion into site-functions"            test -L "$HOME/.local/share/zsh/site-functions/_demo-tool"
assert "links man1 page"                                 test -L "$HOME/.local/share/man/man1/demo-tool.1"
assert "links nested man5 page"                          test -L "$HOME/.local/share/man/man5/demo.5"
assert "links systemd unit"                              test -L "$HOME/.local/share/systemd/user/demo.service"
assert "links desktop entry"                             test -L "$HOME/.local/share/applications/demo.desktop"
assert "links font file"                                 test -L "$HOME/.local/share/fonts/DemoFont.otf"
assert "links info manual"                               test -L "$HOME/.local/share/info/demo.info"
assert "links shared library"                            test -L "$HOME/.local/lib/libdemo.so"
assert "uses relative symlink target"                    test "$(readlink "$HOME/.local/bin/demo-tool")" = "../../projects/demo/bin/demo-tool"

# 2. Test multiple presets with `-p`
"$DOTLOCAL" -C "$proj" uninstall -p bin completions >/dev/null
assert "uninstall -p removes bin symlinks"               test ! -L "$HOME/.local/bin/demo-tool"
assert "uninstall -p removes completion symlinks"        test ! -L "$HOME/.local/share/zsh/site-functions/_demo-tool"
assert "uninstall -p leaves unmentioned presets intact"  test -L "$HOME/.local/share/man/man1/demo-tool.1"

"$DOTLOCAL" -C "$proj" install -p bin completions >/dev/null
assert "install -p restores bin symlinks"                test -L "$HOME/.local/bin/demo-tool"
assert "install -p restores completion symlinks"         test -L "$HOME/.local/share/zsh/site-functions/_demo-tool"

"$DOTLOCAL" -C "$proj" uninstall --preset bin >/dev/null
assert "uninstall --preset alias removes bin symlinks"   test ! -L "$HOME/.local/bin/demo-tool"

"$DOTLOCAL" -C "$proj" install --presets bin >/dev/null
assert "install --preset alias restores bin symlinks"    test -L "$HOME/.local/bin/demo-tool"

# 3. Test custom target directory and explicit file arguments
"$DOTLOCAL" -C "$proj" install "$HOME/.local/share/demo" custom.conf >/dev/null
assert "installs explicit file to custom target"         test -L "$HOME/.local/share/demo/custom.conf"

"$DOTLOCAL" -C "$proj" uninstall "$HOME/.local/share/demo" custom.conf >/dev/null
assert "uninstalls explicit file from custom target"     test ! -L "$HOME/.local/share/demo/custom.conf"

# 4. Test `uninstall` safety (foreign symlinks, explicit broken symlinks)
rm "$HOME/.local/bin/demo-tool"
ln -s /bin/sh "$HOME/.local/bin/demo-tool"
"$DOTLOCAL" -C "$proj" uninstall -p bin >/dev/null
assert "uninstall ignores symlink pointing elsewhere"      test "$(readlink "$HOME/.local/bin/demo-tool")" = "/bin/sh"
assert "uninstall removes matching project symlink"      test ! -L "$HOME/.local/bin/my spaced tool"

rm "$proj/info/demo.info"
"$DOTLOCAL" -C "$proj" uninstall "$HOME/.local/share/info" demo.info >/dev/null
assert "uninstall cleans up explicit broken symlink"     test ! -L "$HOME/.local/share/info/demo.info"

# 5. Test install collision safety
rm "$HOME/.local/bin/demo-tool"
print -r -- 'real file' > "$HOME/.local/bin/demo-tool"
"$DOTLOCAL" -C "$proj" install -p bin >/dev/null
assert "install refuses to overwrite regular file"       test ! -L "$HOME/.local/bin/demo-tool"

# 6. Test `list` and `purge`
ln -s /bin/sh "$HOME/.local/bin/foreign-tool"
rm "$proj/man/man5/demo.5"
list_out=$("$DOTLOCAL" -C "$proj" list)
assert "list detects broken symlink"                     grep -Fq "(broken)" <<< "$list_out"

"$DOTLOCAL" -C "$proj" purge >/dev/null
assert "purge removes valid project symlinks"            test ! -L "$HOME/.local/share/man/man1/demo-tool.1"
assert "purge removes broken project symlinks"           test ! -L "$HOME/.local/share/man/man5/demo.5"
assert "purge leaves unrelated files untouched"          test -f "$HOME/.local/bin/demo-tool"
assert "purge leaves foreign symlinks untouched"         test -L "$HOME/.local/bin/foreign-tool"

# 7. Test caller-script directory detection and --all flag
cat > "$proj/.install" <<-EOF
	#!/usr/bin/env zsh
	$DOTLOCAL install --all
EOF
chmod +x "$proj/.install"
rm "$HOME/.local/bin/demo-tool"
(cd /tmp && "$proj/.install" >/dev/null)
assert "detects calling script directory from /tmp"      test -L "$HOME/.local/bin/demo-tool"

# 8. Test flat project layout (no bin/ directory -> installs top-level executables)
flat_proj=$HOME/projects/flat
mkdir -p "$flat_proj"
print -r -- '#!/bin/sh' > "$flat_proj/flat-tool"
chmod +x "$flat_proj/flat-tool"
print -r -- 'not executable' > "$flat_proj/NOTES.txt"

"$DOTLOCAL" -C "$flat_proj" install -p bin >/dev/null
assert "installs top-level executable when no bin/ exists" test -L "$HOME/.local/bin/flat-tool"
assert "ignores non-executable in flat project"            test ! -e "$HOME/.local/bin/NOTES.txt"

# 9. Test error handling on missing flags/unknown presets
assert "errors when preset is passed without -p"         test ! "$("$DOTLOCAL" -C "$proj" install bin 2>/dev/null)"
assert "errors on unknown preset"                        test ! "$("$DOTLOCAL" -C "$proj" install -p bogus 2>/dev/null)"

# 10. Test --help and --version flags
assert "--version outputs version string"                grep -Fq "dotlocal " <<< "$("$DOTLOCAL" --version)"
assert "--help outputs usage information"                grep -Fq "Usage: dotlocal" <<< "$("$DOTLOCAL" --help)"

print -- "\nResults: $passed passed, $failed failed"
(( ! failed ))

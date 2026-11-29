#!/bin/sh
# Installs the prebuilt Adiga framework from this bundle on macOS.
#
# Run it from the unzipped bundle folder:
#   sh install.sh [prefix]
#
# It copies the bundle to ~/.adiga (or the prefix you give), sets ADIGA_HOME, and adds its bin folder to PATH in your shell
# profiles (~/.zshrc, and ~/.bash_profile when it exists). Open a new terminal afterwards.
#
# Apps need the Swift 6.4.2 toolchain. The script checks for it and tells you where to get it, but does not install it.

set -eu

bundle="$(cd "$(dirname "$0")" && pwd)"
prefix="${1:-$HOME/.adiga}"

say() {
    printf '[install] %s\n' "$1"
}

# 1. The folder must be an Adiga bundle.
for item in bin/adiga framework/adiga.json framework/lib framework/modules docs; do
    if [ ! -e "$bundle/$item" ]; then
        echo "[install] this folder is not an Adiga bundle: $item is missing. Run the script from the unzipped bundle." >&2
        exit 1
    fi
done
say "bundle: $bundle"
say "installing to $prefix"

# 2. Check for the Swift toolchain.
if command -v swift >/dev/null 2>&1; then
    say "Swift found: $(swift --version 2>&1 | head -n 1)"
else
    say "warning: Swift is not installed. Apps built with Adiga need the Swift 6.4.2 toolchain: https://www.swift.org/install/macos/"
fi

# 3. Copy the bundle. The Adiga folders are replaced; other files in the prefix are left alone.
mkdir -p "$prefix"
for name in bin framework docs; do
    rm -rf "$prefix/$name"
    cp -R "$bundle/$name" "$prefix/$name"
done
for file in README.md LICENSE NOTICE THIRD_PARTY_LICENSES.md VERSION.txt; do
    if [ -f "$bundle/$file" ]; then
        cp "$bundle/$file" "$prefix/$file"
    fi
done
chmod +x "$prefix/bin/adiga"
say "copied bin, framework, docs and the licences"

# 4. Shell profiles: ADIGA_HOME and the bin folder on PATH, between markers so a reinstall replaces the block.
start="# >>> adiga >>>"
end="# <<< adiga <<<"
block="$start
export ADIGA_HOME=\"$prefix\"
export PATH=\"\$ADIGA_HOME/bin:\$PATH\"
$end"

update_profile() {
    profile="$1"
    touch "$profile"
    if grep -qF "$start" "$profile"; then
        # Remove the old block, then append the new one.
        awk -v s="$start" -v e="$end" '$0==s{skip=1} !skip{print} $0==e{skip=0}' "$profile" > "$profile.adiga-tmp"
        mv "$profile.adiga-tmp" "$profile"
        say "replaced the Adiga block in $profile"
    else
        say "added the Adiga block to $profile"
    fi
    printf '\n%s\n' "$block" >> "$profile"
}

update_profile "$HOME/.zshrc"
if [ -f "$HOME/.bash_profile" ]; then
    update_profile "$HOME/.bash_profile"
fi

# 5. Check the command.
"$prefix/bin/adiga" help >/dev/null
say "installed. Open a new terminal, then run: adiga create MyApp"

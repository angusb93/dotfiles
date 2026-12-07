# Read by every zsh, including the non-interactive shells agents run commands
# in, which never read .zshrc.

# npm's default global prefix is Node's own directory, which is the read-only Nix
# store, so `npm i -g` (and CLIs that update themselves with it) failed with
# EACCES. Point it at a directory we own, and put its bin on PATH so globally
# installed CLIs resolve everywhere. .zshrc lists the bin again because macOS
# path_helper reorders PATH in login shells.
export NPM_CONFIG_PREFIX="$HOME/.local/share/npm-global"
export PATH="$NPM_CONFIG_PREFIX/bin:$PATH"

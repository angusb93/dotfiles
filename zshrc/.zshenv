# Read by every zsh, including the non-interactive shells agents run commands
# in, which never read .zshrc.

# npm's default global prefix is Node's own directory, which is the read-only Nix
# store, so `npm i -g` (and CLIs that update themselves with it) failed with
# EACCES. Point it at a directory we own, and put its bin on PATH so globally
# installed CLIs resolve everywhere. .zshrc lists the bin again because macOS
# path_helper reorders PATH in login shells.
export NPM_CONFIG_PREFIX="$HOME/.local/share/npm-global"
export PATH="$NPM_CONFIG_PREFIX/bin:$PATH"

# Nix-built programs find the CA bundle through NIX_SSL_CERT_FILE, which is a
# Nix-only name. A tool that starts another program with a trimmed environment
# keeps the standard names and drops that one, and the child then fails every
# TLS connection with UNABLE_TO_GET_ISSUER_CERT_LOCALLY. Give Node-based
# programs the same bundle under the name they all keep.
if [[ -z "${NODE_EXTRA_CA_CERTS:-}" && -r "${NIX_SSL_CERT_FILE:-/etc/ssl/certs/ca-certificates.crt}" ]]; then
  export NODE_EXTRA_CA_CERTS="${NIX_SSL_CERT_FILE:-/etc/ssl/certs/ca-certificates.crt}"
fi

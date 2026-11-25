# Keeps developer package caches from growing without bound.
#
# None of these caches evict anything on their own: pnpm, npm, Yarn, Bun and
# the Go module cache keep every version they ever fetched, npx keeps one
# install per package it ever ran, and the Playwright MCP writes a browser
# profile per workspace (so per worktree) that nothing removes. On this Mac
# they reached ~55 GB.
#
# Two kinds of rule, picked per cache by what its own tooling supports:
#
# - Selective tools run every week, because they only remove what nothing
#   uses: `pnpm store prune` (pnpm >= 12.16 only, see below) and
#   `mise cache prune`, plus age-based removal of npx installs, Playwright
#   MCP profiles and node-gyp headers. Unused mise runtimes are only reported.
# - All-or-nothing clears (npm, Yarn, Bun, the Go module cache, and pnpm 10's
#   store, whose prune never got the fix) run only when that cache is over
#   its budget, so a normal week never costs a re-download.
#
# The whole run is skipped while a package install or build is running.
#
# Left alone on purpose: the Go build cache (go deletes unused entries itself),
# Playwright's browser builds (Playwright deletes revisions no installed
# Playwright needs), and Chrome and Spotify (both cap their own caches).
#
# Run it by hand with `prune-dev-caches`; `DRY_RUN=1 prune-dev-caches` only
# reports what it would do. The weekly run logs to
# ~/Library/Logs/prune-dev-caches.log.
{ config, pkgs, ... }:
let
  home = "/Users/${config.system.primaryUser}";

  pruneDevCaches = pkgs.writeShellApplication {
    name = "prune-dev-caches";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.findutils
      pkgs.gawk
      pkgs.go
      pkgs.mise
      pkgs.nodejs
      pkgs.yarn
    ];
    text = ''
      # Budgets in GB for caches that can only be cleared whole.
      NPM_BUDGET_GB=5
      YARN_BUDGET_GB=5
      BUN_BUDGET_GB=5
      GOMOD_BUDGET_GB=5
      PNPM_BUDGET_GB=10
      # Age in days after which unused per-item entries go.
      NPX_MAX_AGE_DAYS=30
      PLAYWRIGHT_PROFILE_MAX_AGE_DAYS=30
      NODE_GYP_MAX_AGE_DAYS=90

      DRY_RUN="''${DRY_RUN:-}"

      log() { printf '%s %s\n' "$(date '+%F %T')" "$*"; }

      run() {
        if [[ -n $DRY_RUN ]]; then
          log "  would run: $*"
        else
          log "  running: $*"
          "$@"
        fi
      }

      size_gb() {
        if [[ -e $1 ]]; then
          du -sk "$1" 2>/dev/null | awk '{ printf "%d", $1 / 1048576 }'
        else
          echo 0
        fi
      }

      # True if any running process has this path in its command line: an
      # npx or bunx server running from the cache, or a browser using a
      # profile directory.
      in_use() { /usr/bin/pgrep -f -- "$1" >/dev/null 2>&1; }

      version_ge() { [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" == "$2" ]]; }

      # Removes entries directly under $1 whose newest file is older than $2
      # days and that no running process is using.
      prune_stale_children() {
        local parent=$1 max_age=$2 entry
        [[ -d $parent ]] || return 0
        for entry in "$parent"/*; do
          [[ -d $entry ]] || continue
          if in_use "$entry"; then
            log "  keep (in use): $entry"
            continue
          fi
          if [[ -n "$(find "$entry" -type f -mtime "-$max_age" -print -quit 2>/dev/null)" ]]; then
            continue
          fi
          run rm -rf -- "$entry"
        done
      }

      # pnpm keeps one store per layout version; pnpm 12 uses v11 and the
      # pnpm 10 projects still use v10. Before pnpm 12.16.0 the prune judged
      # a file unused by its hard-link count, and on APFS every cloned file
      # has one link, so it deleted nearly the whole store and the next
      # install downloaded it all again (pnpm/pnpm#17327). nixpkgs still
      # ships 12.9.0, so pnpm comes from the global mise pin in
      # mise/config.toml, and the prune refuses to run on anything older.
      # pnpm 10 never got the fix, so its store is only pruned when it is
      # over budget.
      prune_pnpm() {
        local v10="${home}/Library/pnpm/store/v10" version
        version="$(mise exec -- pnpm --version)"
        if version_ge "$version" 12.16.0; then
          log "pnpm $version: pruning the v11 store"
          run mise exec -- pnpm store prune
        else
          log "pnpm $version predates the 12.16.0 prune fix: skipping the v11 store (check the pin in mise/config.toml)"
        fi
        if (($(size_gb "$v10") > PNPM_BUDGET_GB)); then
          log "pnpm v10 store over ''${PNPM_BUDGET_GB} GB: pruning with pnpm 10"
          run ${pkgs.pnpm_10}/bin/pnpm store prune
        fi
      }

      # npm's main cache is opaque and never evicts, so it is cleared whole
      # when over budget. npx installs are pruned by age.
      prune_npm() {
        local cache
        cache="$(npm config get cache)"
        if (($(size_gb "$cache/_cacache") > NPM_BUDGET_GB)); then
          log "npm cache over ''${NPM_BUDGET_GB} GB: clearing"
          run npm cache clean --force
        fi
        log "npx installs unused for ''${NPX_MAX_AGE_DAYS} days"
        prune_stale_children "$cache/_npx" "$NPX_MAX_AGE_DAYS"
      }

      prune_yarn() {
        local cache
        cache="$(yarn cache dir)"
        if (($(size_gb "$cache") > YARN_BUDGET_GB)); then
          log "Yarn cache over ''${YARN_BUDGET_GB} GB: clearing"
          run yarn cache clean
        fi
      }

      # `bun pm cache rm` is all-or-nothing and equivalent to removing the
      # directory, which avoids depending on one Bun version. With Bun's
      # global virtual store, projects link into links/ and would break, so
      # that case is skipped.
      prune_bun() {
        local cache="''${BUN_INSTALL_CACHE_DIR:-${home}/.bun/install/cache}"
        [[ -d $cache ]] || return 0
        if [[ -d $cache/links ]]; then
          log "Bun global virtual store in use: leaving its cache alone"
        elif in_use "$cache"; then
          log "Bun cache in use by a running process: skipping"
        elif (($(size_gb "$cache") > BUN_BUDGET_GB)); then
          log "Bun cache over ''${BUN_BUDGET_GB} GB: clearing"
          run rm -rf -- "$cache"
        fi
      }

      prune_go() {
        local cache
        cache="$(go env GOMODCACHE)"
        if (($(size_gb "$cache") > GOMOD_BUDGET_GB)); then
          log "Go module cache over ''${GOMOD_BUDGET_GB} GB: clearing"
          run go clean -modcache
        fi
      }

      # The Playwright MCP keeps a Chrome profile per workspace hash, so one
      # per worktree. Older releases kept them under ms-playwright.
      prune_playwright_profiles() {
        log "Playwright MCP profiles unused for ''${PLAYWRIGHT_PROFILE_MAX_AGE_DAYS} days"
        prune_stale_children "${home}/Library/Caches/ms-playwright-mcp" "$PLAYWRIGHT_PROFILE_MAX_AGE_DAYS"
        local entry
        for entry in "${home}"/Library/Caches/ms-playwright/mcp-*; do
          [[ -d $entry ]] || continue
          in_use "$entry" && continue
          [[ -n "$(find "$entry" -type f -mtime "-$PLAYWRIGHT_PROFILE_MAX_AGE_DAYS" -print -quit 2>/dev/null)" ]] && continue
          run rm -rf -- "$entry"
        done
      }

      # Report only for runtimes: mise prune only knows the configs it has
      # seen, so it would delete a Node version that a project not opened
      # lately still pins. The dry run lists candidates in the log for a
      # manual `mise prune`. mise cache prune only drops stale download
      # metadata, so it runs for real.
      prune_mise() {
        log "mise runtimes no tracked config pins (report only; run 'mise prune' by hand to remove)"
        mise prune --dry-run 2>&1 | grep -E 'is prunable|remove ' || log "  none"
        run mise cache prune
      }

      prune_node_gyp() {
        log "node-gyp headers unused for ''${NODE_GYP_MAX_AGE_DAYS} days"
        prune_stale_children "${home}/Library/Caches/node-gyp" "$NODE_GYP_MAX_AGE_DAYS"
      }

      # Prints the first running process that is installing packages or
      # building, so a catch-up run after a sleep cannot clear a cache out
      # from under it. Long-running servers are deliberately not matched:
      # `npx`/`bunx` (MCP servers run that way all day; the npx and Bun steps
      # skip in-use entries themselves), `pnpm dev`/`run`, and `go run`.
      busy_process() {
        local pattern
        for pattern in \
          '(^|/)npm(-cli\.js)? +(install|i|ci|add|update|up)( |$)' \
          '(^|/)pnpm(\.c?js)? +(install|i|add|update|up|remove|rm|fetch|import|rebuild)( |$)' \
          '(^|/)pnpm(\.c?js)?$' \
          '(^|/)yarn(\.c?js)? +(install|add|upgrade|remove)( |$)' \
          '(^|/)yarn(\.c?js)?$' \
          '(^|/)bun +(install|i|add|update|remove|rm)( |$)' \
          '(^|/)go +(build|install|test|get|mod +download)( |$)'; do
          if /usr/bin/pgrep -lf -- "$pattern" 2>/dev/null | head -n1 | grep .; then
            return 0
          fi
        done
        return 1
      }

      cd "${home}"
      log "prune-dev-caches start''${DRY_RUN:+ (dry run)}"
      if busy="$(busy_process)"; then
        log "install or build in progress, skipping this run: $busy"
        exit 0
      fi
      # One failing cache must not stop the rest.
      failed=0
      prune_pnpm || { log "pnpm step failed"; failed=1; }
      prune_npm || { log "npm step failed"; failed=1; }
      prune_yarn || { log "Yarn step failed"; failed=1; }
      prune_bun || { log "Bun step failed"; failed=1; }
      prune_go || { log "Go step failed"; failed=1; }
      prune_playwright_profiles || { log "Playwright step failed"; failed=1; }
      prune_mise || { log "mise step failed"; failed=1; }
      prune_node_gyp || { log "node-gyp step failed"; failed=1; }
      log "prune-dev-caches done"
      exit "$failed"
    '';
  };
in
{
  # On PATH so it can be run (or dry-run) by hand.
  environment.systemPackages = [ pruneDevCaches ];

  # Sunday 05:00, after the store GC (03:00) and optimise (04:00). launchd
  # runs a missed job at next wake.
  launchd.user.agents.prune-dev-caches.serviceConfig = {
    Label = "prune-dev-caches";
    ProgramArguments = [ "${pruneDevCaches}/bin/prune-dev-caches" ];
    StartCalendarInterval = [
      {
        Weekday = 0;
        Hour = 5;
        Minute = 0;
      }
    ];
    ProcessType = "Background";
    LowPriorityIO = true;
    Nice = 10;
    StandardOutPath = "${home}/Library/Logs/prune-dev-caches.log";
    StandardErrorPath = "${home}/Library/Logs/prune-dev-caches.log";
  };
}

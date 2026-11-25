# Keeps the Nix store from growing without bound.
#
# Without this, every darwin-rebuild leaves its predecessor behind as a retained
# generation, and each generation pins a full closure. 15 months of rebuilds
# grew the store to 328 GB and filled a 1 TB disk while the live closure of the
# last 7 generations was only ~25 GB.
#
# Tuned aggressively on purpose. Generations only buy instant rollback: the
# flake is in git, so any older system can be rebuilt from its commit. A week
# of instant rollback covers "this rebuild broke something"; beyond that a
# generation is just disk.
{
  nix.gc = {
    automatic = true;
    # Sunday 03:00. launchd runs a missed job at next wake, so this still
    # fires on a laptop that sleeps through the window.
    interval = {
      Weekday = 0;
      Hour = 3;
      Minute = 0;
    };
    options = "--delete-older-than 7d";
  };

  # Hard-link identical files between store paths. Rebuilds churn many paths
  # whose contents are byte-identical, so this reclaims space GC cannot: GC only
  # removes whole unreferenced paths. Runs an hour after GC so it only scans
  # what survived.
  nix.optimise = {
    automatic = true;
    interval = {
      Weekday = 0;
      Hour = 4;
      Minute = 0;
    };
  };

  # The backstop the timers cannot provide: when free space falls below
  # min-free during a build, Nix collects garbage inline until max-free is
  # available. Set well above "nearly full" so builds start freeing space long
  # before the disk is in trouble.
  nix.settings = {
    min-free = 50 * 1024 * 1024 * 1024; # 50 GB
    max-free = 150 * 1024 * 1024 * 1024; # 150 GB
  };
}

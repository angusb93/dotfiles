-- Rex config, on trial alongside Ghostty + tmux.
-- Stowed to ~/.config/rex/init.lua on every machine; each Rex server (the Mac
-- app, morty) reads its own copy. Apply with `rex config reload` on that machine.
--
-- Keys mirror tmux/tmux.reset.conf: prefix ctrl+a, then the tmux key.
-- Only actions the Rex docs name are bound so far. The rest of the tmux port
-- waits on `rex -C <mac> actions`, which lists the GUI client's action names.

local prefix = "ctrl+a"

local function bind(key, action, args)
  rex.bind(prefix .. ">" .. key, action, args)
end

-- tmux: bind v split-window -h / bind s split-window -v
bind("v", "pane.split", { direction = "right" })
bind("s", "pane.split", { direction = "down" })

-- tmux: bind ^C new-window
bind("ctrl+c", "window.new")

-- Migrated from Herdr (~/.config/herdr/config.toml), prefix ctrl+a

-- Pass the prefix through to programs that use it themselves
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

rex.bind("ctrl+a>.", "client.settings")
rex.bind("ctrl+a>s", "session.previous")
rex.bind("ctrl+a>shift+s", "session.next")
rex.bind("ctrl+a>shift+p", "client.tab.previous")
rex.bind("ctrl+a>,", "pane.rename")

-- Project sessionizer (see sessionizer.lua)
require("sessionizer")
rex.bind("ctrl+a>p", "sessionizer")

-- Claude usage popup (see claude_usage.lua)
require("claude_usage")
rex.bind("ctrl+a>u", "claude_usage")

rex.bind("ctrl+a>v", "pane.split", { direction = "right" })
rex.bind("ctrl+a>shift+5", "pane.split", { direction = "right" })
rex.bind("ctrl+a>-", "pane.split", { direction = "down" })
rex.bind("ctrl+a>shift+'", "pane.split", { direction = "down" })

rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>left", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>down", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>up", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+a>right", "pane.focus", { direction = "right" })

rex.bind("ctrl+a>shift+h", "pane.resize", { direction = "left" })
rex.bind("ctrl+a>shift+j", "pane.resize", { direction = "down" })
rex.bind("ctrl+a>shift+k", "pane.resize", { direction = "up" })
rex.bind("ctrl+a>shift+l", "pane.resize", { direction = "right" })

-- tmux-style essentials
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>n", "client.tab.next")
for i = 1, 9 do
  rex.bind("ctrl+a>" .. i, "client.tab.goto", { index = i }) -- 1-based
end

rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>o", "pane.focus_next")

rex.bind("ctrl+a>w", "session.switch")
rex.bind("ctrl+a>/", "client.find.open")
rex.bind("ctrl+a>r", "client.config.reload")

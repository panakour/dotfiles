-- Claude usage popup, port of the herdr prefix+u popup (command = "claude-usage").
-- Opens a floating pane in the active window; claude-usage closes on any key.
-- From the CLI: rex do claude_usage

rex.action{
  name = "claude_usage",
  title = "Claude Usage",
  run = function(ctx)
    local ok, err = rex.call("session.new_layer", {
      session_id = ctx.session_id,
      bounds = { 0.2, 0.25, 0.6, 0.45 },
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        label = "claude usage",
        options = { command = { "claude-usage" } },
      },
      focus = true,
    })
    if not ok then
      error("claude_usage: session.new_layer failed: " .. tostring(err), 0)
    end
  end,
}

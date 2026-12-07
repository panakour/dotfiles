-- Project sessionizer, port of bins/bin/herdr-sessionizer.
-- Pick a project directory, then switch to its session (creating it if needed).
-- From the CLI: rex do sessionizer dir=/path/to/project

local HOME = os.getenv("HOME")
local LEARNWORLDS = HOME .. "/learnworlds"
local LW_LABEL = "LW"
local WORKTREE_PREFIX = HOME .. "/learnworlds-worktrees/"
local ROOTS = { HOME .. "/Code", HOME .. "/Projects" }
local EXTRA = { HOME, LEARNWORLDS, HOME .. "/Downloads", HOME .. "/Documents" }

local function is_dir(path)
  local r = rex.exec({ "test", "-d", path })
  return r ~= nil and r.ok
end

local function in_worktree_root(path)
  return path:sub(1, #WORKTREE_PREFIX) == WORKTREE_PREFIX
end

local function label_for(dir)
  if dir == HOME then
    return "home"
  elseif dir == LEARNWORLDS then
    return LW_LABEL
  elseif in_worktree_root(dir) then
    return LW_LABEL .. " " .. dir:sub(#WORKTREE_PREFIX + 1)
  end
  local parent, name = dir:match("^(.*)/([^/]+)$")
  if not name then return dir end -- filesystem root
  name = name:gsub("[^%w._-]", "_")
  local prefix = parent ~= HOME and parent:match("[^/]+$")
  if prefix then
    return prefix:gsub("[^%w._-]", "_") .. " " .. name
  end
  return name
end

local function pretty(dir)
  if dir:sub(1, #HOME) == HOME then
    return "~" .. dir:sub(#HOME + 1)
  end
  return dir
end

local function candidates()
  local items, seen = {}, {}
  local function add(path, icon, detail)
    if seen[path] then
      return
    end
    seen[path] = true
    items[#items + 1] = {
      id = path,
      title = label_for(path),
      subtitle = pretty(path),
      icon = icon or "folder",
      detail = detail,
    }
  end

  for _, root in ipairs(ROOTS) do
    local r = rex.exec({ "find", root, "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-not", "-name", "_*" })
    if r and r.ok then
      for line in r.stdout:gmatch("[^\n]+") do
        add(line)
      end
    end
  end
  for _, path in ipairs(EXTRA) do
    if is_dir(path) then
      add(path)
    end
  end

  local r = rex.exec({ "git", "-C", LEARNWORLDS, "worktree", "list", "--porcelain", "-z" })
  if r and r.ok then
    -- With -z, fields end in NUL and a second NUL ends the worktree record.
    for record in r.stdout:gmatch("(.-)%z%z") do
      local path = record:match("^worktree ([^%z]+)")
      if path and in_worktree_root(path) and not record:find("%zprunable") then
        add(path, "branch", "Worktree")
      end
    end
  end

  table.sort(items, function(a, b)
    return a.id < b.id
  end)
  return items
end

local function find_session(label)
  local list, err = rex.call("session.list")
  if not list then
    error("sessionizer: session.list failed: " .. tostring(err), 0)
  end
  for _, s in ipairs(list.sessions) do
    if s.label == label then
      return s.session_id
    end
  end
end

rex.action{
  name = "sessionizer",
  title = "Switch Project…",
  args = { dir = "string?" },
  run = function(ctx, args)
    local dir = args.dir
    if not dir then
      dir = rex.ui.pick{
        title = "Switch project",
        placeholder = "Filter projects",
        items = candidates(),
      }
      if not dir then
        return
      end
    end

    if dir == "~" or dir:sub(1, 2) == "~/" then
      dir = HOME .. dir:sub(2)
    end
    -- Use the actual parent name even for CLI paths such as ~/Code/./app/.
    local cwd = dir ~= "" and rex.exec({ "pwd", "-P" }, { cwd = dir })
    if not cwd or not cwd.ok then
      error("sessionizer: not a directory: " .. tostring(args.dir or dir), 0)
    end
    dir = cwd.stdout:gsub("\n$", "")

    local label = label_for(dir)
    -- Keep the full picker title even when it exceeds Rex's session label limit.
    if #label > 128 then
      local r, err = rex.exec({ "git", "-C", dir, "hash-object", "--stdin" }, { stdin = dir })
      if not r or not r.ok then
        error("sessionizer: git hash-object failed: " .. (r and r.stderr or tostring(err)), 0)
      end
      local prefix = in_worktree_root(dir) and LW_LABEL .. "#" or "project#"
      label = prefix .. r.stdout:match("^%x+")
    end
    local id = find_session(label)

    if not id then
      local created, err = rex.call("session.create", {
        label = label,
        initial_windows = {
          {
            layout = rex.layout.block{
              flavor = "com.superlogical.terminal.shell",
              options = { cwd = dir },
            },
          },
        },
      })
      if not created then
        error("sessionizer: session.create failed: " .. tostring(err), 0)
      end
      id = created.session_id
    end

    rex.client.queue("session.select", { session_id = id })
    rex.exec({ "zoxide", "add", dir })
  end,
}

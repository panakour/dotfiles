-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Keep LazyVim root (file search, grep, terminal) scoped to the opened directory (cwd)
-- instead of climbing up to an outer monorepo .git root or switching when jumping into ~/.cargo
vim.g.root_spec = { "cwd" }

-- When launching Neovim on a directory (e.g. `nvim path/to/dir`), set cwd to that directory
-- so file search and grep stay scoped to the opened folder.
-- Registered here (before VimEnter) because config.autocmds loads on VeryLazy (after VimEnter).
vim.api.nvim_create_autocmd("VimEnter", {
  group = vim.api.nvim_create_augroup("cd_to_opened_dir", { clear = true }),
  once = true,
  callback = function()
    if vim.fn.argc() ~= 1 then
      return
    end
    local arg = vim.fn.argv(0) --[[@as string]]
    local dir = arg:match("^oil://(.+)$") or arg
    if vim.fn.isdirectory(dir) == 1 then
      vim.api.nvim_set_current_dir(dir)
    end
  end,
})

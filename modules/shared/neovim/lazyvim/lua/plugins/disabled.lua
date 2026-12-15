return {
  {
    "folke/snacks.nvim",
    opts = function(_, opts)
      opts.explorer = opts.explorer or {}
      opts.explorer.enabled = false
      opts.terminal = vim.tbl_deep_extend("force", opts.terminal or {}, {
        win = { keys = { nav_l = false } },
      })
      return opts
    end,
    keys = {
      { "<leader>e", false },
      { "<leader>E", false },
    },
  },
}

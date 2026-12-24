return {
  {
    "rest-nvim/rest.nvim",
    ft = "http",
    -- Use the parser maintained by nvim-treesitter instead of the pinned rock.
    build = false,
    dependencies = {
      "nvim-neotest/nvim-nio",
      { "j-hui/fidget.nvim", opts = {} },
      { "nvim-treesitter/nvim-treesitter", opts = { ensure_installed = { "http" } } },
    },
    keys = {
      { "<leader>Rs", "<cmd>Rest run<cr>", desc = "Send HTTP request", ft = "http" },
    },
  },
}

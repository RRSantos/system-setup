-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

vim.keymap.set("x", "<C-S-c>", '"+y', { desc = "Copy selection to system clipboard" })
vim.keymap.set("n", "<C-S-c>", '"+yy', { desc = "Copy entire line to system clipboard" })
vim.keymap.set("x", "<A-c>", '"+y', { desc = "Copy selection to system clipboard" })
vim.keymap.set("n", "<A-c>", '"+yy', { desc = "Copy entire line to system clipboard" })
-- Some terminal key encodings collapse Ctrl+Shift+C to Ctrl+C.
vim.keymap.set("x", "<C-c>", '"+y', { desc = "Copy selection to system clipboard" })
vim.keymap.set("n", "<C-c>", '"+yy', { desc = "Copy entire line to system clipboard" })

vim.keymap.set("n", "<leader>u_", function()
  local keywords = vim.opt_local.iskeyword:get()

  if vim.tbl_contains(keywords, "_") then
    vim.cmd("setlocal iskeyword-=_")
    vim.notify("Underscore is now a word separator")
  else
    vim.cmd("setlocal iskeyword+=_")
    vim.notify("Underscore is now part of a word")
  end
end, { desc = "Toggle underscore as word separator" })

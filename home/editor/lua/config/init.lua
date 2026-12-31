vim.g.mapleader = " "
vim.o.number = true
vim.o.relativenumber = true

-- Overwrite files in place so saves keep the same Google Drive file (history,
-- sharing), and keep backup files out of the synced folder.
vim.o.backupcopy = "yes"
vim.o.backupdir = vim.fn.stdpath("state") .. "/backup//"

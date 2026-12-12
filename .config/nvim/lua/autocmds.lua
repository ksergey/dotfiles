-- Highlight on yank
vim.api.nvim_create_autocmd("TextYankPost", {
    callback = function()
        vim.highlight.on_yank({
            higroup = "IncSearch",
            timeout = "200",
        })
    end,
})

-- Remove whitespace on save
vim.api.nvim_create_autocmd({ "BufWritePre" }, {
  pattern = { "*" },
  command = [[%s/\s\+$//e]],
})

-- Doxygen syntax for c/c++
vim.api.nvim_create_autocmd("Filetype", {
    pattern = { "c", "cpp", "h", "hpp" },
    callback = function()
        -- Enable Doxygen highlighting
        vim.g.load_doxygen_syntax = 1
        vim.opt.textwidth = 120
    end
})

vim.api.nvim_create_autocmd("Filetype", {
    pattern = { "gitcommit", "markdown", "text" },
    callback = function()
        vim.opt_local.wrap = true
        vim.opt_local.spell = true
    end,
})

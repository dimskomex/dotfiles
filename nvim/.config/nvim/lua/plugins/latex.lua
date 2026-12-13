vim.pack.add({
    { src = "https://github.com/lervag/vimtex" },
})

-- Optional: VimTeX configuration
vim.g.vimtex_quickfix_mode = 0

-- latexmk supports continuous compilation; otherwise fall back to pdflatex
if vim.fn.executable('latexmk') == 1 then
    vim.g.vimtex_compiler_method = 'latexmk'
else
    vim.g.vimtex_compiler_method = 'generic'
    vim.g.vimtex_compiler_generic = {
        command = 'pdflatex -interaction=nonstopmode -synctex=1 -file-line-error @tex',
    }
end

-- PDF preview: open the viewer automatically after compiling with :VimtexCompile
vim.g.vimtex_view_automatic = 1

-- Prefer SyncTeX-capable viewers, fall back to Evince if neither is installed
if vim.fn.executable('zathura') == 1 then
    vim.g.vimtex_view_method = 'zathura'
elseif vim.fn.executable('sioyek') == 1 then
    vim.g.vimtex_view_method = 'sioyek'
else
    vim.g.vimtex_view_method = 'general'
    vim.g.vimtex_view_general_viewer = 'evince'
    vim.g.vimtex_view_general_options = '@pdf'
end


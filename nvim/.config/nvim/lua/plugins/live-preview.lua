vim.pack.add({
	{ src = "https://github.com/brianhuster/live-preview.nvim" },
})

--- Lua
vim.o.autowriteall = true
vim.api.nvim_create_autocmd({ "InsertLeavePre", "TextChanged", "TextChangedP" }, {
	pattern = "*",
	callback = function()
		vim.cmd("silent! write")
	end,
})

require("livepreview.config").set()

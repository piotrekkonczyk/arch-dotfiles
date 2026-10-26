return {
	{
		"neovim/nvim-lspconfig",
		dependencies = {
			"williamboman/mason.nvim",
			"williamboman/mason-lspconfig.nvim",
		},

		config = function()
			require("mason").setup()

			require("mason-lspconfig").setup({
				ensure_installed = { "pyright", "ruff", "ts_ls", "lua_ls" },
			})

			local capabilities = vim.lsp.protocol.make_client_capabilities()

			local function setup(name, opts)
				vim.lsp.config(name, opts or {})
				vim.lsp.enable(name)
			end

			setup("pyright", {
				capabilities = capabilities,
			})

			setup("ruff", {
				capabilities = capabilities,
			})

			setup("ts_ls", {
				capabilities = capabilities,
			})

			setup("lua_ls", {
				capabilities = capabilities,
			})
		end,
	},
}

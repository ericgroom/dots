return {
  {
    -- `lazydev` configures Lua LSP for your Neovim config, runtime and plugins
    -- used for completion, annotations and signatures of Neovim apis
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        -- Load luvit types when the `vim.uv` word is found
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    },
  },
  {
    -- Main LSP Configuration
    "neovim/nvim-lspconfig",
    dependencies = {
      { "williamboman/mason.nvim", opts = {} },
      "williamboman/mason-lspconfig.nvim",

      -- Useful status updates for LSP.
      { "j-hui/fidget.nvim",       opts = {} },
      "saghen/blink.cmp"
    },
    config = function()
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("kickstart-lsp-attach", { clear = true }),
        callback = function(event)
          local map = function(keys, func, desc, mode)
            mode = mode or "n"
            vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
          end

          -- Jump to the definition of the word under your cursor.
          --  This is where a variable was first declared, or where a function is defined, etc.
          --  To jump back, press <C-t>.
          map("gd", require("telescope.builtin").lsp_definitions, "[G]oto [D]efinition")

          -- Find references for the word under your cursor.
          map("gr", require("telescope.builtin").lsp_references, "[G]oto [R]eferences")

          -- Rename the variable under your cursor.
          --  Most Language Servers support renaming across files, etc.
          map("<leader>rn", vim.lsp.buf.rename, "[R]e[n]ame")

          -- Execute a code action, usually your cursor needs to be on top of an error
          -- or a suggestion from your LSP for this to activate.
          map("<leader>ca", vim.lsp.buf.code_action, "[C]ode [A]ction", { "n", "x" })

          -- Jump to the declaration of the word under your cursor.
          map("gD", vim.lsp.buf.declaration, "[G]oto [D]eclaration")

          -- Jump to the implementation of the word under your cursor.
          map("gI", require("telescope.builtin").lsp_implementations, "[G]oto [I]mplementation")

          -- Jump to the type of the word under your cursor.
          map("<leader>lt", require("telescope.builtin").lsp_type_definitions, "[L]SP [T]ype Definition")

          -- Fuzzy find all the symbols in your current document.
          map("<leader>ld", require("telescope.builtin").lsp_document_symbols, "[L]SP [D]ocument Symbols")

          -- Fuzzy find all the symbols in your current workspace.
          map("<leader>lw", require("telescope.builtin").lsp_dynamic_workspace_symbols, "[L]SP [W]orkspace Symbols")

          -- Show the diagnostic under the cursor in a floating window.
          map("<leader>e", vim.diagnostic.open_float, "Show Diagnostic [E]rror")

          -- Jump between diagnostics.
          map("[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, "Previous Diagnostic")
          map("]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, "Next Diagnostic")

          -- This function resolves a difference between neovim nightly (version 0.11) and stable (version 0.10)
          ---@param client vim.lsp.Client
          ---@param method vim.lsp.protocol.Method
          ---@param bufnr? integer some lsp support methods only in specific files
          ---@return boolean
          local function client_supports_method(client, method, bufnr)
            if vim.fn.has("nvim-0.11") == 1 then
              return client:supports_method(method, bufnr)
            else
              return client.supports_method(method, { bufnr = bufnr })
            end
          end

          local client = vim.lsp.get_client_by_id(event.data.client_id)

          -- Highlight references of the word under your cursor when idle, clear when the cursor moves.
          if
              client
              and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_documentHighlight, event.buf)
          then
            local highlight_augroup = vim.api.nvim_create_augroup("kickstart-lsp-highlight", { clear = false })
            vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
              buffer = event.buf,
              group = highlight_augroup,
              callback = vim.lsp.buf.document_highlight,
            })

            vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
              buffer = event.buf,
              group = highlight_augroup,
              callback = vim.lsp.buf.clear_references,
            })

            vim.api.nvim_create_autocmd("LspDetach", {
              group = vim.api.nvim_create_augroup("kickstart-lsp-detach", { clear = true }),
              callback = function(event2)
                vim.lsp.buf.clear_references()
                vim.api.nvim_clear_autocmds({ group = "kickstart-lsp-highlight", buffer = event2.buf })
              end,
            })
          end

          -- Toggle inlay hints for the buffer, if the server supports them.
          if client and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf) then
            map("<leader>ih", function()
              vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }), { bufnr = event.buf })
            end, "Toggle [I]nlay [H]ints")
          end
        end,
      })

      -- Diagnostic Config
      -- See :help vim.diagnostic.Opts
      vim.diagnostic.config({
        severity_sort = true,
        float = { border = "rounded", source = "if_many" },
        underline = { severity = vim.diagnostic.severity.ERROR },
        signs = vim.g.have_nerd_font and {
          text = {
            [vim.diagnostic.severity.ERROR] = "󰅚 ",
            [vim.diagnostic.severity.WARN] = "󰀪 ",
            [vim.diagnostic.severity.INFO] = "󰋽 ",
            [vim.diagnostic.severity.HINT] = "󰌶 ",
          },
        } or {},
        virtual_text = {
          source = "if_many",
          spacing = 2,
          format = function(diagnostic)
            local diagnostic_message = {
              [vim.diagnostic.severity.ERROR] = diagnostic.message,
              [vim.diagnostic.severity.WARN] = diagnostic.message,
              [vim.diagnostic.severity.INFO] = diagnostic.message,
              [vim.diagnostic.severity.HINT] = diagnostic.message,
            }
            return diagnostic_message[diagnostic.severity]
          end,
        },
      })

      local capabilities = vim.lsp.protocol.make_client_capabilities()
      capabilities = vim.tbl_deep_extend("force", capabilities, require("blink.cmp").get_lsp_capabilities())

      local servers = {
        nixd = {
          manual_install = true
        },
        lua_ls = {
          settings = {
            Lua = {
              completion = {
                callSnippet = "Replace",
              },
              -- You can toggle below to ignore Lua_LS's noisy `missing-fields` warnings
              -- diagnostics = { disable = { 'missing-fields' } },
            },
          },
        },
      }

      vim.lsp.enable({ "nixd" })
      vim.lsp.enable({ "fish_lsp" })
      vim.lsp.enable({ "lua_ls" })

      -- Roc 0.1+ ships its own language server; `roc` comes from per-project
      -- direnv/flake shells, so it's resolved from PATH.
      vim.lsp.config("roc_ls", {
        cmd = { "roc", "experimental-lsp" },
        filetypes = { "roc" },
        root_markers = { "main.roc", ".git" },
      })
      vim.lsp.enable({ "roc_ls" })

      require("mason-lspconfig").setup({
        ensure_installed = {}, -- explicitly set to an empty table, installs handled in nix
        automatic_installation = false,
        handlers = {
          function(server_name)
            local server = servers[server_name] or {}
            -- This handles overriding only values explicitly passed
            -- by the server configuration above.
            server.capabilities = vim.tbl_deep_extend("force", {}, capabilities, server.capabilities or {})
            require("lspconfig")[server_name].setup(server)
          end,
        },
      })
    end,
  },
  { -- Autocompletion
    "saghen/blink.cmp",
    version = '*',
    event = "InsertEnter",
    dependencies = {
      -- `friendly-snippets` contains a variety of premade snippets.
      -- blink.cmp's built-in snippet engine loads these directly, no
      -- separate snippet plugin/loader needed.
      "rafamadriz/friendly-snippets",
    },
    ---@module 'blink.cmp'
    ---@type blink.cmp.Config
    opts = {
      keymap = { preset = "default" },
      completion = {
        ghost_text = { enabled = true },
      },
      signature = { enabled = true },
      cmdline = { enabled = true },
      sources = {
        providers = {
          lsp = {
            -- Some servers (e.g. `roc experimental-lsp`) send JSON nulls (vim.NIL) for
            -- optional fields like insertText. vim.NIL is truthy, so blink uses it as the
            -- edit text and errors on accept. Drop the nulls so the label is used instead.
            transform_items = function(_, items)
              for _, item in ipairs(items) do
                for key, value in pairs(item) do
                  if value == vim.NIL then item[key] = nil end
                end
                if item.textEdit and item.textEdit.newText == vim.NIL then
                  item.textEdit.newText = item.label
                end
              end
              return items
            end,
          },
        },
      },
    },
  },
}

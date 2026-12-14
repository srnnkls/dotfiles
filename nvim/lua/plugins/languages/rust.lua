return {
  -- Treesitter
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { 
      ensure_installed = { 
        "rust",
        "toml",  -- For Cargo.toml files
      } 
    },
  },

  -- LSP
  -- Installation: rustup component add rust-analyzer
  -- OR: brew install rust-analyzer
  -- Note: Detailed LSP configuration is in after/lsp/rust_analyzer.lua
  {
    "neovim/nvim-lspconfig",
    opts = { 
      servers = { 
        "rust_analyzer",
      } 
    },
  },

  -- Formatter
  -- Installation: rustup component add rustfmt
  {
    "stevearc/conform.nvim",
    opts_extend = { "formatters_by_ft.rust" },
    opts = { 
      formatters_by_ft = { 
        rust = { "rustfmt" } 
      } 
    },
  },

  -- Linter
  -- Installation: rustup component add clippy
  {
    "mfussenegger/nvim-lint",
    opts_extend = { "linters_by_ft.rust" },
    opts = { 
      linters_by_ft = { 
        rust = { "clippy" } 
      } 
    },
  },

  -- DAP (Debug Adapter Protocol)
  -- Installation: brew install lldb
  -- OR: sudo apt-get install lldb (Ubuntu/Debian)
  {
    "mfussenegger/nvim-dap",
    opts = function()
      local dap = require("dap")
      
      -- Configure LLDB adapter for Rust
      dap.adapters.lldb = {
        type = "executable",
        command = "lldb-vscode", -- or "lldb-dap" on newer versions
        name = "lldb",
      }

      -- Configure launch configurations for Rust
      dap.configurations.rust = {
        {
          name = "Launch",
          type = "lldb",
          request = "launch",
          program = function()
            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/target/debug/", "file")
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
          args = {},
          runInTerminal = false,
        },
        {
          name = "Launch (with args)",
          type = "lldb",
          request = "launch",
          program = function()
            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/target/debug/", "file")
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
          args = function()
            local args_str = vim.fn.input("Arguments: ")
            return vim.split(args_str, " ")
          end,
          runInTerminal = false,
        },
        {
          name = "Attach to process",
          type = "lldb",
          request = "attach",
          pid = require("dap.utils").pick_process,
          args = {},
        },
      }
    end,
  },

  -- Rust-specific plugins
  {
    "mrcjkb/rustaceanvim",
    version = "^4", -- Recommended to pin to major version
    lazy = false, -- This plugin is already lazy
    ft = { "rust" },
    dependencies = {
      "nvim-lua/plenary.nvim",
      "mfussenegger/nvim-dap",
    },
    keys = {
      {
        "<leader>cR",
        function()
          vim.cmd.RustLsp("codeAction")
        end,
        desc = "Rust Code Action",
        ft = "rust",
      },
      {
        "<leader>dr",
        function()
          vim.cmd.RustLsp("debuggables")
        end,
        desc = "Rust Debuggables",
        ft = "rust",
      },
      {
        "<leader>rr",
        function()
          vim.cmd.RustLsp("runnables")
        end,
        desc = "Rust Runnables",
        ft = "rust",
      },
      {
        "<leader>rt",
        function()
          vim.cmd.RustLsp("testables")
        end,
        desc = "Rust Testables",
        ft = "rust",
      },
      {
        "<leader>rm",
        function()
          vim.cmd.RustLsp("expandMacro")
        end,
        desc = "Expand Macro",
        ft = "rust",
      },
      {
        "<leader>rc",
        function()
          vim.cmd.RustLsp("openCargo")
        end,
        desc = "Open Cargo.toml",
        ft = "rust",
      },
      {
        "<leader>rp",
        function()
          vim.cmd.RustLsp("parentModule")
        end,
        desc = "Parent Module",
        ft = "rust",
      },
      {
        "<leader>rj",
        function()
          vim.cmd.RustLsp("joinLines")
        end,
        desc = "Join Lines",
        ft = "rust",
      },
      {
        "<leader>rh",
        function()
          vim.cmd.RustLsp({ "hover", "actions" })
        end,
        desc = "Hover Actions",
        ft = "rust",
      },
      {
        "<leader>re",
        function()
          vim.cmd.RustLsp("explainError")
        end,
        desc = "Explain Error",
        ft = "rust",
      },
      {
        "<leader>rd",
        function()
          vim.cmd.RustLsp("renderDiagnostic")
        end,
        desc = "Render Diagnostic",
        ft = "rust",
      },
    },
    init = function()
      vim.g.rustaceanvim = {
        -- Let the after/lsp/rust_analyzer.lua handle LSP configuration
        server = {
          auto_attach = false, -- We'll handle this in after/lsp
        },
        dap = {
          adapter = {
            type = "executable",
            command = "lldb-vscode",
            name = "rt_lldb",
          },
        },
      }
    end,
  },

  -- Crates.nvim for Cargo.toml management
  {
    "saecki/crates.nvim",
    event = { "BufRead Cargo.toml" },
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      {
        "<leader>cv",
        function()
          require("crates").show_versions_popup()
        end,
        desc = "Show Crate Versions",
        ft = "toml",
      },
      {
        "<leader>cf",
        function()
          require("crates").show_features_popup()
        end,
        desc = "Show Crate Features",
        ft = "toml",
      },
      {
        "<leader>cd",
        function()
          require("crates").show_dependencies_popup()
        end,
        desc = "Show Crate Dependencies",
        ft = "toml",
      },
      {
        "<leader>cu",
        function()
          require("crates").update_crate()
        end,
        desc = "Update Crate",
        ft = "toml",
      },
      {
        "<leader>cU",
        function()
          require("crates").update_all_crates()
        end,
        desc = "Update All Crates",
        ft = "toml",
      },
      {
        "<leader>cH",
        function()
          require("crates").open_homepage()
        end,
        desc = "Open Crate Homepage",
        ft = "toml",
      },
      {
        "<leader>cR",
        function()
          require("crates").open_repository()
        end,
        desc = "Open Crate Repository",
        ft = "toml",
      },
      {
        "<leader>cD",
        function()
          require("crates").open_documentation()
        end,
        desc = "Open Crate Documentation",
        ft = "toml",
      },
      {
        "<leader>cC",
        function()
          require("crates").open_crates_io()
        end,
        desc = "Open Crates.io",
        ft = "toml",
      },
    },
    opts = {
      popup = {
        autofocus = true,
        hide_on_select = true,
        copy_register = "+",
      },
      null_ls = {
        enabled = true,
        name = "crates.nvim",
      },
      lsp = {
        enabled = true,
        on_attach = function(client, bufnr)
          -- Additional crates.nvim specific setup
        end,
        actions = true,
        completion = true,
        hover = true,
      },
    },
  },

  -- Additional Rust tools
  {
    "nvim-neotest/neotest",
    optional = true,
    dependencies = {
      "rouge8/neotest-rust",
    },
    opts = {
      adapters = {
        ["neotest-rust"] = {},
      },
    },
  },
}

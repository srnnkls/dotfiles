-- after/lsp/rust_analyzer.lua
return {
  on_attach = function(client, bufnr)
    -- Custom keymaps for rust-analyzer specific features
    vim.keymap.set("n", "<localleader>a", function()
      vim.cmd.RustLsp("codeAction")
    end, { desc = "Rust Code Action", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>r", function()
      vim.cmd.RustLsp("runnables")
    end, { desc = "Rust Runnables", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>t", function()
      vim.cmd.RustLsp("testables")
    end, { desc = "Rust Testables", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>d", function()
      vim.cmd.RustLsp("debuggables")
    end, { desc = "Rust Debuggables", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>m", function()
      vim.cmd.RustLsp("expandMacro")
    end, { desc = "Expand Macro", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>h", function()
      vim.cmd.RustLsp({ "hover", "actions" })
    end, { desc = "Hover Actions", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>e", function()
      vim.cmd.RustLsp("explainError")
    end, { desc = "Explain Error", buffer = bufnr })
    
    vim.keymap.set("n", "<localleader>c", function()
      vim.cmd.RustLsp("openCargo")
    end, { desc = "Open Cargo.toml", buffer = bufnr })
  end,
  
  settings = {
    ["rust-analyzer"] = {
      cargo = {
        allFeatures = true,
        loadOutDirsFromCheck = true,
        runBuildScripts = true,
      },
      checkOnSave = {
        allFeatures = true,
        command = "clippy",
        extraArgs = { "--no-deps" },
      },
      procMacro = {
        enable = true,
        ignored = {
          ["async-trait"] = { "async_trait" },
          ["napi-derive"] = { "napi" },
          ["async-recursion"] = { "async_recursion" },
        },
      },
      rustfmt = {
        extraArgs = { "+nightly" },
      },
      lens = {
        enable = true,
      },
      hover = {
        actions = {
          enable = true,
        },
      },
      inlayHints = {
        bindingModeHints = {
          enable = false,
        },
        chainingHints = {
          enable = true,
        },
        closingBraceHints = {
          enable = true,
          minLines = 25,
        },
        closureReturnTypeHints = {
          enable = "never",
        },
        lifetimeElisionHints = {
          enable = "never",
          useParameterNames = false,
        },
        maxLength = 25,
        parameterHints = {
          enable = true,
        },
        reborrowHints = {
          enable = "never",
        },
        renderColons = true,
        typeHints = {
          enable = true,
          hideClosureInitialization = false,
          hideNamedConstructor = false,
        },
      },
    },
  },
}

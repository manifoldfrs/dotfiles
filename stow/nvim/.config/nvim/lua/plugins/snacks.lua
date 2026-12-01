return {
  "folke/snacks.nvim",
  dependencies = { "nvim-mini/mini.icons" },
  priority = 1000,
  lazy = false,
  ---@type snacks.Config
  opts = {
    input = { enabled = true },
    picker = {
      enabled = true,
      icons = {
        files = {
          dir = "\u{f0256} ",
          dir_open = "\u{f0dcf} ",
        },
      },
      sources = {
        explorer = {
          hidden = true,
          ignored = true,
          -- Hide the filter box until `/` focuses it, so Ctrl-h from the top
          -- of a file lands in the file list instead of the filter.
          layout = { preset = "sidebar", preview = false, auto_hide = { "input" } },
        },
        files = {
          hidden = true,
          ignored = true,
        },
        grep = {
          hidden = true,
          ignored = true,
        },
      },
    },
    terminal = { enabled = false },
    
    -- REPLACEMENTS for existing plugins
    bufdelete = { enabled = true },
    indent = { enabled = true },
    scope = { enabled = true },
    
    -- NEW FEATURES
    bigfile = { enabled = true },
    dashboard = { enabled = true },
    lazygit = { enabled = true },
    notifier = { enabled = true },
    quickfile = { enabled = true },
    scratch = { enabled = true },
    words = { enabled = true },
    git = { enabled = true },
    zen = { enabled = true },
    scroll = { enabled = true },
    toggle = { enabled = true },
  },
  keys = {
    -- Buffer management (replaces vim-bbye)
    { "<leader>bd", function() Snacks.bufdelete() end, desc = "Delete Buffer" },
    
    -- Git integration
    { "<leader>gg", function() Snacks.lazygit() end, desc = "Lazygit" },
    
    -- New features
    { "<leader>z", function() Snacks.zen() end, desc = "Zen Mode" },
    { "<leader>.", function() Snacks.scratch() end, desc = "Scratch Buffer" },
    { "<leader>S", function() Snacks.scratch.select() end, desc = "Select Scratch Buffer" },
    { "]]", function() Snacks.words.jump(vim.v.count1) end, desc = "Next Reference", mode = { "n", "t" } },
    { "[[", function() Snacks.words.jump(-vim.v.count1) end, desc = "Prev Reference", mode = { "n", "t" } },
    
    -- Picker keymaps (replaces telescope, using <leader>s prefix)
    { "<leader><space>", function() Snacks.picker.smart() end, desc = "Smart Find Files" },
    { "<leader>,", function() Snacks.picker.buffers() end, desc = "Buffers" },
    { "<leader>/", function() Snacks.picker.grep() end, desc = "Grep" },
    { "<C-p>", function() Snacks.picker.files() end, desc = "Find Files" },
    { "<leader>sf", function() Snacks.picker.files() end, desc = "Find Files" },
    { "<leader>sg", function() Snacks.picker.grep() end, desc = "Grep" },
    { "<leader>sb", function() Snacks.picker.buffers() end, desc = "Buffers" },
    { "<leader>sh", function() Snacks.picker.help() end, desc = "Help Pages" },
    { "<leader>sr", function() Snacks.picker.recent() end, desc = "Recent Files" },
    { "<leader>sc", function() Snacks.picker.colorschemes() end, desc = "Colorschemes" },
    { "<leader>sk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
    { "<leader>sn", function() Snacks.picker.notifications() end, desc = "Notification History" },
    
    -- Git pickers
    { "<leader>gb", function() Snacks.picker.git_branches() end, desc = "Git Branches" },
    { "<leader>gl", function() Snacks.picker.git_log() end, desc = "Git Log" },
    { "<leader>gs", function() Snacks.picker.git_status() end, desc = "Git Status" },
    { "<leader>gd", function() Snacks.picker.git_diff() end, desc = "Git Diff" },
    
    -- Search pickers
    { "<leader>ss", function() Snacks.picker.lsp_symbols() end, desc = "LSP Symbols" },
    { "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "LSP Workspace Symbols" },
    { "<leader>sd", function() Snacks.picker.diagnostics() end, desc = "Diagnostics" },
    { "<leader>sD", function() Snacks.picker.diagnostics_buffer() end, desc = "Buffer Diagnostics" },
    { "<leader>sj", function() Snacks.picker.jumps() end, desc = "Jumps" },
    { "<leader>sm", function() Snacks.picker.marks() end, desc = "Marks" },
    { "<leader>sq", function() Snacks.picker.qflist() end, desc = "Quickfix List" },
    { "<leader>su", function() Snacks.picker.undo() end, desc = "Undo History" },
    
    -- LSP pickers (will override the basic gd/gr from lsp-config)
    { "gd", function() Snacks.picker.lsp_definitions() end, desc = "Goto Definition" },
    { "gD", function() Snacks.picker.lsp_declarations() end, desc = "Goto Declaration" },
    { "gr", function() Snacks.picker.lsp_references() end, nowait = true, desc = "References" },
    { "gI", function() Snacks.picker.lsp_implementations() end, desc = "Goto Implementation" },
    { "gy", function() Snacks.picker.lsp_type_definitions() end, desc = "Goto Type Definition" },
    
    -- Explorer
    { "<leader>e", function() Snacks.explorer() end, desc = "File Explorer" },
    { "<C-n>", function() Snacks.explorer() end, desc = "File Explorer" },

    -- Cursor-style Cmd shortcuts (Rex passes Cmd keys through as <D-…>)
    { "<D-b>", function() Snacks.explorer() end, desc = "Toggle Explorer" },
    { "<D-S-p>", function() Snacks.picker.commands() end, desc = "Commands" },
    { "<D-S-o>", function() Snacks.picker.lsp_symbols() end, desc = "Go to Symbol" },
    
    -- Notifications
    { "<leader>un", function() Snacks.notifier.hide() end, desc = "Dismiss All Notifications" },
    { "<leader>n", function() Snacks.notifier.show_history() end, desc = "Notification History" },
    
    -- File operations
    { "<leader>cR", function() Snacks.rename.rename_file() end, desc = "Rename File" },
    { "<leader>gB", function() Snacks.gitbrowse() end, desc = "Git Browse", mode = { "n", "v" } },
  },
  init = function()
    -- Close the explorer when quitting the last file window so Neovim exits.
    -- Otherwise snacks reopens the last buffer when the lone explorer closes.
    vim.api.nvim_create_autocmd("QuitPre", {
      callback = function()
        local current = vim.api.nvim_get_current_win()
        if vim.api.nvim_win_get_config(current).relative ~= "" then
          return
        end
        local explorer_wins = {}
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if win ~= current and vim.api.nvim_win_get_config(win).relative == "" then
            if vim.bo[vim.api.nvim_win_get_buf(win)].filetype ~= "snacks_layout_box" then
              return
            end
            table.insert(explorer_wins, win)
          end
        end
        for _, win in ipairs(explorer_wins) do
          vim.api.nvim_win_close(win, true)
        end
      end,
    })

    vim.api.nvim_create_autocmd("User", {
      pattern = "VeryLazy",
      callback = function()
        -- Create toggle mappings integrated with which-key
        Snacks.toggle.option("spell", { name = "Spelling" }):map("<leader>us")
        Snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>uw")
        Snacks.toggle.option("relativenumber", { name = "Relative Number" }):map("<leader>uL")
        Snacks.toggle.diagnostics():map("<leader>ud")
        Snacks.toggle.line_number():map("<leader>ul")
        Snacks.toggle.option("conceallevel", { off = 0, on = vim.o.conceallevel > 0 and vim.o.conceallevel or 2 }):map("<leader>uc")
        Snacks.toggle.treesitter():map("<leader>uT")
        -- Disabled to avoid OptionSet background recursion during startup.
        Snacks.toggle.inlay_hints():map("<leader>uh")
        Snacks.toggle.indent():map("<leader>ug")
        Snacks.toggle.dim():map("<leader>uD")
      end,
    })
  end,
}

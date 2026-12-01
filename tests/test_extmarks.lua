local H = require("tests.helpers")
local MiniTest = require("mini.test")
local extmarks = require("tiny-inline-diagnostic.extmarks")

local T = MiniTest.new_set()

T["clear"] = MiniTest.new_set()

T["clear"]["clears extmarks from valid buffer"] = function()
  H.with_buf({}, function(buf)
    extmarks.clear(buf)
  end)
end

T["clear"]["handles invalid buffer"] = function()
  extmarks.clear(999999)
end

T["get_extmarks_on_line"] = MiniTest.new_set()

T["get_extmarks_on_line"]["returns empty table for invalid buffer"] = function()
  local result = extmarks.get_extmarks_on_line(999999, 0, 0)
  MiniTest.expect.equality(result, {})
end

T["get_extmarks_on_line"]["returns table for valid buffer"] = function()
  H.with_buf({ "test line" }, function(buf)
    local result = extmarks.get_extmarks_on_line(buf, 0, 0)
    MiniTest.expect.equality(type(result), "table")
  end)
end

T["handle_other_extmarks"] = MiniTest.new_set()

T["handle_other_extmarks"]["returns 0 for line with no extmarks"] = function()
  H.with_buf({ "test line" }, function(buf)
    local offset = extmarks.handle_other_extmarks(buf, 0, 0)
    MiniTest.expect.equality(offset, 0)
  end)
end

T["handle_other_extmarks"]["calculates offset from eol extmarks"] = function()
  H.with_buf({ "test line" }, function(buf)
    local ns = vim.api.nvim_create_namespace("test_ns")
    vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
      virt_text = { { "virtual", "Comment" } },
      virt_text_pos = "eol",
    })

    local offset = extmarks.handle_other_extmarks(buf, 0, 0)
    MiniTest.expect.equality(offset >= 0, true)
  end)
end

T["handle_other_extmarks"]["measures virtual text by display width"] = function()
  H.with_buf({ "test line" }, function(buf)
    local ns = vim.api.nvim_create_namespace("test_ns_width")
    vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
      virt_text = { { "中文", "Comment" }, { "ab", "Comment" } },
      virt_text_pos = "eol",
    })

    local offset = extmarks.handle_other_extmarks(buf, 0, 0)
    MiniTest.expect.equality(offset, 6)
  end)
end

T["has_foreign_virt_lines"] = MiniTest.new_set()

T["has_foreign_virt_lines"]["returns false without virtual lines"] = function()
  H.with_buf({ "line 1", "line 2" }, function(buf)
    MiniTest.expect.equality(extmarks.has_foreign_virt_lines(buf, 0, 1), false)
  end)
end

T["has_foreign_virt_lines"]["detects virtual lines in the range"] = function()
  H.with_buf({ "line 1", "line 2", "line 3" }, function(buf)
    local ns = vim.api.nvim_create_namespace("test_ns_virt_lines")
    vim.api.nvim_buf_set_extmark(buf, ns, 1, 0, {
      virt_lines = { { { "lens", "Comment" } } },
      virt_lines_above = true,
    })

    MiniTest.expect.equality(extmarks.has_foreign_virt_lines(buf, 0, 1), true)
    MiniTest.expect.equality(extmarks.has_foreign_virt_lines(buf, 2, 2), false)
  end)
end

T["has_foreign_virt_lines"]["ignores its own namespace"] = function()
  H.with_buf({ "line 1", "line 2" }, function(buf)
    local ns = vim.api.nvim_get_namespaces()["TinyInlineDiagnostic"]
      or vim.api.nvim_create_namespace("TinyInlineDiagnostic")
    vim.api.nvim_buf_set_extmark(buf, ns, 1, 0, {
      virt_lines = { { { "own", "Comment" } } },
    })

    MiniTest.expect.equality(extmarks.has_foreign_virt_lines(buf, 0, 1), false)
  end)
end

T["count_inlay_hints_characters"] = MiniTest.new_set()

T["count_inlay_hints_characters"]["returns 0 for line without hints"] = function()
  H.with_buf({ "test line" }, function(buf)
    local count = extmarks.count_inlay_hints_characters(buf, 0)
    MiniTest.expect.equality(count, 0)
  end)
end

T["count_inlay_hints_characters"]["handles nil line"] = function()
  H.with_buf({}, function(buf)
    local count = extmarks.count_inlay_hints_characters(buf, 10)
    MiniTest.expect.equality(count, 0)
  end)
end

T["count_inlay_hints_characters"]["handles line containing NUL bytes"] = function()
  local buf = H.make_buf({ "" })
  vim.api.nvim_buf_set_text(buf, 0, 0, 0, 0, { "abc\0def" })

  MiniTest.expect.equality(extmarks.count_inlay_hints_characters(buf, 0), 0)

  vim.api.nvim_buf_delete(buf, { force = true })
end

T["create_extmarks"] = MiniTest.new_set()

T["create_extmarks"]["handles invalid buffer"] = function()
  local opts = {
    options = { multilines = false },
  }
  extmarks.create_extmarks(opts, 999999, 0, {}, {}, 0, 0, false, 100)
end

T["create_extmarks"]["handles empty virt_lines"] = function()
  H.with_buf({ "test" }, function(buf)
    local opts = {
      options = { multilines = false },
    }
    extmarks.create_extmarks(opts, buf, 0, {}, {}, 0, 0, false, 100)
  end)
end

T["create_extmarks"]["creates extmarks for valid input"] = function()
  H.with_win_buf({ "test line", "line 2", "line 3" }, { 1, 0 }, nil, function(buf)
    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)
  end)
end

T["create_extmarks"]["handles multiline mode"] = function()
  H.with_win_buf({ "line 1", "line 2", "line 3" }, { 1, 0 }, nil, function(buf)
    local opts = {
      options = { multilines = true },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 1, { { 0, 1 } }, virt_lines, 0, 2, false, 100)
  end)
end

T["create_extmarks"]["handles need_to_be_under flag"] = function()
  H.with_win_buf({ "test line", "line 2" }, { 1, 0 }, nil, function(buf)
    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { " ", "None" } },
      { { "up", "DiagnosticError" } },
      { { "msg", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, true, 100)
  end)
end

local function get_diag_extmarks(buf)
  local ns = vim.api.nvim_get_namespaces()["TinyInlineDiagnostic"]
  return vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })
end

T["create_extmarks"]["keeps overlay mode when wrap is on but no line soft-wraps"] = function()
  H.with_win_buf({ "short", "line 2", "line 3" }, { 1, 0 }, nil, function(buf)
    vim.wo.wrap = true
    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
      { { "more", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)

    local marks = get_diag_extmarks(buf)
    MiniTest.expect.equality(#marks, 2)
    for _, mark in ipairs(marks) do
      MiniTest.expect.equality(mark[4].virt_lines, nil)
    end
  end)
end

T["create_extmarks"]["splits at the first soft-wrapped line below the diagnostic"] = function()
  H.with_win_buf({ "short", "second", string.rep("x", 400), "line 4" }, { 1, 0 }, nil, function(buf)
    vim.wo.wrap = true
    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
      { { "more", "DiagnosticError" } },
      { { "rest", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)

    -- chunks 1-2 overlay lines 0-1, chunk 3 becomes virt_lines above the wrapped line 2
    local marks = get_diag_extmarks(buf)
    MiniTest.expect.equality(#marks, 3)

    local pushed = {}
    for _, mark in ipairs(marks) do
      if mark[4].virt_lines then
        table.insert(pushed, mark)
      else
        MiniTest.expect.equality(mark[2] <= 1, true)
      end
    end
    MiniTest.expect.equality(#pushed, 1)
    MiniTest.expect.equality(pushed[1][2], 1)
    MiniTest.expect.equality(#pushed[1][4].virt_lines, 1)
  end)
end

T["create_extmarks"]["uses virt_lines when the diagnostic line soft-wraps"] = function()
  local long_line = string.rep("x", 400)
  H.with_win_buf({ long_line, "line 2", "line 3" }, { 1, 0 }, nil, function(buf)
    vim.wo.wrap = true
    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
      { { "more", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)

    local marks = get_diag_extmarks(buf)
    MiniTest.expect.equality(#marks, 1)
    MiniTest.expect.equality(#marks[1][4].virt_lines, 1)
  end)
end

T["create_extmarks"]["renders as virt_lines when foreign virtual lines split the span"] = function()
  H.with_win_buf({ "short", "line 2", "line 3" }, { 1, 0 }, nil, function(buf)
    local foreign_ns = vim.api.nvim_create_namespace("test_ns_foreign_virt_lines")
    vim.api.nvim_buf_set_extmark(buf, foreign_ns, 1, 0, {
      virt_lines = { { { "todo", "Comment" } } },
      virt_lines_above = true,
    })

    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
      { { "more", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)

    local marks = get_diag_extmarks(buf)
    MiniTest.expect.equality(#marks, 1)
    MiniTest.expect.equality(marks[1][2], 0)
    MiniTest.expect.equality(#marks[1][4].virt_lines, 1)
  end)
end

T["create_extmarks"]["keeps overlay mode when foreign virtual lines are outside the span"] = function()
  H.with_win_buf({ "short", "line 2", "line 3" }, { 1, 0 }, nil, function(buf)
    local foreign_ns = vim.api.nvim_create_namespace("test_ns_foreign_far")
    vim.api.nvim_buf_set_extmark(buf, foreign_ns, 2, 0, {
      virt_lines = { { { "todo", "Comment" } } },
      virt_lines_above = true,
    })

    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
      { { "more", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)

    local marks = get_diag_extmarks(buf)
    for _, mark in ipairs(marks) do
      MiniTest.expect.equality(mark[4].virt_lines, nil)
    end
  end)
end

T["create_extmarks"]["handles buffer at end of file"] = function()
  H.with_win_buf({ "line 1" }, { 1, 0 }, nil, function(buf)
    local opts = {
      options = { multilines = false },
    }
    local virt_lines = {
      { { "diag", "DiagnosticError" } },
      { { "more", "DiagnosticError" } },
    }

    extmarks.create_extmarks(opts, buf, 0, {}, virt_lines, 0, 2, false, 100)
  end)
end

return T

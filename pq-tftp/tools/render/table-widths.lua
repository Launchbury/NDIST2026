-- Copyright (C) 2026 Sigil Logic
-- SPDX-License-Identifier: CC-BY-NC-SA-4.0
-- Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
-- 4.0 International License; see LICENSE in this exercise's top directory.
--
-- table-widths.lua - Give each column of a wide pipe table a share of the
-- width in proportion to what it holds.
--
-- A pipe table's separator row says nothing about widths, so pandoc wraps a
-- wide one into equal columns, and a column of short identifiers takes as
-- much room as a column of prose.  This filter measures each column (the
-- mean length of its cells, and its longest word, which cannot wrap) and
-- sets the widths from that.  A table narrow enough to fit as it is keeps
-- pandoc's own layout.

local FITS = 90        -- characters: a table this wide or narrower is left alone
local LINE = 100       -- characters a full-width line holds, at the table font

local function words_max(s)
  local m = 0
  for w in s:gmatch("%S+") do
    local n = utf8.len(w) or #w
    if n > m then m = n end
  end
  return m
end

function Table(tbl)
  local n = #tbl.colspecs
  local sum, maxlen, maxword, rows = {}, {}, {}, 0
  for i = 1, n do sum[i], maxlen[i], maxword[i] = 0, 0, 0 end
  local function scan(rowlist)
    for _, row in ipairs(rowlist) do
      rows = rows + 1
      for i, cell in ipairs(row.cells) do
        if i <= n then
          local s = pandoc.utils.stringify(cell.contents)
          local len = utf8.len(s) or #s
          sum[i] = sum[i] + len
          if len > maxlen[i] then maxlen[i] = len end
          local w = words_max(s)
          if w > maxword[i] then maxword[i] = w end
        end
      end
    end
  end
  scan(tbl.head.rows)
  for _, body in ipairs(tbl.bodies) do scan(body.body) end
  local total = 0
  for i = 1, n do total = total + maxlen[i] end
  if total <= FITS then return nil end
  -- Weight each column by its mean length, but never below its longest word.
  local weight, wsum = {}, 0
  for i = 1, n do
    weight[i] = math.max(sum[i] / math.max(rows, 1), maxword[i] + 2, 4)
    wsum = wsum + weight[i]
  end
  -- Floors: a column gets at least the share its longest word needs.
  local width, fixed, free = {}, 0, 0
  for i = 1, n do
    local floor = (maxword[i] + 2) / LINE
    local share = weight[i] / wsum
    if share < floor then width[i] = floor; fixed = fixed + floor
    else width[i] = nil; free = free + weight[i] end
  end
  local rest = math.max(1 - fixed, 0.1)
  local specs = {}
  for i = 1, n do
    local w = width[i] or (rest * weight[i] / free)
    specs[i] = { tbl.colspecs[i][1], w }
  end
  tbl.colspecs = specs
  return tbl
end

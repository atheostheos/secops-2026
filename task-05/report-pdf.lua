local table_widths_by_column_count = {
  [3] = {0.26, 0.14, 0.60},
  [5] = {0.16, 0.22, 0.19, 0.31, 0.12},
}

function Meta(meta)
  meta.margin = pandoc.MetaMap({x = pandoc.MetaString("15mm"), y = pandoc.MetaString("15mm")})
  meta["header-includes"] = pandoc.MetaBlocks({
    pandoc.RawBlock("typst", [[
#set page(flipped: false, numbering: "1")
#show link: set text(fill: rgb("#1756a9"))
#show link: underline
#set table(inset: 3pt, stroke: 0.4pt + rgb("#8a8a8a"))
#show table: set text(size: 8.5pt)
#show table: set par(justify: false)
#show raw.where(block: true): set text(size: 7.5pt)
#set par(justify: false)
#show figure.where(kind: table): set block(breakable: true)
]])
  })
  return meta
end

function Table(tbl)
  local columns = tbl.colspecs
  local table_widths = table_widths_by_column_count[#columns]
  if not table_widths then
    return nil
  end

  for index, width in ipairs(table_widths) do
    columns[index][2] = width
    if columns[index][1] == pandoc.AlignDefault then
      columns[index][1] = pandoc.AlignLeft
    end
  end
  tbl.colspecs = columns
  return tbl
end

function RawInline(inline)
  if inline.format == "html" and inline.text:lower():match("^<br%s*/?>$") then
    return pandoc.LineBreak()
  end
end

function CodeBlock(code)
  return {
    pandoc.RawBlock("typst", '#block(width: 100%, breakable: true, inset: 6pt, stroke: 0.5pt + rgb("#a5adb7"))['),
    code,
    pandoc.RawBlock("typst", "]"),
  }
end

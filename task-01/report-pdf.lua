local table_widths = {
  [3] = {0.27, 0.12, 0.61},
  [7] = {0.22, 0.13, 0.13, 0.14, 0.17, 0.08, 0.13},
  [10] = {0.045, 0.20, 0.055, 0.055, 0.055, 0.055, 0.055, 0.055, 0.12, 0.305},
}

function Meta(meta)
  meta.margin = pandoc.MetaMap({x = pandoc.MetaString("15mm"), y = pandoc.MetaString("15mm")})
  meta["header-includes"] = pandoc.MetaBlocks({
    pandoc.RawBlock("typst", [[
#set page(flipped: false, numbering: "1")
#show link: set text(fill: rgb("#1756a9"))
#set table(inset: 3pt, stroke: 0.4pt + rgb("#8a8a8a"))
#show table: set text(size: 8.5pt)
#show raw.where(block: true): set text(size: 7.5pt)
#show table.cell: set par(justify: false)
#show figure.where(kind: table): set block(breakable: true)
]])
  })
  return meta
end

function Table(tbl)
  local widths = table_widths[#tbl.colspecs]
  if not widths then
    return nil
  end

  local columns = tbl.colspecs
  for index, width in ipairs(widths) do
    columns[index][2] = width
    if columns[index][1] == pandoc.AlignDefault then
      columns[index][1] = pandoc.AlignLeft
    end
  end
  tbl.colspecs = columns
  if #columns == 10 then
    local labels = {"D₁", "R", "E", "A", "D₂"}
    for index, label in ipairs(labels) do
      tbl.head.rows[1].cells[index + 2].contents = {pandoc.Plain({pandoc.Str(label)})}
    end
    return {
      pandoc.Para("D₁ — ущерб, R — воспроизводимость, E — реализуемость, A — охват, D₂ — обнаруживаемость."),
      tbl,
    }
  end
  return tbl
end

function Image(img)
  if img.src == "assets/nettu-meet-dfd.png" then
    img.attributes.height = "110mm"
  elseif img.src:match("^assets/20261215_") then
    img.attributes.width = "160mm"
  end
  return img
end

function CodeBlock(code)
  return {
    pandoc.RawBlock("typst", '#block(width: 100%, breakable: true, inset: 6pt, stroke: 0.5pt + rgb("#a5adb7"))['),
    code,
    pandoc.RawBlock("typst", "]"),
  }
end

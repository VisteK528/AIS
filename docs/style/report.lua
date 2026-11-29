-- Prepares report.md for printing without changing the source file:
--  * first "# ..." heading becomes the document title
--  * hand-written "Spis treści" section is dropped (pandoc generates the TOC)
--  * "<!-- omit in toc -->" comments and "---" rules are removed
--  * "Autorzy:" paragraph followed by a bullet list becomes the author line
--    ("Autorzy: A, B, C") shown in the title block

local function strip_comments(inlines)
  local out = pandoc.List()
  for _, el in ipairs(inlines) do
    if not (el.t == "RawInline" and el.text:match("^<!%-%-.*%-%->$")) then
      out:insert(el)
    end
  end
  -- trim trailing spaces left behind by the removed comment
  while #out > 0 and (out[#out].t == "Space" or out[#out].t == "SoftBreak") do
    out:remove(#out)
  end
  return out
end

function Pandoc(doc)
  local blocks = pandoc.List()
  local skip_level = nil
  local have_title = doc.meta.title ~= nil

  local skip_next = false

  for i, b in ipairs(doc.blocks) do
    if skip_next then
      skip_next = false
      goto continue
    end
    if b.t == "Para" and pandoc.utils.stringify(b.content):match("^Autorzy:?$") then
      local list = doc.blocks[i + 1]
      if list and list.t == "BulletList" then
        local names = {}
        for _, item in ipairs(list.content) do
          table.insert(names, pandoc.utils.stringify(item))
        end
        doc.meta.author = pandoc.MetaInlines(
          pandoc.Inlines("Autorzy: " .. table.concat(names, ", ")))
        skip_next = true
        goto continue
      end
    end
    if b.t == "Header" then
      b.content = strip_comments(b.content)
      if skip_level and b.level <= skip_level then
        skip_level = nil
      end
      local text = pandoc.utils.stringify(b.content)
      if not have_title and b.level == 1 then
        doc.meta.title = pandoc.MetaInlines(b.content)
        have_title = true
        goto continue
      end
      if text:lower():match("^spis tre") then
        skip_level = b.level
        goto continue
      end
    end
    if not skip_level and b.t ~= "HorizontalRule" then
      blocks:insert(b)
    end
    ::continue::
  end

  doc.blocks = blocks
  return doc
end

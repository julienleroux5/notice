--[[
bold-author.lua – Bold and/or underline specific author names in bibliographies
Compatible with multibib and section-bibliographies
]]

local stringify = pandoc.utils.stringify
local authors_to_bold = {}
local authors_to_underline = {}

-- Read author config from metadata
function Meta(meta)
  if meta['bold-auth-name'] then
    for _, val in ipairs(meta['bold-auth-name']) do
      table.insert(authors_to_bold, {
        family = stringify(val.family),
        given = stringify(val.given)
      })
    end
  end
  if meta['underline-auth-name'] then
    for _, val in ipairs(meta['underline-auth-name']) do
      table.insert(authors_to_underline, {
        family = stringify(val.family),
        given = stringify(val.given)
      })
    end
  end
end

-- Helper: wrap text with the appropriate style
local function style_author(name, style)
  if style == "bold" then
    return pandoc.Strong{pandoc.Str(name)}
  elseif style == "underline" then
    return pandoc.Underline{pandoc.Str(name)}
  end
end

-- Helper: try to match an author at position i in inlines
-- Returns: matched (bool), elements to insert, new index
local function try_match_author(inlines, i, auth, style)
  -- Pattern 1: "Le Roux," as single Str
  if inlines[i].t == "Str" and inlines[i].text == auth.family .. "," then
    if inlines[i+1] and inlines[i+1].t == "Space" 
       and inlines[i+2] and inlines[i+2].t == "Str" then
      local given_str = inlines[i+2].text
      if given_str:sub(1, #auth.given) == auth.given then
        local remainder = given_str:sub(#auth.given + 1)
        local result = pandoc.List()
        result:insert(style_author(auth.family .. ", " .. auth.given, style))
        if remainder ~= "" then
          result:insert(pandoc.Str(remainder))
        end
        return true, result, i + 3
      end
    end
  end
  
  -- Pattern 2: Family name split (e.g., "Le" Space "Roux,")
  if inlines[i].t == "Str" then
    local parts = {}
    for word in auth.family:gmatch("%S+") do
      table.insert(parts, word)
    end
    
    if #parts == 2 and inlines[i].text == parts[1] then
      if inlines[i+1] and inlines[i+1].t == "Space"
         and inlines[i+2] and inlines[i+2].t == "Str" 
         and inlines[i+2].text == parts[2] .. ","
         and inlines[i+3] and inlines[i+3].t == "Space"
         and inlines[i+4] and inlines[i+4].t == "Str" then
        local given_str = inlines[i+4].text
        if given_str:sub(1, #auth.given) == auth.given then
          local remainder = given_str:sub(#auth.given + 1)
          local result = pandoc.List()
          result:insert(style_author(auth.family .. ", " .. auth.given, style))
          if remainder ~= "" then
            result:insert(pandoc.Str(remainder))
          end
          return true, result, i + 5
        end
      end
    end
  end
  
  return false, nil, i
end

-- Process inline elements to find and style author names
function Inlines(inlines)
  if #authors_to_bold == 0 and #authors_to_underline == 0 then return nil end
  
  local modified = false
  local result = pandoc.List()
  local i = 1
  
  while i <= #inlines do
    local matched = false
    
    -- Try bold authors first
    for _, auth in ipairs(authors_to_bold) do
      local ok, elems, new_i = try_match_author(inlines, i, auth, "bold")
      if ok then
        result:extend(elems)
        i = new_i
        matched = true
        modified = true
        break
      end
    end
    
    -- Try underline authors if no bold match
    if not matched then
      for _, auth in ipairs(authors_to_underline) do
        local ok, elems, new_i = try_match_author(inlines, i, auth, "underline")
        if ok then
          result:extend(elems)
          i = new_i
          matched = true
          modified = true
          break
        end
      end
    end
    
    if not matched then
      result:insert(inlines[i])
      i = i + 1
    end
  end
  
  if modified then
    return result
  end
  return nil
end

return {{Meta = Meta}, {Inlines = Inlines}}

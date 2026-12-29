-- Repair cached font glyph metrics after display changes, as in RP Emote Menu.
-- Keep the user's frame scale, original font size/flags, text and color intact.
local Typography = {}
RPReagentAgent.Typography = Typography

function Typography.RefreshFont(text)
    if not text or not text.GetFont or not text.SetFont then return end
    local file, size, flags = text:GetFont()
    if not file or not size or size <= 0 then return end
    -- Applying the same font at the same size does not invalidate cached glyphs.
    text:SetFont(file, size + 1, flags or "")
    text:SetFont(file, size, flags or "")
end

function Typography.RefreshTree(...)
    local visited = {}
    local function visit(object)
        if not object or visited[object] then return end
        visited[object] = true
        local kind = object:GetObjectType()
        if kind == "FontString" or kind == "EditBox" then
            Typography.RefreshFont(object)
        end
        -- Include Blizzard template button labels as well as normal regions.
        if object.GetFontString then visit(object:GetFontString()) end
        if object.GetRegions then
            for _, region in ipairs({object:GetRegions()}) do visit(region) end
        end
        if object.GetChildren then
            for _, child in ipairs({object:GetChildren()}) do visit(child) end
        end
    end
    -- Walk only addon-owned window trees, including hidden pages and current
    -- dynamic rows. Never modify global fonts or rebuild the window contents.
    for _, root in ipairs({...}) do visit(root) end
end

function Typography.Watch(...)
    local roots = {...}
    local pending = false
    local function schedule()
        if pending then return end
        pending = true
        -- Blizzard may not have applied the new scale when the event fires.
        -- Coalesce paired events and refresh once on the next frame.
        C_Timer.After(0, function()
            pending = false
            Typography.RefreshTree(unpack(roots))
        end)
    end
    local events = CreateFrame("Frame")
    events:RegisterEvent("DISPLAY_SIZE_CHANGED")
    events:RegisterEvent("UI_SCALE_CHANGED")
    events:SetScript("OnEvent", schedule)
    return schedule
end

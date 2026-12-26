-- Charcoal settings theme, matching the flat controls of RP Emote Menu.
-- Edit this module to change colors, font family, sizes, and shared textures.
local Theme = {}
RPReagentAgent.Theme = Theme

Theme.Colors = {
    WindowFill = {0.075, 0.075, 0.08, 0.98},
    SettingsFill = {0.075, 0.075, 0.08, 0.98},
    ActiveTabFill = {75.09375 / 255, 59.0625 / 255, 39.65625 / 255, 1}, -- Bronze, HSL lightness 22.5%
    InactiveTabFill = {0.22, 0.22, 0.23, 1},
    TabHoverFill = {0.32, 0.32, 0.33, 1},
    InputFill = {0.22, 0.22, 0.23, 1},
    ScrollTrackFill = {0.12, 0.12, 0.13, 1},
    Transparent = {0, 0, 0, 0},
    DropdownHoverFill = {0.32, 0.32, 0.33, 1},
    SmallButtonFill = {0.22, 0.22, 0.23, 1},
    SmallButtonHoverFill = {0.32, 0.32, 0.33, 1},
    ScrollButtonHoverFill = {0.32, 0.32, 0.33, 1},
    WindowBorder = {0.45, 0.45, 0.46, 1},
    ActiveTabBorder = {0.45, 0.45, 0.46, 1},
    InactiveTabBorder = {0.45, 0.45, 0.46, 1},
    ControlBorder = {0.45, 0.45, 0.46, 1},
    ControlHoverBorder = {0.62, 0.62, 0.63, 1},
    SmallButtonBorder = {0.45, 0.45, 0.46, 1},
    Text = {1, 1, 1},
    ActiveTabText = {1, 1, 1},
    InactiveText = {0.72, 0.72, 0.72},
    LearnedText = {0.50, 0.88, 0.65},
    UnlearnedText = {1, 0.63, 0.63},
    HoverText = {1, 0.9, 0.6},
    AccentText = {1, 0.82, 0},
    GoldText = {1, 0.82, 0},
    SuccessText = {0.5, 0.88, 0.65},
    ScrollThumb = {0.45, 0.45, 0.46, 1},
    ScrollThumbHover = {0.62, 0.62, 0.63, 1},
    ScaleThumb = {0.72, 0.72, 0.73, 1},
    RowHover = {1, 1, 1, 0.08},
}

-- Action colors affect the label only; all buttons share the neutral surface.
Theme.Actions = {
    Neutral = {r=1, g=1, b=1},
    Positive = {r=1, g=1, b=1},
    Destructive = {r=1, g=0.75, b=0.75},
    Withdraw = {r=1, g=1, b=1},
    Check = {r=1, g=1, b=1},
    Scan = {r=1, g=1, b=1},
    ClearCurrent = {r=1, g=0.85, b=0.68},
}

Theme.Font = "Fonts\\FRIZQT__.TTF"
Theme.BorderSize = 1
Theme.Sizes = {
    Tiny = 9,
    Small = 10,
    Label = 11,
    Body = 12,
    Subheading = 13,
    Button = 12,
    Large = 16,
    Title = 18,
}

-- Switch dimensions and colors follow the settings controls used by RP Emote Menu.
Theme.Toggle = {
    Width = 44,
    Height = 20,
    ThumbSize = 16,
    Padding = 2,
    OnFill = Theme.Colors.ActiveTabFill,
    OffFill = Theme.Colors.InputFill,
    OnThumb = Theme.Colors.Text,
    OffThumb = Theme.Colors.InactiveText,
}

Theme.Textures = {
    White = "Interface\\Buttons\\WHITE8X8",
    DropdownArrow = "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up",
    ScrollDown = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up",
    ScrollUp = "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up",
    AddonIcon = "Interface\\AddOns\\RPReagentAgent\\media\\icon.tga",
}

-- Reusable backdrop for windows and controls (one-pixel, flat fill).
Theme.FlatBackdrop = {
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    tile = false,
    edgeSize = Theme.BorderSize,
}

Theme.Markup = {
    Accent = "|cFFFFD100",
    Muted = "|cFFB8B8B8",
    Success = "|cFF00FF00",
    Danger = "|cFFFF0000",
    Gold = "|cFFFFD100",
    White = "|cFFFFFFFF",
    Warning = "|cFFFFFF00",
}

function Theme.MarkupText(text)
    return (text:gsub("@{(%a+)}@", function(name)
        return Theme.Markup[name] or error("Unknown theme markup: " .. name)
    end))
end

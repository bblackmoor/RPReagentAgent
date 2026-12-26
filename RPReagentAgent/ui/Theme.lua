-- Default visual tokens, extracted without changing the original appearance.
-- Edit this module to change colors, font family, sizes, and shared textures.
local Theme = {}
RPReagentAgent.Theme = Theme

Theme.Colors = {
    WindowFill = {0.05, 0.05, 0.05, 0.95},
    SettingsFill = {0, 0, 0, 0.95},
    ActiveTabFill = {0, 0.53, 1, 0.5},
    InactiveTabFill = {0.1, 0.1, 0.1, 0.5},
    TabHoverFill = {0.2, 0.2, 0.2, 0.5},
    InputFill = {0.1, 0.1, 0.1, 0.9},
    ScrollTrackFill = {0.1, 0.1, 0.1, 0.8},
    Transparent = {0, 0, 0, 0},
    DropdownHoverFill = {0.2, 0.5, 0.8, 0.5},
    SmallButtonFill = {0.2, 0.2, 0.2, 0.8},
    SmallButtonHoverFill = {0.3, 0.3, 0.3, 0.8},
    ScrollButtonHoverFill = {0.3, 0.3, 0.3, 1},
    SettingsActiveTabFill = {0, 0.5, 0.8, 0.3},
    ResetFill = {0.8, 0.2, 0.2, 0.3},
    ResetHoverFill = {0.8, 0.2, 0.2, 0.5},
    WindowBorder = {0, 0.8, 1, 1},
    ActiveTabBorder = {0, 0.53, 1, 1},
    InactiveTabBorder = {0.3, 0.3, 0.3, 0.8},
    ControlBorder = {0.3, 0.3, 0.3, 1},
    ControlHoverBorder = {0.5, 0.5, 0.5, 1},
    SmallButtonBorder = {0.4, 0.4, 0.4, 1},
    ResetBorder = {0.8, 0.2, 0.2, 0.8},
    ResetHoverBorder = {1, 0.4, 0.4, 1},
    Text = {1, 1, 1},
    InactiveText = {0.7, 0.7, 0.7},
    LearnedText = {0.2, 1, 0.2},
    UnlearnedText = {1, 0.5, 0.5},
    HoverText = {1, 1, 0},
    AccentText = {0, 0.83, 1},
    GoldText = {1, 0.67, 0},
    SuccessText = {0, 1, 0},
    ScrollThumb = {0.3, 0.3, 0.3, 1},
    ScrollThumbHover = {0.5, 0.5, 0.5, 1},
    ScaleThumb = {0, 0.83, 1, 1},
    RowHover = {1, 1, 1, 0.08},
}

Theme.Actions = {
    Positive = {r=0.2, g=0.6, b=0.2},
    Destructive = {r=0.8, g=0.2, b=0.2},
    Withdraw = {r=0.2, g=0.5, b=0.8},
    Check = {r=0.5, g=0.8, b=0.2},
    Scan = {r=0, g=0.53, b=1},
    ClearCurrent = {r=0.8, g=0.5, b=0.2},
}

Theme.Font = "Fonts\\FRIZQT__.TTF"
Theme.Sizes = {
    Tiny = 9,
    Small = 10,
    Label = 11,
    Body = 12,
    Subheading = 13,
    Button = 14,
    Large = 16,
    Title = 18,
}

Theme.Textures = {
    White = "Interface\\Buttons\\WHITE8X8",
    DialogDark = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    TooltipBorder = "Interface\\Tooltips\\UI-Tooltip-Border",
    ScrollDown = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up",
    ScrollUp = "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up",
    AddonIcon = "Interface\\AddOns\\RPReagentAgent\\media\\icon.tga",
}

Theme.Markup = {
    Accent = "|cFF00D4FF",
    Muted = "|cFF888888",
    Success = "|cFF00FF00",
    Danger = "|cFFFF0000",
    Gold = "|cFFFFAA00",
    White = "|cFFFFFFFF",
    Warning = "|cFFFFFF00",
}

function Theme.MarkupText(text)
    return (text:gsub("@{(%a+)}@", function(name)
        return Theme.Markup[name] or error("Unknown theme markup: " .. name)
    end))
end

local settings = require("settings")
local colors = require("colors")

-- Padding item required because of bracket
sbar.add("item", {
    position = "right",
    width = settings.group_paddings
})

local cal = sbar.add("item", "widgets.calendar", {
    position = "right",
    update_freq = 30,
    icon = {
        string = "",
        color = colors.white,
        font = {
            style = settings.font.style_map["Regular"],
            size = 19.0
        }
    },
    label = {
        color = colors.white,
        font = {
            family = settings.font.numbers
        }
    }
})

sbar.add("bracket", "widgets.calendar.bracket", {cal.name}, {
    background = {
        color = colors.bg1,
        border_color = colors.rainbow[#colors.rainbow],
        border_width = 1
    }
})

sbar.add("item", "widgets.calendar.padding", {
    position = "right",
    width = settings.group_paddings
})

cal:subscribe({"forced", "routine", "system_woke"}, function(env)
    cal:set({
        label = os.date("%m/%d %H:%M")
    })
end)

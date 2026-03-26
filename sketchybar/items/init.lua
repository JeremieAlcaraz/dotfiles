local function resolve_provider()
    local provider = os.getenv("WM_SKETCHYBAR_PROVIDER")
    if provider == nil or provider == "" then
        provider = os.getenv("SKETCHYBAR_PROVIDER")
    end
    if provider == nil or provider == "" then
        provider = "aerospace"
    end
    if provider ~= "aerospace" and provider ~= "paperwm" then
        print("[sketchybar][provider] unknown provider '" .. provider .. "', fallback to aerospace")
        provider = "aerospace"
    end
    return provider
end

local provider = resolve_provider()
if provider == "paperwm" then
    require("providers.paperwm")
else
    require("providers.aerospace")
end

require("items.apple")
require("items.menus")
require("items.spaces")
require("items.front_app")
require("items.calendar")
require("items.widgets")
require("items.media")

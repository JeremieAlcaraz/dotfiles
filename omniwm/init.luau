--!strict
-- OmniWM init.luau — versionné dans ~/dotfiles/omniwm/init.luau
-- Lien : ~/.config/omniwm/init.luau (install.conf.yaml)

local wm = omniwm

--------------------------------------------------------------------------------
-- Rangement des fenêtres (équivalent de aerospace/organize-workspaces.sh)
--
-- 1) Chaque app dédiée va dans son workspace.
-- 2) Les workspaces 1 à 5 ne gardent que leurs apps dédiées ; le reste part
--    en alternance sur 6 et 7.
-- Ignorés (refusés par OmniWM) : fenêtres flottantes, réduites, plein écran,
-- masquées ou en scratchpad.
--------------------------------------------------------------------------------

-- Bundle ID → workspace. Le nom d'app sert de repli si le bundle ID manque.
local byBundle: { [string]: string } = {
    ["org.chromium.Chromium"] = "1",
    ["com.google.Chrome"] = "2",
    ["com.cron.electron"] = "3", -- Notion Calendar
    ["net.kovidgoyal.kitty"] = "4",
    ["com.github.wez.wezterm"] = "4",
    ["com.mitchellh.ghostty"] = "4",
    ["com.google.Chrome.canary"] = "5",
}

local byAppName: { [string]: string } = {
    ["Chromium"] = "1",
    ["Google Chrome"] = "2",
    ["Notion Calendar"] = "3",
    ["kitty"] = "4",
    ["WezTerm"] = "4",
    ["Ghostty"] = "4",
    ["Google Chrome Canary"] = "5",
}

local dedicated: { [string]: boolean } = { ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true }
local overflow = { "6", "7" }

local function targetFor(window: ConfigWindowRow): string?
    if window.bundleId and byBundle[window.bundleId] then
        return byBundle[window.bundleId]
    end
    if window.app then
        return byAppName[window.app]
    end
    return nil
end

local function movable(window: ConfigWindowRow): boolean
    return not window.floating
        and not window.minimized
        and window.fullscreen == nil
        and not window.scratchpad
        and not window.appHidden
end

local function organizeWorkspaces(ctx: ConfigContext)
    local windows = ctx.windows
    if not windows then
        wm.notify("Rangement : liste des fenêtres indisponible")
        return
    end

    local moved, toggle = 0, 0
    for _, window in windows do
        if movable(window) then
            local target = targetFor(window)
            local destination: string? = nil
            if target then
                if window.workspace ~= target then
                    destination = target
                end
            elseif dedicated[window.workspace] then
                destination = overflow[toggle % 2 + 1]
                toggle += 1
            end
            if destination then
                wm.dispatch("window", "move-to-workspace", window.id, destination)
                moved += 1
            end
        end
    end

    if ctx.truncated and ctx.truncated.windows then
        wm.notify(`Rangement partiel : {moved} fenêtre(s) déplacée(s), liste tronquée`)
    elseif moved > 0 then
        wm.notify(`Rangement : {moved} fenêtre(s) déplacée(s)`)
    end
end

local organizeOptions = { label = "Ranger les workspaces", reads = { "windows", "details" } :: { ConfigRead } }
wm.keymap.set("Option+0", organizeWorkspaces, organizeOptions)
wm.keymap.set("Option+Shift+0", organizeWorkspaces, organizeOptions)
wm.command("Ranger les workspaces", organizeWorkspaces, { reads = { "windows", "details" } })

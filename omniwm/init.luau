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
    ["org.chromium.Chromium"] = "2",
    ["com.google.Chrome"] = "1",
    ["com.anthropic.claudefordesktop"] = "2", -- Claude
    ["com.cron.electron"] = "3", -- Notion Calendar
    ["com.automattic.beeper.desktop"] = "3",
    ["net.kovidgoyal.kitty"] = "4",
    ["com.github.wez.wezterm"] = "4",
    ["com.mitchellh.ghostty"] = "4",
    ["com.google.Chrome.canary"] = "5",
}

local byAppName: { [string]: string } = {
    ["Chromium"] = "2",
    ["Google Chrome"] = "1",
    ["Claude"] = "2",
    ["Notion Calendar"] = "3",
    ["Beeper"] = "3",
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
        and window.fullscreen ~= "native" -- le plein écran OmniWM se déplace sans souci
        and not window.scratchpad
        and not window.appHidden
end

-- Pill sous l'encoche (widget shell toast, profil celestial).
local function toast(text: string)
    wm.dispatch("shell", "trigger", "toast", "show", text)
end

local function organizeWorkspaces(ctx: ConfigContext)
    local windows = ctx.windows
    if not windows then
        wm.notify("Rangement : liste des fenêtres indisponible")
        return
    end

    local moved, toggle = 0, 0
    for _, window in windows do
        wm.log(`organize: {window.app or "?"} ws={window.workspace} floating={window.floating} fullscreen={window.fullscreen or "-"} hidden={window.appHidden} -> {targetFor(window) or "-"} movable={movable(window)}`)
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
        toast(`Rangement partiel · {moved} fenêtre(s)`)
    else
        toast(if moved == 0 then "Déjà rangé" elseif moved == 1 then "1 fenêtre rangée" else `{moved} fenêtres rangées`)
    end
end

local organizeOptions = { label = "Ranger les workspaces", reads = { "windows", "details" } :: { ConfigRead } }
wm.keymap.set("Option+0", organizeWorkspaces, organizeOptions)
wm.keymap.set("Option+Shift+0", organizeWorkspaces, organizeOptions)
wm.command("Ranger les workspaces", organizeWorkspaces, { reads = { "windows", "details" } })

--------------------------------------------------------------------------------
-- Plein écran macOS interdit : il casse les workspaces (Space séparé).
-- Une fenêtre qui y entre (bouton vert, Ctrl+Cmd+F…) en ressort aussitôt
-- et passe en plein écran OmniWM (Option+Return) dans son workspace.
--------------------------------------------------------------------------------

-- Les timers OmniWM ont un minimum d'1 s : pour aller plus vite, on attend
-- avec /bin/sleep via wm.launch, dont le résultat relance un callback.
local SETTLE_DELAY = "0.15" -- après l'entrée en plein écran macOS
local EXIT_DELAY = "0.6" -- après la sortie, avant le plein écran OmniWM
local MAX_ATTEMPTS = 8

local function findRow(rows: { read [number]: ConfigWindowRow }?, id: string): ConfigWindowRow?
    if not rows then
        return nil
    end
    for _, row in rows do
        if row.id == id then
            return row
        end
    end
    return nil
end

local function after(seconds: string, callback: ConfigFunction)
    wm.log(`fsguard: sleep {seconds}`)
    wm.launch({ "/bin/sleep", seconds }, function(result: ConfigLaunchResult, ctx: ConfigContext)
        wm.log(`fsguard: réveil status={result.status} err={result.error or "-"} focus={ctx.windowId or "-"}`)
        callback(ctx)
    end, { reads = { "windows" } })
end

local pending: { [string]: boolean } = {}

local function exitNativeThenOmni(id: string, attempt: number)
    if attempt == 1 then
        if pending[id] then
            return
        end
        pending[id] = true
    end
    after(SETTLE_DELAY, function(ctx: ConfigContext)
        local row = findRow(ctx.windows, id)
        if not row or row.fullscreen ~= "native" then
            pending[id] = nil
            return
        end
        if ctx.windowId ~= id then
            -- Ramène la fenêtre plein écran au premier plan si elle l'est encore.
            wm.dispatch("window", "focus", id, { nativeFullscreen = true })
            if attempt < MAX_ATTEMPTS then
                exitNativeThenOmni(id, attempt + 1)
            else
                pending[id] = nil
            end
            return
        end
        wm.dispatch(wm.cmd.toggleNativeFullscreen())
        after(EXIT_DELAY, function(later: ConfigContext)
            pending[id] = nil
            local current = findRow(later.windows, id)
            if current and current.fullscreen == nil and later.windowId == id then
                wm.dispatch(wm.cmd.toggleFullscreen())
            end
        end)
    end)
end

wm.on("window.fullscreen", function(e: ConfigWindowFullscreen)
    if not e.fullscreen then
        return
    end
    local row = findRow(e.windows, e.id)
    wm.log(`fsguard: event {e.id} row={row and tostring(row.fullscreen) or "absent"}`)
    if row and row.fullscreen == "native" then
        exitNativeThenOmni(e.id, 1)
    end
end, { reads = { "windows" } })


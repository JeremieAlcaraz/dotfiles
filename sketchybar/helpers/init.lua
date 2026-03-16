local home_dir = os.getenv("HOME")

if home_dir then
    package.cpath = package.cpath .. ";" .. home_dir .. "/.local/share/sketchybar_lua/?.so"
    HELPERS_DIR = home_dir .. "/.local/share/sketchybar/helpers"
end

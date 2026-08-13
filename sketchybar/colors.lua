return {
    -- Ink and terracotta palette: tuned for Marigold's warm ivory wallpaper.
    black = 0xff23262b,
    white = 0xfff6f0e7,
    ink = 0xff23262b,
    muted_ink = 0xff625c54,
    red = 0xffd58a79,
    green = 0xff91b6a2,
    blue = 0xff8baabd,
    yellow = 0xffd8a968,
    orange = 0xffd97d5c,
    magenta = 0xffb394c0,
    grey = 0xff74685d,
    transparent = 0x00000000,

    bar = {
        bg = 0x00323438,
        border = 0xff74685d
    },
    popup = {
        bg = 0xe8323438,
        border = 0xff74685d
    },
    bg1 = 0xff323438,
    bg2 = 0xff74685d,

    -- Desaturated workspace accents; terracotta remains the selected state.
    rainbow = {0xffd58a79, 0xffd8a968, 0xff91b6a2, 0xff8baabd, 0xffb394c0, 0xffd58a79,
               0xffd8a968, 0xff91b6a2, 0xff8baabd, 0xffb394c0, 0xffd58a79, 0xffd8a968},

    with_alpha = function(color, alpha)
        if alpha > 1.0 or alpha < 0.0 then
            return color
        end
        return (color & 0x00ffffff) | (math.floor(alpha * 255.0) << 24)
    end
}

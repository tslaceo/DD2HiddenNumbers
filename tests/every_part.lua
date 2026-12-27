-- Settings for a test that needs all there is to see: every block of the meter, the numbers in their longest forms, a
-- summary that stays and no backdrop. A new install shows less (settings.lua).
--   every_part(o) -> { key = value }   those, with what `o` says in place of its own
local PARTS = { live_taken = true, live_other = true, summary_enemies = true, summary_other = true,
    enemy_hp_numbers = "all", boss_hp_numbers = "all", player_numbers = "current_max_full", summary_autohide = 0,
    halo = false, opacity = 0.78 }

return function(o)
    local all = {}
    for key, value in pairs(PARTS) do all[key] = value end
    for key, value in pairs(o or {}) do all[key] = value end
    return all
end

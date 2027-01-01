local tests = {
    "announcements",
    "award_confirmation",
    "award_notice",
    "completed_roll_history",
    "combined_rolls",
    "duplicate_loot",
    "history",
    "live_awards_and_standings",
    "live_roll_tracking",
    "loot_session",
    "loot_window_visibility",
    "master_looter_detection",
    "minibar",
    "minibar_demo",
    "minimap",
    "motion",
    "native_assign",
    "native_award_tracking",
    "native_loot_menu",
    "optional_skin",
    "raid_auto_start",
    "raid_history",
    "reload_persistence",
    "roll_presentation",
    "settings",
    "sync",
    "test_duplicate_awards",
    "test_mode_rolls",
    "window_chrome",
    "window_resize",
}

for _, name in ipairs(tests) do
    assert(loadfile("tests\\" .. name .. "_test.lua"))()
end

print("All EZMasterLoot tests passed")

local tests = {
    "announcements",
    "award_confirmation",
    "completed_roll_history",
    "duplicate_loot",
    "history",
    "live_awards_and_standings",
    "live_roll_tracking",
    "loot_session",
    "loot_window_visibility",
    "master_looter_detection",
    "minibar",
    "minimap",
    "motion",
    "native_assign",
    "native_award_tracking",
    "native_loot_menu",
    "optional_skin",
    "reload_persistence",
    "settings",
    "test_duplicate_awards",
    "test_mode_rolls",
    "window_chrome",
    "window_resize",
}

for _, name in ipairs(tests) do
    assert(loadfile("tests\\" .. name .. "_test.lua"))()
end

print("All EZMasterLoot tests passed")

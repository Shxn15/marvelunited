#!/usr/bin/env bash
# Runs the headless Godot regression tests and checks each success marker.
# The project must have been imported once (godot --headless --editor --import).
#
# Usage:   tools/run_tests.sh [test ...]      e.g. tools/run_tests.sh sim_test board_test
#          A test name may carry user arguments after a colon: sim_test:red_skull
# Env:     GODOT    Godot 4.8 executable (default: godot)
#          LOG_DIR  folder for one log per test (default: build/test-logs)
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG_DIR="${LOG_DIR:-build/test-logs}"
mkdir -p "$LOG_DIR"

# Every test script and the line it prints after all its assertions ran.
declare -A MARKERS=(
  [action_flow_test]=ACTION_FLOW_OK
  [action_feel_test]=ACTION_FEEL_OK
  [board_test]=BOARD_TEST_OK
  [bot_mind_test]=BOT_MIND_OK
  [bot_play_test]=BOT_PLAY_OK
  [studio_test]=STUDIO_OK
  [menu_stage_test]=MENU_STAGE_OK
  [table_ui_test]=TABLE_UI_OK
  [turn_banner_test]=TURN_BANNER_OK
  [match_log_test]=MATCH_LOG_OK
  [tap_feel_test]=TAP_FEEL_OK
  [tutorial_test]=TUTORIAL_OK
  [tv_controller_test]=TV_CONTROLLER_OK
  [tv_line_test]=TV_LINE_OK
  [tv_pages_test]=TV_PAGES_OK
  [training_room_test]=TRAINING_ROOM_OK
  [training_room_ui_test]=TRAINING_ROOM_UI_OK
  [card_feel_test]=CARD_FEEL_OK
  [pawn_grab_test]=PAWN_GRAB_OK
  [threat_fields_test]=THREAT_FIELDS_OK
  [threat_pieces_test]=THREAT_PIECES_OK
  [story_play_test]=STORY_PLAY_OK
  [plan_slam_test]=PLAN_SLAM_OK
  [cards_test]=CARDS_TEST_OK
  [challenges_test]=CHALLENGES_OK
  [choice_spots_test]=CHOICE_SPOTS_OK
  [choice_tray_test]=CHOICE_TRAY_OK
  [content_check_test]=CONTENT_CHECK_OK
  [dev_stage_test]=DEV_STAGE_OK
  [days_of_future_past_test]=FUTURE_PAST_OK
  [days_of_future_past_ui_test]=FUTURE_PAST_UI_OK
  [deadpool_test]=DEADPOOL_OK
  [deadpool_ui_test]=DEADPOOL_UI_OK
  [holo_stand_test]=HOLO_STAND_OK
  [horsemen_test]=HORSEMEN_OK
  [horsemen_ui_test]=HORSEMEN_UI_OK
  [effect_coverage_test]=EFFECT_COVERAGE_OK
  [end_bubble_test]=END_BUBBLE_OK
  [end_screen_test]=END_SCREEN_OK
  [cleanup_modules_test]=CLEANUP_MODULES_OK
  [expansion_villain_ui_test]=EXPANSION_VILLAIN_UI_OK
  [expansion_villains_test]=EXPANSION_VILLAINS_OK
  [focus_blur_test]=FOCUS_BLUR_OK
  [glass_window_test]=GLASS_WINDOW_OK
  [glass_hud_test]=GLASS_HUD_OK
  [gallery_test]=GALLERY_OK
  [gauntlet_test]=GAUNTLET_OK
  [gauntlet_ui_test]=GAUNTLET_UI_OK
  [hero_batch_two_test]=HERO_BATCH_TWO_OK
  [hero_specials_test]=HERO_SPECIALS_OK
  [fantastic_four_test]=FANTASTIC_FOUR_OK
  [x_men_promos_test]=X_MEN_PROMOS_OK
  [spider_geddon_test]=SPIDER_GEDDON_OK
  [multiverse_test]=MULTIVERSE_OK
  [multiverse_villains_test]=MULTIVERSE_VILLAINS_OK
  [commander_test]=COMMANDER_OK
  [super_villain_test]=SUPER_VILLAIN_OK
  [super_villain_ui_test]=SUPER_VILLAIN_UI_OK
  [interaction_test]=INTERACTION_TEST_OK
  [locations_test]=LOCATIONS_TEST_OK
  [main_menu_test]=MAIN_MENU_OK
  [master_plan_test]=MASTER_PLAN_TEST_OK
  [modes_campaign_test]=MODES_CAMPAIGN_OK
  [match_tools_test]=MATCH_TOOLS_OK
  [planner_bot_test]=PLANNER_BOT_OK
  [menu_screens_test]=MENU_SCREENS_OK
  [mission_effects_test]=MISSION_EFFECTS_OK
  [new_heroes_test]=NEW_HEROES_TEST_OK
  [online_internet_test]=ONLINE_INTERNET_OK
  [online_lobby_test]=ONLINE_LOBBY_OK
  [online_lobby_view_test]=ONLINE_LOBBY_VIEW_OK
  [online_match_test]=ONLINE_MATCH_OK
  [online_rules_test]=ONLINE_RULES_OK
  [online_table_test]=ONLINE_TABLE_OK
  [playback_test]=PLAYBACK_TEST_OK
  [rehearsal_test]=REHEARSAL_OK
  [release_test]=RELEASE_TEST_OK
  [replay_test]=REPLAY_TEST_OK
  [repeat_match_test]=REPEAT_MATCH_OK
  [resource_scope_test]=RESOURCE_SCOPE_OK
  [restart_test]=RESTART_OK
  [selection_scaling_test]=SELECTION_SCALING_OK
  [selection_test]=SELECTION_OK
  [sim_test]=SIM_TEST_OK
  [solo_mode_test]=SOLO_MODE_OK
  [state_codec_test]=STATE_CODEC_OK
  [stats_test]=STATS_TEST_OK
  [sinister_six_test]=SINISTER_SIX_OK
  [sinister_six_ui_test]=SINISTER_SIX_UI_OK
  [ultron_test]=ULTRON_TEST_OK
  [villain_ui_test]=VILLAIN_UI_TEST_OK
  [villains_test]=VILLAINS_TEST_OK
  [wip_features_test]=WIP_FEATURES_OK
  [x_men_test]=X_MEN_OK
  [first_class_test]=FIRST_CLASS_OK
  [x_force_test]=X_FORCE_OK
  [phoenix_five_test]=PHOENIX_FIVE_OK
  [phoenix_five_ui_test]=PHOENIX_FIVE_UI_OK
  [wip_flow_test]=WIP_FLOW_OK
  [bam_hits_test]=BAM_HITS_OK
  [crisis_stage_test]=CRISIS_STAGE_OK
  [holo_hit_test]=HOLO_HIT_OK
  [impact_flow_test]=IMPACT_FLOW_OK
  [table_pick_test]=TABLE_PICK_OK
  [table_setup_test]=TABLE_SETUP_OK
  [wip_rules_test]=WIP_RULES_OK
)
# Default run: every test, plus 200 seeded bot games each for Red Skull and Taskmaster.
DEFAULT=($(printf '%s\n' "${!MARKERS[@]}" | sort) sim_test:red_skull sim_test:taskmaster)
TESTS=("$@")
[ ${#TESTS[@]} -eq 0 ] && TESTS=("${DEFAULT[@]}")

failed=()
for entry in "${TESTS[@]}"; do
  name="${entry%%:*}"
  args=()
  [ "$entry" != "$name" ] && IFS=',' read -r -a args <<< "${entry#*:}"
  marker="${MARKERS[$name]:-}"
  if [ -z "$marker" ] || [ ! -f "tests/$name.gd" ]; then
    echo "Unknown test: $name"; failed+=("$entry"); continue
  fi
  log="$LOG_DIR/${entry//:/-}.log"
  start=$SECONDS
  # A failed assert stops the test script without quitting Godot: stop the run as soon
  # as the log shows a script error instead of waiting for the 300 s limit.
  if [ ${#args[@]} -gt 0 ]; then
    "$GODOT" --headless --path . --script "res://tests/$name.gd" -- "${args[@]}" > "$log" 2>&1 &
  else
    "$GODOT" --headless --path . --script "res://tests/$name.gd" > "$log" 2>&1 &
  fi
  pid=$!
  stopped=""
  while kill -0 "$pid" 2>/dev/null; do
    if grep -Eq "SCRIPT ERROR:|Parse Error:" "$log"; then
      sleep 0.5; kill "$pid" 2>/dev/null; stopped="script error"; break
    fi
    if [ $((SECONDS - start)) -ge 300 ]; then
      kill "$pid" 2>/dev/null; stopped="timeout"; break
    fi
    sleep 0.2
  done
  wait "$pid"
  code=$?
  [ -n "$stopped" ] && echo "Stopped ($stopped)" >> "$log"
  # Godot 4.3's dummy renderer prints this two-line diagnostic while freeing meshes in
  # headless 3D scenes. Ignore exactly that pair; any other error fails the test.
  errors=$(python3 - "$log" <<'PY'
import sys
lines = open(sys.argv[1], encoding="utf-8", errors="replace").read().splitlines()
found, i = [], 0
while i < len(lines):
    line = lines[i].strip()
    if (line == 'ERROR: Parameter "m" is null.' and i + 1 < len(lines)
            and "mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h" in lines[i + 1]):
        i += 2
        continue
    if "SCRIPT ERROR:" in line or "Parse Error:" in line or line.startswith("ERROR:"):
        found.append(line)
    i += 1
print("\n".join(found))
PY
)
  if [ $code -eq 0 ] && [ -z "$errors" ] && grep -Fq "$marker" "$log"; then
    printf 'PASS  %-32s %4ss\n' "$entry" "$((SECONDS - start))"
  else
    printf 'FAIL  %-32s %4ss  (exit %s, log: %s)\n' "$entry" "$((SECONDS - start))" "$code" "$log"
    [ -n "$errors" ] && printf '%s\n' "$errors" | head -n 5 | sed 's/^/      /'
    failed+=("$entry")
  fi
done

if [ ${#failed[@]} -gt 0 ]; then
  echo "Failed: ${failed[*]}"
  exit 1
fi
echo "All ${#TESTS[@]} test runs passed."

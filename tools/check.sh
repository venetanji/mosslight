#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
godot --headless --path godot --import >work/import.log 2>&1
if grep -E 'ERROR:|SCRIPT ERROR' work/import.log; then exit 1; fi
run_test() {
    local name="$1" result="$2"
    shift 2
    local log="work/$name.log"
    local limit=90
    if [[ "$name" == districts_* || "$name" == ecology || "$name" == grove_entries ]]; then limit=180; fi
    timeout "$limit" "$@" |& tee "$log"
    if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL ' "$log"; then exit 1; fi
    grep -Fq "$result" "$log"
}
settings_home="$(mktemp -d "$PWD/work/settings-test.XXXXXXXX")"
for phase in options restore; do
    run_test "settings-$phase" "PASS settings $phase" env XDG_DATA_HOME="$settings_home" \
        godot --fixed-fps 60 --headless --path godot --script res://tests/test_settings.gd -- "$phase"
done
camp_home="$(mktemp -d "$PWD/work/camp-test.XXXXXXXX")"
for phase in loss restart legacy; do
    run_test "camp-$phase" "PASS camp $phase" env XDG_DATA_HOME="$camp_home" \
        godot --fixed-fps 60 --headless --path godot --script res://tests/test_camp.gd -- "$phase"
done
run_test motion "PASS motion for 25 creatures" godot --headless --path godot --script res://tests/test_motion.gd
run_test world "PASS solo replays" godot --fixed-fps 60 --headless --path godot --script res://tests/test_world.gd
run_test party "PASS local party" godot --fixed-fps 60 --headless --path godot --script res://tests/test_party.gd -- --seed=4826
run_test kinship "PASS split-screen attack" godot --fixed-fps 60 --headless --path godot --script res://tests/test_kinship.gd -- --kin --seed=4826
run_test party_codec "PASS shared grove identities" godot --fixed-fps 60 --headless --path godot --script res://tests/test_party_codec.gd
run_test lan_launcher "PASS LAN discovery" godot --headless --path godot --script res://tests/test_lan_launcher.gd
run_test lan_host 'PASS LAN host' godot --headless --path godot --script res://tests/test_lan_host.gd
run_test lan_movement "PASS LAN held inputs" godot --fixed-fps 60 --headless --path godot --script res://tests/test_lan_movement.gd
run_test symbiosis "PASS Horn brace" godot --fixed-fps 60 --headless --path godot --script res://tests/test_symbiosis.gd
run_test symbiosis_geometry "PASS Slime after specialist departure" godot --fixed-fps 60 --headless --path godot --script res://tests/test_symbiosis_geometry.gd
run_test symbiosis_floor "PASS four Slimes, full floor" godot --fixed-fps 60 --headless --path godot --script res://tests/test_symbiosis_floor.gd
tools/test-party-net.sh
run_test expedition 'PASS party expedition' godot --fixed-fps 60 --headless --path godot --script res://tests/test_expedition.gd -- --seed=4826
run_test movement 'PASS jump heights' godot --fixed-fps 60 --headless --path godot --script res://tests/test_movement.gd
run_test forms "PASS absorption lessons" godot --fixed-fps 60 --headless --path godot --script res://tests/test_forms.gd -- --seed=4826 --districts --lesson
run_test chambers "PASS chamber variety" godot --fixed-fps 60 --headless --path godot --script res://tests/test_chambers.gd
run_test ecology "PASS district ecology" godot --fixed-fps 60 --headless --path godot --script res://tests/test_ecology.gd -- --seed=4826 --districts
run_test route_lab "PASS route lab" godot --fixed-fps 60 --headless --path godot --script res://tests/test_route_lab.gd
for view in side top; do
    run_test "route_scene_$view" "PASS route lab scene" godot --fixed-fps 60 --headless --path godot \
        --script res://tests/route_lab.gd -- --seed=4826 --verify-lab "--$view"
done
run_test travel 'PASS hunting on uneven floors' godot --fixed-fps 60 --headless --path godot --script res://tests/test_travel.gd
run_test lanterns 'PASS five lantern quests' godot --fixed-fps 60 --headless --path godot --script res://tests/test_lanterns.gd -- --groves
run_test lantern_walk 'PASS walked the bell route true' godot --fixed-fps 60 --headless --path godot --script res://tests/test_lanterns.gd -- --groves --walk
run_test lantern_sites 'PASS reachable story sites 156 true' godot --fixed-fps 60 --headless --path godot --script res://tests/test_lanterns.gd -- --groves --seeds
run_test lantern_campaign 'PASS composed campaign' godot --fixed-fps 60 --headless --path godot --script res://tests/test_composed.gd -- --groves --lanterns --seed=4826
run_test nightheart "PASS Nightheart" godot --fixed-fps 60 --headless --path godot --script res://tests/test_nightheart.gd
run_test impact "PASS recoil" godot --fixed-fps 60 --headless --path godot --script res://tests/test_impact.gd
run_test atlas 'PASS atlas boss guidance' godot --headless --path godot --script res://tests/test_atlas.gd
run_test abilities "PASS ability recipes" godot --fixed-fps 60 --headless --path godot --script res://tests/test_abilities.gd
run_test market "PASS market placement" godot --fixed-fps 60 --headless --path godot --script res://tests/test_market.gd
run_test routes 'PASS Mosslight routes' godot --fixed-fps 60 --headless --path godot --script res://tests/test_mosslight.gd
run_test composition 'PASS campaign geometry' godot --fixed-fps 60 --headless --path godot --script res://tests/test_campaign_geometry.gd
run_test regional 'PASS regional geometry' godot --fixed-fps 60 --headless --path godot --script res://tests/test_regional_geometry.gd
for view in side top; do
    run_test "groves_$view" 'PASS groves' godot --fixed-fps 60 --headless --path godot \
        --script res://tests/test_groves.gd -- --seed=1002 --groves "--$view-only"
    run_test "districts_$view" 'PASS districts' godot --fixed-fps 60 --headless --path godot \
        --script res://tests/test_districts.gd -- --seed=4826 --districts "--$view-only"
    run_test "spring_$view" 'PASS Western Spring' godot --fixed-fps 60 --headless --path godot \
        --script res://tests/test_western_spring.gd -- --seed=1002 --regions "--$view-only"
    run_test "campaign_$view" 'PASS composed campaign' godot --fixed-fps 60 --headless --path godot \
        --script res://tests/test_composed.gd -- --seed=4826 --routes "--$view-only"
done
run_test input 'PASS controller events' xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_mosslight.gd
run_test render_motion "PASS 120 distinct travel poses" xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 144 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_motion.gd
run_test rescue "PASS rescue body" xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_rescue.gd
run_test party_attacks "PASS seven visible remote weapons" xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_party_attacks.gd
run_test environment "PASS wall clipping" xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_environment.gd
run_test landscapes "PASS 20 distinct regional masks" xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_landscapes.gd
run_test grove_entries "PASS 30 paired district sites and 30 puzzle entries and returns" xvfb-run -a -s '-screen 0 1280x800x24' env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 \
    godot --fixed-fps 60 --display-driver x11 --audio-driver Dummy --path godot --script res://tests/verify_landscapes.gd -- --groves
save_home="$(mktemp -d "$PWD/work/save-test.XXXXXXXX")"
for phase in easy normal hard journal terrain storage expedition migration composed western districts groves; do
    run_test "save-$phase" "PASS checkpoint $phase" env XDG_DATA_HOME="$save_home" \
        godot --fixed-fps 60 --headless --path godot --script res://tests/test_checkpoints.gd -- "$phase"
done

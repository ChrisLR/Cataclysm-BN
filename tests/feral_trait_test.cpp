#include "avatar.h"
#include "calendar.h"
#include "catch/catch.hpp"
#include "coordinates.h"
#include "map_helpers.h"
#include "monster.h"
#include "mtype.h"
#include "npc.h"
#include "player_helpers.h"
#include "state_helpers.h"
#include "type_id.h"

namespace {

const auto trait_prof_feral = trait_id("PROF_FERAL");
const auto trait_prof_berserk = trait_id("PROF_BERSERK");
const auto effect_infighting = efftype_id("feral_infighting_punishment");
const auto monster_pos = tripoint_bub_ms(65, 60, 0);
const auto npc_pos = tripoint_bub_ms(60, 65, 0);

} // namespace

/// A feral survivor is accepted by the undead until infighting turns them away.
/// Compares the attitude of a zombie before the trait, with it, and under the punishment effect.
TEST_CASE("feral_survivor_is_accepted_by_undead", "[feral][monster][mutation]") {
    clear_all_state();
    auto& you = get_avatar();
    auto& zombie = spawn_test_monster("mon_zombie", monster_pos);

    CHECK(zombie.attitude(&you) == MATT_ATTACK);

    you.set_mutation(trait_prof_feral);
    CHECK(zombie.attitude(&you) == MATT_FRIEND);

    you.add_effect(effect_infighting, 6_hours);
    CHECK(zombie.attitude(&you) == MATT_ATTACK);
}

/// Wildlife never ignores a feral survivor: it attacks, or flees if it is very timid.
/// Sets the anger of a deer by hand to reach both results.
TEST_CASE("feral_survivor_provokes_wildlife", "[feral][monster][mutation]") {
    clear_all_state();
    auto& you = get_avatar();
    auto& deer = spawn_test_monster("mon_deer", monster_pos);
    REQUIRE(deer.has_flag(MF_ANIMAL));
    deer.morale = 0;
    deer.anger = 0;
    CHECK(deer.attitude(&you) != MATT_ATTACK);

    you.set_mutation(trait_prof_feral);
    CHECK(deer.attitude(&you) == MATT_ATTACK);
    deer.anger = -50;
    CHECK(deer.attitude(&you) == MATT_FLEE);
}

/// Every NPC treats a feral survivor as an enemy, whatever their opinion was.
TEST_CASE("feral_survivor_is_hated_by_npcs", "[feral][npc][mutation]") {
    clear_all_state();
    auto& you = get_avatar();
    auto& guy = spawn_npc(npc_pos, "test_talker");
    REQUIRE_FALSE(guy.guaranteed_hostile());

    you.set_mutation(trait_prof_feral);
    CHECK(guy.guaranteed_hostile());
}

/// The hostility of the living and the truce with the undead are separate trait flags.
/// Uses a trait that has the first without the second, and checks that both sides are enemies.
TEST_CASE("hostility_flags_are_independent", "[feral][monster][npc][mutation]") {
    clear_all_state();
    auto& you = get_avatar();
    auto& zombie = spawn_test_monster("mon_zombie", monster_pos);
    auto& guy = spawn_npc(npc_pos, "test_talker");

    you.set_mutation(trait_prof_berserk);
    CHECK(zombie.attitude(&you) == MATT_ATTACK);
    CHECK(guy.guaranteed_hostile());
}

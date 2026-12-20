#include "game/study_requirement.h"

#include "character.h"
#include "debug.h"
#include "json.h"
#include "mutation.h"
#include "utils/generic_factory.h"

#include <algorithm>

void study_requirement_data::deserialize(JsonIn& jsin) {
    const auto jo = jsin.get_object();
    mandatory(jo, false, "effects", effects);
    mandatory(jo, false, "message", message);
}

auto study_requirement_data::check(const trait_id& owner) const -> void {
    for (const auto& id : effects) {
        if (!id.is_valid()) {
            debugmsg("mutation %s study_requirement refers to undefined effect %s", owner, id);
        }
    }
}

auto study_requirement::find_unmet(const Character& who) -> const study_requirement_data* {
    for (const auto& mut : who.get_mutations()) {
        const auto& requirement = mut->study_requirement;
        const auto is_met =
            !requirement || std::ranges::any_of(requirement->effects, [&who](const efftype_id& id) {
                return who.has_effect(id);
            });
        if (!is_met) { return &*requirement; }
    }
    return nullptr;
}

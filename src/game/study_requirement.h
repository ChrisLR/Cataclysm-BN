#pragma once

#include "translations.h"
#include "type_id.h"

#include <vector>

class Character;
class JsonIn;

/// Data of the `study_requirement` field of a mutation.
/// The character can study skill books only under one of `effects`.
struct study_requirement_data {
    std::vector<efftype_id> effects;
    /// Why the character cannot study without them.
    translation message;

    void deserialize(JsonIn& jsin);
    /// Reports references to effects that do not exist.
    auto check(const trait_id& owner) const -> void;
};

namespace study_requirement {

/// The first study requirement that `who` does not meet, or nullptr if `who` can study.
auto find_unmet(const Character& who) -> const study_requirement_data*;

} // namespace study_requirement

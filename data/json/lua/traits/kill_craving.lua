--- Traits that make the character kill humans regularly or deteriorate.
local M = {}

---@class KillCraving
---@field sated_effect EffectTypeId Effect that shows that the craving is satisfied
---@field initial TimeDuration How long a new character is satisfied
---@field npc TimeDuration Satisfaction from the kill of an NPC
---@field human TimeDuration Satisfaction from the kill of a living human monster
---@field feral TimeDuration Satisfaction from the kill of a feral human
---@field undead? TimeDuration Satisfaction from the kill of any undead. Without it they do not count
---@field feral_punishment? KillCravingPunishment

---@class KillCravingPunishment
---@field effect EffectTypeId
---@field duration TimeDuration
---@field one_in integer The punishment follows one feral kill in this many, on average

local effect_lucidity = EffectTypeId.new("feral_killed_recently")
local effect_infighting = EffectTypeId.new("feral_infighting_punishment")
local effect_adrenaline = EffectTypeId.new("adrenaline")
local effect_attention = EffectTypeId.new("attention")
local effect_bleed = EffectTypeId.new("bleed")
local effect_blind = EffectTypeId.new("blind")
local effect_shakes = EffectTypeId.new("shakes")
local effect_stunned = EffectTypeId.new("stunned")
local morale_feeling_bad = MoraleTypeDataId.new("morale_feeling_bad")
local part_head = BodyPartTypeId.new("head")
local species_zombie = SpeciesTypeId.new("ZOMBIE")
local faction_zombie = MonsterFactionId.new("zombie")

---@type { trait: MutationBranchId, craving: KillCraving }[]
local cravings = {}

--- Gives a trait a kill craving. Mods can call this for their own traits.
---@param trait_id string
---@param craving KillCraving
function M.register(trait_id, craving)
  cravings[#cravings + 1] = { trait = MutationBranchId.new(trait_id), craving = craving }
end

M.register("PROF_FERAL", {
  sated_effect = effect_lucidity,
  initial = TimeDuration.from_days(3),
  npc = TimeDuration.from_days(7),
  human = TimeDuration.from_days(3),
  feral = TimeDuration.from_hours(6),
  feral_punishment = { effect = effect_infighting, duration = TimeDuration.from_hours(6), one_in = 3 },
})

M.register("PROF_BERSERK", {
  sated_effect = effect_lucidity,
  initial = TimeDuration.from_days(3),
  npc = TimeDuration.from_days(7),
  human = TimeDuration.from_days(3),
  feral = TimeDuration.from_hours(6),
  undead = TimeDuration.from_hours(6),
})

---@param who Character
---@return KillCraving[]
local function cravings_of(who)
  local found = {}
  for _, entry in ipairs(cravings) do
    if who:has_trait(entry.trait) then found[#found + 1] = entry.craving end
  end
  return found
end

---@param chance integer
---@return boolean
local function one_in(chance) return gapi.rng(1, chance) == 1 end

---@param who Character
---@param kind MsgType
---@param text string
local function tell(who, kind, text)
  if who:is_avatar() then gapi.add_msg(kind, text) end
end

---@param killer Creature?
---@param victim_kind "npc"|"human"|"feral"|"undead"
local function satisfy(killer, victim_kind)
  local who = killer and killer:as_character()
  if not who then return end
  for _, craving in ipairs(cravings_of(who)) do
    local duration = craving[victim_kind]
    if duration then
      if not who:has_effect(craving.sated_effect) then
        tell(who, MsgType.good, locale.gettext("The voices in your head quiet down a bit."))
      end
      who:add_effect(craving.sated_effect, duration)
    end

    local punishment = craving.feral_punishment
    if victim_kind == "feral" and punishment and one_in(punishment.one_in) then
      tell(
        who,
        MsgType.bad,
        locale.gettext("The rush of blood seems to drive off the smell of decay for a moment.")
      )
      who:add_effect(punishment.effect, punishment.duration)
    end
  end
end

---@param params { mon: Monster, killer: Creature? }
function M.on_mon_death(params)
  local mon = params.mon
  if not params.killer or mon:is_hallucination() then return end
  if mon:in_species(species_zombie) then
    satisfy(params.killer, "undead")
  elseif mon:has_flag(MonsterFlag.HUMAN) then
    satisfy(params.killer, mon.faction:str_id():str() == faction_zombie:str() and "feral" or "human")
  end
end

---@param params { char: Character, killer: Creature? }
function M.on_character_death(params)
  local victim = params.char
  if not params.killer or not victim:is_npc() or victim:is_hallucination() then return end
  satisfy(params.killer, "npc")
end

function M.on_game_started()
  local you = gapi.get_avatar()
  for _, craving in ipairs(cravings_of(you)) do
    you:add_effect(craving.sated_effect, craving.initial)
  end
end

---@param who Character
---@param asleep boolean
local function suffer_sickness(who, asleep)
  who:mod_healthy_mod(-50, -500)
  if asleep then
    tell(who, MsgType.bad, locale.gettext("You feel a bit queasy in your sleep."))
  else
    tell(who, MsgType.bad, locale.gettext("You feel as if your insides are rotting away."))
    who:vomit()
  end
  if not one_in(3) then return end
  if asleep then
    tell(who, MsgType.bad, locale.gettext("You wake up bloody for some reason."))
    who:wake_up()
  else
    tell(who, MsgType.bad, locale.gettext("Blood starts leaking from your eyes and nose."))
  end
  who:add_effect(effect_bleed, TimeDuration.from_minutes(10), part_head)
  who:add_effect(effect_blind, TimeDuration.from_seconds(gapi.rng(1, 30)))
end

---@param who Character
---@param asleep boolean
local function suffer_exhaustion(who, asleep)
  who:mod_fatigue(gapi.rng(5, 10))
  who:set_stamina(who:get_stamina() // gapi.rng(3, 8))
  if asleep then
    tell(who, MsgType.bad, locale.gettext("You stir restlessly in your sleep."))
  else
    tell(who, MsgType.bad, locale.gettext("Your head aches as a wave of exhaustion passes through you."))
    who:mod_pain(gapi.rng(10, 25))
  end
end

---@param who Character
---@param asleep boolean
local function suffer_panic(who, asleep)
  local rush = TimeDuration.from_seconds(gapi.rng(180, 300))
  if asleep then
    if one_in(4) then
      tell(who, MsgType.bad, locale.gettext("You have a vivid nightmare that almost wakes you up."))
      return
    end
    tell(who, MsgType.bad, locale.gettext("You jolt awake in a panic attack!"))
    who:wake_up()
    rush = TimeDuration.from_seconds(gapi.rng(60, 120))
  else
    tell(who, MsgType.bad, locale.gettext("A pang of terror stirs your fight-or-flight response!"))
  end
  who:add_effect(effect_adrenaline, rush)
  who:mod_stim(gapi.rng(5, 10))
  who:add_morale(morale_feeling_bad, -5, -25, TimeDuration.from_minutes(10), TimeDuration.from_minutes(3), true)
end

---@param who Character
---@param asleep boolean
local function suffer_judgement(who, asleep)
  who:add_effect(effect_attention, TimeDuration.from_seconds(gapi.rng(3 * 3600, 6 * 3600)), nil, gapi.rng(1, 4))
  if asleep then
    tell(
      who,
      MsgType.bad,
      locale.gettext("You have a vivid nightmare about being deemed unworthy by a higher power.")
    )
  else
    tell(
      who,
      MsgType.bad,
      locale.gettext("You feel like something is judging you from afar, leaving your head spinning.")
    )
    who:add_effect(effect_shakes, TimeDuration.from_minutes(5))
    who:add_effect(effect_stunned, TimeDuration.from_turns(gapi.rng(1, 10)))
  end
end

local withdrawals = { suffer_sickness, suffer_exhaustion, suffer_panic, suffer_judgement }

--- Runs every 4 hours. One random side effect for each craving that is not satisfied.
function M.on_tick()
  local you = gapi.get_avatar()
  for _, craving in ipairs(cravings_of(you)) do
    if not you:has_effect(craving.sated_effect) then
      withdrawals[gapi.rng(1, #withdrawals)](you, you:in_sleep_state())
    end
  end
end

return M

local Core = unpack(select(2, ...))

Core.StunMetersSpellGroups = {
    { key = "stun", name = "Stuns" },
    { key = "incapacitate", name = "Incapacitations" },
    { key = "disorient", name = "Disorients" },
    { key = "fear", name = "Fears and horrors" },
    { key = "silence", name = "Silences" },
    { key = "disarm", name = "Disarms" },
    { key = "root", name = "Roots" },
    { key = "slow", name = "Movement slows" },
}

local bySpellID = {}
local families = {}
Core.StunMetersSpells = bySpellID
Core.StunMetersSpellFamilies = families

local function Register(class, name, category, ...)
    local ids = { ... }
    local family = { id = ids[1], ids = ids, class = class, name = name, category = category }
    families[#families + 1] = family
    for _, spellID in ipairs(ids) do
        assert(not bySpellID[spellID], "Duplicate Stun Meters spell ID: " .. spellID)
        bySpellID[spellID] = family
    end
end

-- Aura IDs for known ranks and variants. Categories describe the effect in the
-- display; they do not encode shared diminishing returns or aura duration.
-- The client's crowd-control filter can recognize effects beyond this catalog.
Register("ROGUE", "Cheap Shot", "stun", 1833)
Register("ROGUE", "Kidney Shot", "stun", 408, 8643)
Register("ROGUE", "Gouge", "incapacitate", 1776, 1777, 8629, 11285, 11286)
Register("ROGUE", "Sap", "incapacitate", 6770, 2070, 11297)
Register("ROGUE", "Blind", "disorient", 2094)
Register("ROGUE", "Silenced - Improved Kick", "silence", 18425)
Register("ROGUE", "Riposte", "disarm", 14251)
Register("ROGUE", "Crippling Poison", "slow", 3409, 11201)

Register("DRUID", "Bash", "stun", 5211, 6798, 8983)
Register("DRUID", "Pounce", "stun", 9005, 9823, 9827)
Register("DRUID", "Starfire Stun", "stun", 16922)
Register("DRUID", "Hibernate", "incapacitate", 2637, 18657, 18658)
Register("DRUID", "Entangling Roots", "root", 339, 1062, 5195, 5196, 9852, 9853)
Register("DRUID", "Nature's Grasp", "root", 19975, 19974, 19973, 19972, 19971, 19970)
Register("DRUID", "Feral Charge Effect", "root", 45334)

Register("HUNTER", "Intimidation", "stun", 24394)
Register("HUNTER", "Improved Concussive Shot", "stun", 19410)
Register("HUNTER", "Freezing Trap", "incapacitate", 3355, 14308, 14309)
Register("HUNTER", "Wyvern Sting", "incapacitate", 19386, 24132, 24133)
Register("HUNTER", "Scatter Shot", "disorient", 19503)
Register("HUNTER", "Scare Beast", "fear", 1513, 14326, 14327)
Register("HUNTER", "Counterattack", "root", 19306, 20909, 20910)
Register("HUNTER", "Improved Wing Clip", "root", 19229)
Register("HUNTER", "Concussive Shot", "slow", 5116)
Register("HUNTER", "Wing Clip", "slow", 2974, 14267, 14268)
Register("HUNTER", "Frost Trap Aura", "slow", 13810)

Register("MAGE", "Impact", "stun", 12355)
Register("MAGE", "Polymorph", "incapacitate", 118, 12824, 12825, 12826, 28271, 28272)
Register("MAGE", "Silenced - Improved Counterspell", "silence", 18469)
Register("MAGE", "Frost Nova", "root", 122, 865, 6131, 10230)
Register("MAGE", "Frostbite", "root", 12494)
Register("MAGE", "Frostbolt", "slow", 116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304)
Register("MAGE", "Cone of Cold", "slow", 120, 8492, 10159, 10160, 10161)
Register("MAGE", "Blast Wave", "slow", 11113, 13018, 13019, 13020, 13021)

Register("PALADIN", "Hammer of Justice", "stun", 853, 5588, 5589, 10308)
Register("PALADIN", "Seal of Justice Stun", "stun", 20170)
Register("PALADIN", "Repentance", "incapacitate", 20066)
Register("PALADIN", "Turn Undead", "fear", 2878, 5627, 10326)

Register("PRIEST", "Blackout", "stun", 15269)
Register("PRIEST", "Shackle Undead", "incapacitate", 9484, 9485, 10955)
Register("PRIEST", "Mind Control", "disorient", 605, 10911, 10912)
Register("PRIEST", "Psychic Scream", "fear", 8122, 8124, 10888, 10890)
Register("PRIEST", "Silence", "silence", 15487)
Register("PRIEST", "Mind Flay", "slow", 15407, 17311, 17312, 17313, 17314, 18807)

Register("SHAMAN", "Stoneclaw Stun", "stun", 39796)
Register("SHAMAN", "Frost Shock", "slow", 8056, 8058, 10472, 10473)
Register("SHAMAN", "Earthbind", "slow", 3600)
Register("SHAMAN", "Frostbrand Attack", "slow", 8034, 8037, 10458, 16352, 16353)

Register("WARLOCK", "Pyroclasm", "stun", 18093)
Register("WARLOCK", "Banish", "incapacitate", 710, 18647)
Register("WARLOCK", "Seduction", "incapacitate", 6358)
Register("WARLOCK", "Fear", "fear", 5782, 6213, 6215)
Register("WARLOCK", "Howl of Terror", "fear", 5484, 17928)
Register("WARLOCK", "Death Coil", "fear", 6789, 17925, 17926)
Register("WARLOCK", "Spell Lock", "silence", 24259)
Register("WARLOCK", "Curse of Exhaustion", "slow", 18223)

Register("WARRIOR", "Charge Stun", "stun", 7922)
Register("WARRIOR", "Concussion Blow", "stun", 12809)
Register("WARRIOR", "Intercept Stun", "stun", 20253, 20614, 20615)
Register("WARRIOR", "Revenge Stun", "stun", 12798)
Register("WARRIOR", "Intimidating Shout", "fear", 5246, 20511)
Register("WARRIOR", "Disarm", "disarm", 676)
Register("WARRIOR", "Improved Hamstring", "root", 23694)
Register("WARRIOR", "Hamstring", "slow", 1715, 7372, 7373)
Register("WARRIOR", "Piercing Howl", "slow", 12323)

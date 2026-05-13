local _, addon = ...

local function add(registry, name, duration)
    registry[string.lower(name)] = duration
end

function addon:InitializeSpellRegistry()
    self.spellDurations = {}
    local r = self.spellDurations

    -- Warlock
    add(r, "Corruption", 18)
    add(r, "Curse of Agony", 24)
    add(r, "Curse of Doom", 60)
    add(r, "Curse of the Elements", 300)
    add(r, "Curse of Weakness", 120)
    add(r, "Curse of Tongues", 30)
    add(r, "Curse of Exhaustion", 12)
    add(r, "Unstable Affliction", 15)
    add(r, "Siphon Life", 30)
    add(r, "Immolate", 15)
    add(r, "Shadowflame", 8)
    add(r, "Haunt", 12)
    add(r, "Seed of Corruption", 18)

    -- Druid
    add(r, "Moonfire", 12)
    add(r, "Insect Swarm", 12)
    add(r, "Rake", 9)
    add(r, "Rip", 16)
    add(r, "Lacerate", 15)
    add(r, "Faerie Fire", 300)
    add(r, "Faerie Fire (Feral)", 300)

    -- Priest
    add(r, "Shadow Word: Pain", 18)
    add(r, "Vampiric Touch", 15)
    add(r, "Devouring Plague", 24)

    -- Mage
    add(r, "Living Bomb", 12)
    add(r, "Pyroblast", 12)
    add(r, "Ignite", 4)

    -- Rogue
    add(r, "Rupture", 16)
    add(r, "Garrote", 18)
    add(r, "Deadly Poison", 12)

    -- Hunter
    add(r, "Serpent Sting", 15)
    add(r, "Black Arrow", 15)
    add(r, "Explosive Shot", 2)

    -- Shaman
    add(r, "Flame Shock", 18)

    -- Warrior
    add(r, "Rend", 15)
    add(r, "Deep Wounds", 6)

    if self.db and type(self.db.customDurations) == "table" then
        for name, duration in pairs(self.db.customDurations) do
            if type(name) == "string" and tonumber(duration) then
                add(r, name, tonumber(duration))
            end
        end
    end
end

function addon:GetRegisteredDuration(spellName)
    if not spellName then
        return nil
    end
    if self.spellDurations then
        return self.spellDurations[string.lower(spellName)]
    end
    return nil
end

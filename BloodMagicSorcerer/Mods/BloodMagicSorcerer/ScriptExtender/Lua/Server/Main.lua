-- Blood Magic Sorcerer server logic.
-- HP-for-resource choices, kill heals, Blood Sense, and similar rules are not
-- expressible in stats alone.

local SORCERER = "784001e2-c96d-4153-beb6-2adbef5abc92"
local BLOODLESS_TAGS = {
    "33c625aa-6982-4c27-904f-e47029a9b140", -- UNDEAD
    "22e5209c-eaeb-40dc-b6ef-a371794110c2", -- CONSTRUCT
    "196351e2-ff25-4e2b-8560-222ac6b94a54", -- ELEMENTAL
    "92f9e66f-630d-4249-b936-c3dc1ae2b337", -- OOZE
    "125b3d94-3997-4fc4-8211-1768b67dbe4a", -- PLANT
    "3def9d73-7c73-487b-8111-d1df1dce076e", -- GHOST
}

local pendingSiphon = {}
local frenzyTarget = {}
local lastSpell = {}
local spBefore = {}
local metamagicAtCast = {}
local shroudOwners = {}

local TOGGLE_STATUS = {
    FT_BloodMagic = "FT_BLOOD_MAGIC",
    FT_BloodSiphon = "FT_BLOOD_SIPHON",
    FT_BloodPulse = "FT_BLOOD_PULSE",
    FT_BloodFrenzy = "FT_BLOOD_FRENZY_TOGGLE",
    FT_Hemomancer = "FT_HEMOMANCER",
}

local METAMAGIC = {
    "Metamagic_Careful",
    "Metamagic_Distant",
    "Metamagic_Extended",
    "Metamagic_Heightened",
    "Metamagic_Quickened",
    "Metamagic_Subtle",
    "Metamagic_Twinned",
    "Metamagic_Empowered",
}

local function entity(guid)
    local ok, e = pcall(Ext.Entity.Get, guid)
    if ok then return e end
    return nil
end

local function guidOf(ent)
    if not ent then return nil end
    if ent.Uuid and ent.Uuid.EntityUuid then
        return ent.Uuid.EntityUuid
    end
    return nil
end

local function hasPassive(char, passive)
    return Osi.HasPassive(char, passive) == 1
end

local function passiveIsOn(char, passive)
    if not hasPassive(char, passive) then
        return false
    end
    local e = entity(char)
    local ok, container = pcall(function()
        if not e then return nil end
        return e.PassiveContainer or (e.GetComponent and e:GetComponent("PassiveContainer"))
    end)
    if not ok or not container or not container.Passives then
        return false
    end
    for _, p in pairs(container.Passives) do
        local id = p.PassiveId or p.Passive or p.Id
        if id == passive then
            return p.ToggledOn == true or p.ToggledOn == 1
        end
    end
    return false
end

local function isToggled(char, passive)
    local status = TOGGLE_STATUS[passive]
    if status then
        return hasPassive(char, passive) and Osi.HasActiveStatus(char, status) == 1
    end
    return passiveIsOn(char, passive)
end

local function metamagicActive(char)
    for _, passive in ipairs(METAMAGIC) do
        if passiveIsOn(char, passive) then
            return true
        end
    end
    return false
end

local function statContains(value, needle)
    local kind = type(value)
    if kind == "string" then
        return value:find(needle, 1, true) ~= nil
    end
    if kind == "table" then
        for key, child in pairs(value) do
            if statContains(key, needle) or statContains(child, needle) then
                return true
            end
        end
    end
    return false
end

local function sorcererLevel(char)
    local e = entity(char)
    if e and e.Classes and e.Classes.Classes then
        for _, c in pairs(e.Classes.Classes) do
            if tostring(c.ClassUUID) == SORCERER then
                return c.Level or 1
            end
        end
    end
    return Osi.GetLevel(char) or 1
end

local function chaScore(char)
    return Osi.GetAbility(char, "Charisma") or 10
end

local function chaMod(char)
    return math.max(1, math.floor((chaScore(char) - 10) / 2))
end

local function hp(char)
    return Osi.GetHitpoints(char) or 0
end

local function maxHp(char)
    return Osi.GetMaxHitpoints(char) or 1
end

local function canPay(char, cost)
    return cost > 0 and (hp(char) - cost) > 0
end

local function payHp(char, cost)
    if cost <= 0 then return true end
    if not canPay(char, cost) then
        return false
    end
    Osi.SetHitpoints(char, hp(char) - cost)
    return true
end

local function healHp(char, amount)
    if amount <= 0 then return end
    Osi.SetHitpoints(char, math.min(maxHp(char), hp(char) + amount))
end

local function resource(char, name, level)
    local ok, value = pcall(Osi.GetActionResourceValuePersonal, char, name, level or 0)
    if ok and value then return value end
    return 0
end

local function addResource(char, name, amount, level)
    if amount == 0 then return end
    Osi.AddBoosts(char, string.format("ActionResource(%s,%s,%s)", name, amount, level or 0), "", "")
end

local function spellStat(spell)
    local ok, stat = pcall(Ext.Stats.Get, spell)
    if ok then return stat end
    return nil
end

local function spellSlotLevel(spell)
    local stat = spellStat(spell)
    if not stat then return 0 end
    local costs = stat.UseCosts
    if type(costs) == "string" then
        local level = costs:match("SpellSlot:(%d+)") or costs:match("Level(%d+)SpellSlot")
        if level then return tonumber(level) end
        if costs:find("SpellSlotsGroup") or costs:find("SpellSlot") then
            return tonumber(stat.Level) or 0
        end
        return 0
    end
    if statContains(costs, "SpellSlot") or statContains(costs, "SpellSlotsGroup") then
        return tonumber(stat.Level) or 0
    end
    return 0
end

local function isSpell(spell)
    local ok, flag = pcall(Osi.SpellHasSpellFlag, spell, "IsSpell")
    if ok and flag == 1 then return true end
    local stat = spellStat(spell)
    return stat ~= nil
end

local function isDamagingSpell(spell)
    local stat = spellStat(spell)
    if not stat then return false end
    return statContains(stat.SpellProperties, "DealDamage")
        or statContains(stat.SpellSuccess, "DealDamage")
        or statContains(stat.SpellRoll, "Attack")
end

local function belowHalf(char)
    return hp(char) * 2 < maxHp(char)
end

local function siphonCost(char, slotLevel, spell)
    local cost = 5 * slotLevel
    if hasPassive(char, "FT_BloodSpells") and spell == "Target_VampiricTouch" then
        cost = math.floor(cost / 2)
    end
    -- Level 1: while below half HP, Hemomancer/Blood Siphon HP costs are halved.
    -- Level 18: empowered Hemomancer casts keep an unreduced HP cost.
    if hasPassive(char, "FT_BloodSacrifice") and belowHalf(char) and not isToggled(char, "FT_Hemomancer") then
        cost = math.max(1, math.floor(cost / 2))
    end
    return math.max(1, cost)
end

local function hemomancerBonus(spellLevel)
    if spellLevel <= 0 then return 0 end
    if spellLevel <= 3 then return spellLevel end
    if spellLevel <= 6 then return spellLevel * 2 end
    return spellLevel * 3
end

local function hasBlood(char)
    for _, tag in ipairs(BLOODLESS_TAGS) do
        if Osi.IsTagged(char, tag) == 1 then
            return false
        end
    end
    return true
end

local function nearbyCharacters(center, radius)
    local found = {}
    local src = entity(center)
    if not src or not src.Transform then
        return found
    end
    local pos = src.Transform.Transform.Translate
    local ok, ents = pcall(Ext.Entity.GetAllEntitiesWithComponent, "ServerCharacter")
    if not ok or not ents then
        return found
    end
    for _, ent in pairs(ents) do
        local guid = guidOf(ent)
        if guid and guid ~= center and ent.Transform then
            local t = ent.Transform.Transform.Translate
            local dx, dy, dz = pos[1] - t[1], pos[2] - t[2], pos[3] - t[3]
            local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
            if dist <= radius and Osi.IsDead(guid) ~= 1 then
                table.insert(found, guid)
            end
        end
    end
    return found
end

local function refreshCharges(char)
    if hasPassive(char, "FT_BloodFrenzy") then
        local want = chaScore(char)
        local have = resource(char, "FT_BloodFrenzyCharge", 0)
        if have < want then
            addResource(char, "FT_BloodFrenzyCharge", want - have, 0)
        end
    end
    if hasPassive(char, "FT_BloodShroud") then
        local want = chaScore(char)
        local have = resource(char, "FT_BloodShroudCharge", 0)
        if have < want then
            addResource(char, "FT_BloodShroudCharge", want - have, 0)
        end
    end
    if hasPassive(char, "FT_BloodMist") then
        local have = resource(char, "FT_BloodMistCharge", 0)
        if have < 1 then
            addResource(char, "FT_BloodMistCharge", 1, 0)
        end
    end
end

local function captureSp(caster)
    if spBefore[caster] == nil then
        spBefore[caster] = resource(caster, "SorceryPoint", 0)
    end
    if metamagicAtCast[caster] == nil then
        metamagicAtCast[caster] = metamagicActive(caster)
    end
end

local function syncToggleStatuses(char)
    if not char then return end
    for passive, status in pairs(TOGGLE_STATUS) do
        local on = hasPassive(char, passive) and passiveIsOn(char, passive)
        local active = Osi.HasActiveStatus(char, status) == 1
        if on and not active then
            Osi.ApplyStatus(char, status, -1.0, 1, char)
        end
    end
end

local function onUsingSpell(caster, spell)
    if not caster or not spell then return end
    syncToggleStatuses(caster)
    lastSpell[caster] = spell
    if isToggled(caster, "FT_BloodSiphon") then
        local slot = spellSlotLevel(spell)
        if slot > 0 then
            local unused = resource(caster, "SpellSlot", slot)
            local cost = siphonCost(caster, slot, spell)
            pendingSiphon[caster] = {
                spell = spell,
                slot = slot,
                cost = cost,
                unused = unused,
                canPay = canPay(caster, cost) and unused >= 0,
            }
        end
    end
end

local function settleSiphon(caster, spell)
    local pending = pendingSiphon[caster]
    pendingSiphon[caster] = nil
    if not pending or pending.spell ~= spell then
        return
    end
    -- The engine already required and spent a slot. Refund it after a successful HP payment.
    addResource(caster, "SpellSlot", 1, pending.slot)
    if pending.canPay and payHp(caster, pending.cost) then
        return
    end
    Osi.ShowNotification(caster, "Blood Siphon failed: not enough hit points or no unused slot.")
end

local function settleMetamagic(caster, spell)
    local before = spBefore[caster]
    local metamagic = metamagicAtCast[caster]
    spBefore[caster] = nil
    metamagicAtCast[caster] = nil
    if not isToggled(caster, "FT_BloodMagic") then return end
    if before == nil then return end
    local after = resource(caster, "SorceryPoint", 0)
    local spent = before - after
    if spent <= 0 then return end
    if not metamagic and not (spell and tostring(spell):find("Metamagic")) then return end
    local cost = spent * 2
    if canPay(caster, cost) then
        addResource(caster, "SorceryPoint", spent, 0)
        payHp(caster, cost)
    else
        Osi.ShowNotification(caster, "Blood Magic cannot pay hit points without reaching 0.")
    end
end

Ext.Osiris.RegisterListener("UsingSpell", 5, "after", function(caster, spell)
    captureSp(caster)
    onUsingSpell(caster, spell)
end)

Ext.Osiris.RegisterListener("UsingSpellOnTarget", 6, "after", function(caster, target, spell)
    captureSp(caster)
    onUsingSpell(caster, spell)
    if spell == "Target_FT_BloodTransfusion" then
        local amount = sorcererLevel(caster)
        if canPay(caster, amount) then
            payHp(caster, amount)
            healHp(target, amount)
        else
            Osi.ShowNotification(caster, "Blood Transfusion cannot reduce you to 0 hit points.")
        end
    end
end)

Ext.Osiris.RegisterListener("CastedSpell", 5, "after", function(caster, spell)
    syncToggleStatuses(caster)
    settleSiphon(caster, spell)
    settleMetamagic(caster, spell)

    if isToggled(caster, "FT_BloodPulse") and isDamagingSpell(spell) then
        local selfCost = math.floor(sorcererLevel(caster) / 2)
        if selfCost == 0 or canPay(caster, selfCost) then
            if selfCost > 0 then payHp(caster, selfCost) end
        end
    end

    if spell == "Shout_FT_BloodForSorcery" then
        local current = resource(caster, "SorceryPoint", 0)
        local cap = sorcererLevel(caster)
        if current >= cap then
            Osi.ShowNotification(caster, "Sorcery points are already at maximum.")
        elseif canPay(caster, 5) then
            payHp(caster, 5)
            addResource(caster, "SorceryPoint", 1, 0)
        else
            Osi.ShowNotification(caster, "Blood for Sorcery cannot bring you to 0 hit points.")
        end
    elseif spell == "Shout_FT_BloodAlacrity" then
        local cost = sorcererLevel(caster)
        if canPay(caster, cost) then
            payHp(caster, cost)
        else
            Osi.RemoveStatus(caster, "DASH", caster)
            Osi.RemoveStatus(caster, "DISENGAGE", caster)
            Osi.ShowNotification(caster, "Blood Alacrity cannot bring you to 0 hit points.")
        end
    elseif spell == "Shout_FT_BloodSense" then
        local count = 0
        for _, guid in ipairs(nearbyCharacters(caster, 18.0)) do
            if hasBlood(guid) then
                count = count + 1
            end
        end
        Osi.ShowNotification(caster, "Blood Sense: " .. tostring(count) .. " creatures with blood within 18 m.")
    elseif spell == "Shout_FT_BloodShroud" then
        shroudOwners[caster] = true
        refreshCharges(caster)
    elseif spell == "Shout_FT_BloodMist" then
        refreshCharges(caster)
    end
end)

Ext.Osiris.RegisterListener("KilledBy", 4, "after", function(defender, attackOwner, attacker, storyActionID)
    local killer = attackOwner or attacker
    if not killer then return end
    if hasPassive(killer, "FT_BloodSacrifice") then
        local spell = lastSpell[killer]
        if spell and isSpell(spell) then
            healHp(killer, sorcererLevel(killer))
        end
    end
    if hasPassive(killer, "FT_BloodSiphonArt") then
        addResource(killer, "SorceryPoint", chaMod(killer), 0)
    end
end)

Ext.Osiris.RegisterListener("AttackedBy", 7, "after", function(defender, attackerOwner, attacker, damageType, damageAmount, damageCause, storyActionID)
    local src = attackerOwner or attacker
    if not src or not damageAmount or damageAmount <= 0 then return end

    if isToggled(src, "FT_BloodPulse") then
        local spell = lastSpell[src]
        if spell and isDamagingSpell(spell) then
            Osi.ApplyDamage(defender, sorcererLevel(src), "Necrotic", src)
        end
    end

    if isToggled(src, "FT_Hemomancer") and isToggled(src, "FT_BloodSiphon") then
        local spell = lastSpell[src]
        local level = 0
        if spell then
            local stat = spellStat(spell)
            level = stat and (tonumber(stat.Level) or 0) or 0
        end
        local bonus = hemomancerBonus(level)
        if bonus > 0 then
            Osi.ApplyDamage(defender, bonus, "Necrotic", src)
        end
    end

    if isToggled(src, "FT_BloodFrenzy") then
        local spell = lastSpell[src]
        if spell and isSpell(spell) then
            local charges = resource(src, "FT_BloodFrenzyCharge", 0)
            if charges > 0 then
                addResource(src, "FT_BloodFrenzyCharge", -1, 0)
                frenzyTarget[src] = defender
                Osi.ApplyStatus(src, "FT_BLOOD_FRENZY", 12.0, 1, src)
            end
        end
    end

    if frenzyTarget[src] == defender then
        local weapon = Osi.GetEquippedWeapon(src)
        if weapon and Osi.IsWeapon(weapon) == 1 then
            local extra = math.floor((chaScore(src) - 10) / 2)
            if extra > 0 then
                Osi.ApplyDamage(defender, extra, "None", src)
            end
        end
    end
end)

Ext.Osiris.RegisterListener("TurnStarted", 1, "after", function(object)
    for owner, _ in pairs(shroudOwners) do
        if Osi.HasActiveStatus(owner, "FT_BLOOD_SHROUD") == 1 then
            if object ~= owner then
                local dist = Osi.GetDistanceTo(owner, object)
                if dist and dist <= 1.5 then
                    Osi.ApplyDamage(object, sorcererLevel(owner), "Necrotic", owner)
                end
            end
        else
            shroudOwners[owner] = nil
        end
    end
end)

Ext.Osiris.RegisterListener("StatusApplied", 4, "after", function(object, status, causee, storyActionID)
    if status == "SURPRISED" and hasPassive(object, "FT_BloodSense") then
        if causee and hasBlood(causee) then
            Osi.RemoveStatus(object, "SURPRISED", object)
        end
    end
end)

Ext.Osiris.RegisterListener("UserCharacterLongRested", 2, "after", function(character)
    refreshCharges(character)
end)

Ext.Osiris.RegisterListener("LeveledUp", 1, "after", function(character)
    refreshCharges(character)
    syncToggleStatuses(character)
end)

print("[BloodMagicSorcerer] server script loaded")

-- Access functions

function can_access_level(level_name)
    return has(level_name)
end

function has_at_least(item, amount)
    return Tracker:ProviderCountForCode(item) >= amount
end

function estimated_level_50()
    if UPGRADE_LEVELS ~= nil then
        return calculate_picto_count_from_level(2) or has("PaintedPower")
    end
    return has_at_least("Picto",5) or has("PaintedPower")
end

function has_lost_gestral(count)
    if has("gestral_shuffle") then
        if has_at_least("LostGestral", tonumber(count)) then
            return AccessibilityLevel.Normal
        end
        return AccessibilityLevel.None
    end

    -- Each gestral's area access with how many gestrals it has; under-levelled routes count as sequence breaks
    local areas = {
        {firstcont_north(), 1},             --Esquies Nest (1)
        {firstcont_north_and_esquie(), 1},  --Outside SWC (2)
        {south_sea(), 1},                   --White Tree (3)
        {secondcont_south(), 1},            --near Monoco's Station (4)
        {north_sea(), 2},                   --Near Costal Cave and mimes on red island after OL (6)
        {sky_no_pp(), 3},                   --ENS, Reacher, and ET (9)
    }
    local inLogic, withBreaks = 0, 0
    for _, area in ipairs(areas) do
        local access = area[1]
        if access == true or access == AccessibilityLevel.Normal then
            inLogic = inLogic + area[2]
        end
        if reaches(access) then
            withBreaks = withBreaks + area[2]
        end
    end

    if inLogic >= tonumber(count) then
        return AccessibilityLevel.Normal
    elseif withBreaks >= tonumber(count) then
        return AccessibilityLevel.SequenceBreak
    end
    return AccessibilityLevel.None
end

function has_beast_part(count)
    return has_at_least("BeastPart", tonumber(count))
end

function has_five_characters()
    local characters = {"Gustave", "Maelle", "Lune", "Sciel", "Monoco", "Verso"}
    local count = 0

    for _, character in ipairs(characters) do
        if has(character) then
            count = count + 1
        end
    end

    return count >= 5
end

-- The canvases need five characters. Shuffled: Lune, Sciel, Monoco, Maelle and Verso.
-- Not shuffled: the areas where the story gives them (the apworld's rule for The Chosen Path)
-- A character the apworld requires for an area when characters are shuffled (they're all owned otherwise)
function party_member(character)
    return not CHAR_SHUFFLE or has(character)
end

function chosen_path_party()
    if CHAR_SHUFFLE then
        for _, character in ipairs({"Lune", "Sciel", "Monoco", "Maelle", "Verso"}) do
            if not has(character) then
                return false
            end
        end
        return true
    end
    return has("FlyingWaters") and has("GestralVillage") and has("StoneWaveCliffs") and has("MonocosStation")
end

function has_rock_crystal(count)
    return has_at_least("RockCrystal", tonumber(count))
end

-- Upgrades of each kind needed for gear of this level (upgrades_needed() on the APWorld)
function upgrades_needed(level)
    for received, reached in ipairs(UPGRADE_LEVELS) do
        if reached >= level then
            return received - 1
        end
    end
    return #UPGRADE_LEVELS - 1
end

function calculate_picto_count_from_level(count) -- count is the picto level on the APWorld to keep consistent
    if UPGRADE_LEVELS ~= nil then
        local needed = upgrades_needed(tonumber(count))
        return has_at_least("WeaponUpgrade", needed) and has_at_least("PictosUpgrade", needed)
    end

    local estimatedLevel = math.ceil((tonumber(count)-1) * 5.8) -- Yoinked from convert_pictos() function on the APWorld

    --If the player has painted power, reduce the estimatedLevel by 1 since it doesn't count as a picto
    if has("PaintedPower") then
        estimatedLevel = estimatedLevel - 1
    end

    return has_at_least("Picto",estimatedLevel)
end

-- Continent Pathing Functions

function firstcont_south()
    return true --for random starting location, if that is ever added.
end

-- Area functions return an AccessibilityLevel so that being under-levelled for a
-- route shows its checks as a sequence break (yellow), not out of logic (red).
-- Rules must call them with ^$ (not $): $ reads the result as a count, so a sequence break would be in logic.
-- Use reaches() when Lua code needs a plain yes/no.

local NORMAL = AccessibilityLevel.Normal
local SEQUENCE_BREAK = AccessibilityLevel.SequenceBreak
local NONE = AccessibilityLevel.None

-- Normal at this gear level, otherwise only a sequence break
local function level_access(level)
    if calculate_picto_count_from_level(level) then
        return NORMAL
    end
    return SEQUENCE_BREAK
end

local function weakest(a, b)
    return math.min(a, b)
end

-- True when an area function's result is reachable in logic or by sequence break
function reaches(access)
    return access ~= nil and access ~= false and access ~= NONE
end

local function best(a, b)
    return math.max(a, b)
end

-- The apworld's pacing gates at the sea crossings. They pace the fill, not the game: crossing without them
-- is a sequence break. Area logic (slot data area_logic: 0 none, 1 normal, 2 hard) wants area tickets,
-- character shuffle wants a party of 3 for the South Sea and 4 for the North Sea.
local function has_count(codes, needed)
    local count = 0
    for _, code in ipairs(codes) do
        if has(code) then
            count = count + 1
        end
    end
    return count >= needed
end

local function gate(area_codes, area_total, party)
    local area_logic = AREA_LOGIC or 0
    if area_logic > 0 and not has_count(area_codes, area_total // area_logic) then
        return SEQUENCE_BREAK
    end
    if CHAR_SHUFFLE and PARTY_SIZE_LOGIC ~= false and party and not has_count({"Gustave", "Maelle", "Lune", "Sciel", "Monoco", "Verso"}, party) then
        return SEQUENCE_BREAK
    end
    return NORMAL
end

-- First Continent South -> South Sea
local function south_sea_gate()
    return gate({"FlyingWaters", "AncientSanctuary", "YellowHarvest", "StoneWaveCliffs"}, 4, 3)
end

-- South Sea -> North Sea, after the South Sea's own gate
local function north_sea_gate()
    return weakest(south_sea_gate(), gate({"ForgottenBattlefield", "OldLumiere"}, 2, 4))
end

-- North Sea -> The Monolith and North Sea -> Sky
function upper_gate()
    return weakest(north_sea_gate(), gate({"Visages", "Sirene"}, 2, nil))
end

function south_sea()
    if not has("swim") then
        return NONE
    end
    return south_sea_gate()
end

function north_sea()
    if not (has("coral") or has("fly")) then
        return NONE
    end
    return north_sea_gate()
end

function firstcont_north()
    local access = south_sea()
    if has("FlyingWaters") then
        access = best(access, level_access(3)) --Picto level 3 gotten from the flying_waters.json in the logic folder
    end
    return access
end

function firstcont_north_and_esquie()
    if not has("esquie") then
        return NONE
    end
    return firstcont_north()
end

function secondcont_south()
    local access = NONE
    if has("coral") or has("fly") then
        access = south_sea() --South Sea -> Second Continent South with the third rock
    end
    if has("ForgottenBattlefield") then
        access = best(access, weakest(south_sea(), level_access(8))) --Picto level 8 gotten from the forgotten_battlefield.json in the logic folder
    end
    return access
end

-- Through Monoco's Station from the south of the second continent
local function through_monocos_station()
    if not has("MonocosStation") then
        return NONE
    end
    return weakest(secondcont_south(), level_access(9)) --Picto level 9 gotten from the monocos_station.json in the logic folder
end

function secondcont_nw()
    local access = through_monocos_station()
    if has("coral") or has("fly") then
        access = best(access, south_sea()) --South Sea -> Second Continent NW with the third rock
    end
    return access
end

function secondcont_ne()
    return best(through_monocos_station(), sky_no_pp())
end

function sky()
    if not has("PaintedPower") then
        return NONE
    end
    return sky_no_pp()
end

function sky_no_pp()
    if not has("fly") then
        return NONE
    end
    return upper_gate()
end

function dive()
    return has("dive")
end

-- Shopsanity logic --
-- Shopsanity is an item, so no need for a script to check that

-- Size of one shop from the slot data, nil when the slot data has no sizes (older seeds)
local function shop_size(shop, key)
    local entry = SHOP_SIZES and shop and SHOP_SIZES[shop]
    local prices = entry and entry[key]
    if type(prices) == "table" then
        return #prices
    end
    return nil
end

function shop_count(count, shop)
    if not has("shopsanity") then
        return false
    end
    local size = shop_size(shop, "prices")
    if size then
        return size >= tonumber(count)
    end
    return has_at_least("location_per_shop", tonumber(count))
end

function extra_shop_count(count, shop)
    if not has("shopsanity") then
        return false
    end
    local size = shop_size(shop, "extra_prices")
    if size then
        return size >= tonumber(count)
    end
    return has_at_least("extra_location_per_shop", tonumber(count))
end

-- How many checks a merchant has in this seed
function shop_item_count(shop, extra)
    if not has("shopsanity") then
        return 0
    end
    return shop_size(shop, extra and "extra_prices" or "prices")
        or Tracker:ProviderCountForCode(extra and "extra_location_per_shop" or "location_per_shop")
end

-- Multiple Goal logic --

local goals = {
    paintress = "goal_paintress",
    curator = "goal_curator",
    clea = "goal_clea",
    painted_love = "goal_painted-love",
    simon = "goal_simon",
    osquio = "goal_osquio"
}

local goal_level_caps = {
    [0] = 15,
    [1] = 16,
    [2] = 28
}

function is_goal_selected(goal)
    local goal_key = goals[goal]
    return has(goal_key)
end

function goal_finishes_run(goal)
    local goal_key = goals[goal]
    
    if not goal_key then
        return false
    end
    
    if not has(goal_key) then
        return false
    end

    if has("goal_requirement_any") then
        return true
    end

    for goal_name, goal_key in pairs(goals) do
        if goal_name ~= goal and has(goal_key) then
            local goalStatus = Tracker:FindObjectForCode(goal_key)

            if not goalStatus then
                return false
            end

            if (goalStatus.CurrentStage ~= 2) then
                return false
            end
        end
    end

    return true
end

function should_endgame_location_be_visible(level)
      local highest_goal_tier = AP_GOAL_TIER
      
    if (has("include_endgame_locations") or highest_goal_tier > 2) then
        return true
    end

    local level_cap = goal_level_caps[highest_goal_tier]

    return tonumber(level) <= level_cap
end
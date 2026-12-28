local UF = SUI.UF
local canAccess = SUI.BlizzAPI.canaccessvalue

-- Forward declaration: Build and Update call this before its definition below.
local GetDefaultWatched

-- Helper for spell info (uses unified C_Spell API available in all current versions)
local function GetSpellInfoCompat(spellInput)
	return C_Spell.GetSpellInfo(spellInput)
end

-- Helper for spellbook check (retail vs classic API)
local function IsSpellInSpellBookCompat(spellID)
	if C_SpellBook and C_SpellBook.IsSpellKnown then
		return C_SpellBook.IsSpellKnown(spellID)
	elseif C_SpellBook.IsSpellKnown then
		return C_SpellBook.IsSpellKnown(spellID)
	end
	return false
end

---Whether the player can cast a spell. Clients with spell ranks may only count the rank the
---player has now, which the game gives us when asked by name.
---@param spellID number
---@return boolean
local function CanCast(spellID)
	if IsSpellInSpellBookCompat(spellID) then
		return true
	end
	if SUI.IsRetail then
		return false
	end
	local info = GetSpellInfoCompat(spellID)
	local current = info and info.name and GetSpellInfoCompat(info.name)
	return current ~= nil and current.spellID ~= spellID and IsSpellInSpellBookCompat(current.spellID)
end

local WATCHED_DEFAULTS = { enabled = true, onlyIfCastable = true, anyUnit = true, onlyShowMissing = true, point = 'CENTER', xOffset = 0, yOffset = 0, displayInCombat = false }

-- A spell the player adds shows while it is up, whoever cast it
local ADDED_SPELL = { enabled = true, onlyIfCastable = false, anyUnit = true, onlyShowMissing = false, point = 'CENTER', xOffset = 0, yOffset = 0, displayInCombat = true }

---Fill in the settings each watched spell leaves out.
---@param watched table|nil
---@return table<integer, SUI.UF.Unit.Settings.AuraWatch.Watched>
local function ResolveWatched(watched)
	local resolved = {}
	for spellID, setting in pairs(watched or GetDefaultWatched()) do
		if type(spellID) == 'number' and type(setting) == 'table' and not setting.removed then
			-- Earlier versions saved an added spell as an empty table
			local entry = CopyTable(next(setting) == nil and ADDED_SPELL or WATCHED_DEFAULTS)
			for key, value in pairs(setting) do
				entry[key] = value
			end
			resolved[spellID] = entry
		end
	end
	return resolved
end

---@param frame table
---@param DB table
local function Build(frame, DB)
	local element = CreateFrame('Frame', '$parent_AuraWatch', frame)
	element:SetAllPoints(frame)
	element.DB = DB

	-- Initialize watched table from DB (required by oUF_AuraWatch)
	-- oUF_AuraWatch Enable function sets element.watched = element.watched or {}
	-- so we must set it before oUF enables the element
	element.watched = ResolveWatched(DB.watched)
	element.sameBuff = UF.AuraWatchSpells and UF.AuraWatchSpells.SameBuff
	element.size = DB.size or 20

	element.PostUpdateIcon = function(_, unit, button, index, position, duration, expiration, debuffType, isStealable)
		if not button.spellID then
			return
		end
		local settings = button.setting
		if not settings then
			return
		end
		if settings.onlyIfCastable and not CanCast(button.spellID) then
			button:Hide()
			return
		end

		-- WoW 12.0: Check for restricted content (combat, PvP matches, M+ dungeons)
		local isRestricted = InCombatLockdown()
			or (C_PvP and C_PvP.IsMatchActive and C_PvP.IsMatchActive())
			or (C_PvP and C_PvP.IsInBrawl and C_PvP.IsInBrawl())
			or (C_ChallengeMode and C_ChallengeMode.GetActiveChallengeMapID and C_ChallengeMode.GetActiveChallengeMapID() ~= nil)

		if isRestricted and not settings.displayInCombat then
			button:Hide()
			return
		end

		-- Hide when unit is in a different phase
		if DB.hideWhenPhased and unit and UnitPhaseReason then
			local isPlayer = UnitIsPlayer(unit)
			local connected = UnitIsConnected(unit)
			if canAccess(isPlayer) and canAccess(connected) and isPlayer and connected then
				local phaseReason = UnitPhaseReason(unit)
				if canAccess(phaseReason) and phaseReason then
					button:Hide()
					return
				end
			end
		end

		-- Hide when unit is out of range (only works for party/raid members)
		if DB.hideWhenOutOfRange and unit then
			local connected = UnitIsConnected(unit)
			local inParty = UnitInParty(unit)
			if canAccess(connected) and canAccess(inParty) and connected and inParty then
				local inRange = UnitInRange(unit)
				if canAccess(inRange) and not inRange then
					button:Hide()
					return
				end
			end
		end
	end

	-- Icons left on their starting spot share it as one centred row
	element.PostUpdate = function(self)
		local row = {}
		for i = 1, #self do
			local setting = self[i]:IsShown() and self[i].setting
			if setting and setting.point == 'CENTER' and setting.xOffset == 0 and setting.yOffset == 0 then
				row[#row + 1] = self[i]
			end
		end
		for i, button in ipairs(row) do
			button:ClearAllPoints()
			button:SetPoint('CENTER', (i - (#row + 1) / 2) * (self.size + 2), 0)
		end
	end
	frame.AuraWatch = element
end

---@param frame table
---@param data? table
local function Update(frame, data)
	local element = frame.AuraWatch
	if not element then
		return
	end
	local DB = data or element.DB
	if not DB then
		return
	end
	element.DB = DB
	element.size = DB.size or 20
	element.watched = ResolveWatched(DB.watched)

	-- Force oUF to update
	if element.ForceUpdate then
		element:ForceUpdate()
	end
end

---@param unitName string
---@param OptionSet AceConfig.OptionsTable
---@param DB? table
local function Options(unitName, OptionSet, DB)
	local L = SUI.L
	local ElementSettings = UF.CurrentSettings[unitName].elements.AuraWatch
	-- Resolved on every use: picking another look changes where the player's changes are saved
	local UserSetting = setmetatable({}, {
		__index = function(_, key)
			return UF.DB.UserSettings[UF:GetPresetForFrame(unitName)][unitName].elements.AuraWatch[key]
		end,
		__newindex = function(_, key, value)
			UF.DB.UserSettings[UF:GetPresetForFrame(unitName)][unitName].elements.AuraWatch[key] = value
		end,
	})

	-- Remove Basic Filters (not used by AuraWatch)
	OptionSet.args.Filters = nil
	OptionSet.args.whitelist = nil
	OptionSet.args.blacklist = nil
	OptionSet.args.Layout = nil

	local buildSpellList

	-- Create a spell label entry
	local function createSpellLabel(spellID)
		return {
			type = 'description',
			width = 'double',
			fontSize = 'medium',
			order = spellID,
			name = function()
				local spellInfo = GetSpellInfoCompat(spellID)
				if spellInfo then
					return string.format('|T%s:14:14:0:0|t %s (#%i)', spellInfo.iconID or 'Interface\\Icons\\Inv_misc_questionmark', spellInfo.name or L['Unknown'], spellID)
				end
				return string.format('Unknown Spell (#%i)', spellID)
			end,
		}
	end

	---Save a spell's settings, both live and in the profile.
	---@param spellID number
	---@param entry? table nil forgets the spell
	local function saveSpell(spellID, entry)
		if not UserSetting.watched then
			UserSetting.watched = {}
		end
		ElementSettings.watched[spellID] = entry and CopyTable(entry)
		UserSetting.watched[spellID] = entry and CopyTable(entry)
		UF.Unit[unitName]:ElementUpdate('AuraWatch')
	end

	---@param spellID number
	local function createShowSelect(spellID)
		return {
			type = 'select',
			name = L['Show'],
			order = spellID + 0.3,
			values = { active = L['While it is up'], missing = L['When it is missing'] },
			get = function()
				local entry = ResolveWatched(ElementSettings.watched)[spellID]
				return entry and entry.onlyShowMissing and 'missing' or 'active'
			end,
			set = function(_, val)
				local entry = ResolveWatched(ElementSettings.watched)[spellID]
				entry.onlyShowMissing = val == 'missing'
				saveSpell(spellID, entry)
			end,
		}
	end

	-- Create a delete button for a spell
	local function createDeleteButton(spellID)
		return {
			type = 'execute',
			name = L['Delete'],
			width = 'half',
			order = spellID + 0.5,
			func = function()
				-- A spell from the class list has to be marked, or it returns on the next login
				saveSpell(spellID, GetDefaultWatched()[spellID] and { removed = true } or nil)
				buildSpellList()
			end,
		}
	end

	-- Build the spell list for the options UI
	buildSpellList = function()
		local spellsOpt = OptionSet.args.watched.args.spells.args
		table.wipe(spellsOpt)

		for spellID in pairs(ResolveWatched(ElementSettings.watched)) do
			spellsOpt['label' .. spellID] = createSpellLabel(spellID)
			spellsOpt['show' .. spellID] = createShowSelect(spellID)
			spellsOpt[tostring(spellID)] = createDeleteButton(spellID)
		end
	end

	-- Add a new spell to watch
	local function addSpell(_, input)
		local spellId
		if type(input) == 'string' then
			-- Try to parse spell link
			if input:find('|Hspell:%d+') then
				spellId = tonumber(input:match('|Hspell:(%d+)'))
			elseif input:find('%[(.-)%]') then
				local spellInfo = GetSpellInfoCompat(input:match('%[(.-)%]'))
				spellId = spellInfo and spellInfo.spellID
			else
				-- Try as spell name or ID
				local numericId = tonumber(input)
				if numericId then
					spellId = numericId
				else
					local spellInfo = GetSpellInfoCompat(input)
					spellId = spellInfo and spellInfo.spellID
				end
			end

			if not spellId then
				SUI:Print(L['Invalid spell name or ID'])
				return
			end
		end

		saveSpell(spellId, ADDED_SPELL)
		buildSpellList()
	end

	OptionSet.args.hideWhenPhased = {
		name = L['Hide when phased'],
		desc = L['Hide aura icons when the unit is in a different phase'],
		type = 'toggle',
		order = 2,
		get = function()
			return ElementSettings.hideWhenPhased
		end,
		set = function(_, val)
			ElementSettings.hideWhenPhased = val
			UserSetting.hideWhenPhased = val
			UF.Unit[unitName]:ElementUpdate('AuraWatch')
		end,
	}

	OptionSet.args.hideWhenOutOfRange = {
		name = L['Hide when out of range'],
		desc = L['Hide aura icons when the unit is out of range'],
		type = 'toggle',
		order = 3,
		get = function()
			return ElementSettings.hideWhenOutOfRange
		end,
		set = function(_, val)
			ElementSettings.hideWhenOutOfRange = val
			UserSetting.hideWhenOutOfRange = val
			UF.Unit[unitName]:ElementUpdate('AuraWatch')
		end,
	}

	OptionSet.args.watched = {
		name = L['Tracked Auras'],
		type = 'group',
		order = 4,
		args = {
			desc = {
				type = 'description',
				name = function()
					local text = L['Track important buffs and debuffs on party/raid members. Auras are auto-populated based on your class. Add custom spells using spell name or ID below.']
					if UF.IsModernOUF then
						text = text .. ' ' .. L['The game hides these icons during combat. To see a buff in combat, add it to the Aura Tracker instead.']
					end
					return text
				end,
				order = 0.5,
			},
			create = {
				name = L['Add spell name or ID'],
				type = 'input',
				order = 1,
				width = 'full',
				set = addSpell,
			},
			spells = {
				order = 2,
				type = 'group',
				inline = true,
				name = L['Tracked Auras'],
				args = {},
			},
		},
	}

	-- Build initial spell list
	buildSpellList()
end

---@class SUI.UF.Unit.Settings.AuraWatch.Watched
---@field enabled? boolean
---@field removed? boolean The player took this spell off the class list
---@field anyUnit? boolean
---@field onlyShowMissing? boolean
---@field onlyIfCastable? boolean
---@field displayInCombat? boolean
---@field point? string
---@field xOffset? number
---@field yOffset? number

---@class SUI.UF.Unit.Settings.AuraWatch : SUI.UF.Unit.Settings
---@field watched table<integer|string, SUI.UF.Unit.Settings.AuraWatch.Watched>
---@field size number
---@field hideWhenPhased boolean
---@field hideWhenOutOfRange boolean

-- Get default watched spells (class-aware if AuraWatchSpells is loaded)
function GetDefaultWatched()
	-- Use class-specific spells if the data file is loaded
	if UF.AuraWatchSpells and UF.AuraWatchSpells.GetDefaults then
		return UF.AuraWatchSpells:GetDefaults()
	end

	-- Fallback: empty watched list with onlyIfCastable = true
	-- This ensures users only see missing buffs they can actually cast
	return {
		['**'] = { onlyIfCastable = true, anyUnit = true, onlyShowMissing = true, point = 'CENTER', xOffset = 0, yOffset = 0, displayInCombat = false },
	}
end

---@class SUI.UF.Unit.Settings.AuraWatch
local Settings = {
	size = 20,
	hideWhenPhased = true,
	hideWhenOutOfRange = false,
	watched = GetDefaultWatched(),
	config = {
		type = 'Auras',
	},
}

UF.Elements:Register('AuraWatch', Build, Update, Options, Settings)

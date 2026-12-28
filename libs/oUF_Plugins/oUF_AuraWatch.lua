-- Original work by Astromech
-- Rewritten based on Auras by wutname1
local _, ns = ...
local oUF = ns.oUF

local VISIBLE = 1
local HIDDEN = 0

local min, wipe, pairs, tinsert = min, wipe, pairs, tinsert
local CreateFrame = CreateFrame
local UnitIsUnit = UnitIsUnit
local isRetail = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE

local function createAuraIcon(element, index)
	local button = CreateFrame('Button', element:GetName() .. 'Button' .. index, element)
	button:EnableMouse(false)
	button:Hide()

	local cd = CreateFrame('Cooldown', '$parentCooldown', button, 'CooldownFrameTemplate')
	cd:SetAllPoints()
	cd:SetReverse(true)
	cd:SetDrawBling(false)
	cd:SetDrawEdge(false)
	cd:SetHideCountdownNumbers(true)

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetAllPoints()

	local countFrame = CreateFrame('Frame', nil, button)
	countFrame:SetAllPoints(button)
	countFrame:SetFrameLevel(cd:GetFrameLevel() + 1)

	local count = countFrame:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	count:SetPoint('BOTTOMRIGHT', countFrame, 'BOTTOMRIGHT', -1, 0)

	local overlay = button:CreateTexture(nil, 'OVERLAY')
	overlay:SetTexture([[Interface\Buttons\UI-Debuff-Overlays]])
	overlay:SetAllPoints()
	overlay:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)

	button.overlay = overlay
	button.icon = icon
	button.count = count
	button.cd = cd

	if element.PostCreateIcon then
		element:PostCreateIcon(button)
	end

	return button
end

local function customFilter(element, _, button, AuraData)
	local setting = element.watched[button.spellID]
	if not setting then
		return false
	end

	button.onlyShowMissing = setting.onlyShowMissing
	button.anyUnit = setting.anyUnit

	if setting.enabled and (setting.anyUnit or button.isPlayer) then
		return not setting.onlyShowMissing
	end

	return false
end

local function getIcon(element, visible, offset)
	local position = visible + offset + 1
	local button = element[position]

	if not button then
		button = (element.CreateIcon or createAuraIcon)(element, position)

		tinsert(element, button)
		element.createdIcons = element.createdIcons + 1
	end

	return button, position
end

local function handleElements(element, unit, button, setting, icon, count, duration, expiration, isDebuff, debuffType, isStealable, modRate)
	if button.cd then
		if isRetail and button.auraInstanceID then
			local success, durationObj = pcall(C_UnitAuras.GetAuraDuration, unit, button.auraInstanceID)
			if success and durationObj and button.cd.SetCooldownFromDurationObject then
				button.cd:SetCooldownFromDurationObject(durationObj)
				button.cd:Show()
			else
				button.cd:Hide()
			end
		elseif duration and duration > 0 then
			button.cd:SetCooldown(expiration - duration, duration, modRate)
			button.cd:Show()
		else
			button.cd:Hide()
		end
	end

	if button.stealable then
		if not isDebuff and isStealable and element.showStealableBuffs and not UnitIsUnit(unit, 'player') then
			button.stealable:Show()
		else
			button.stealable:Hide()
		end
	end

	if button.count then
		if count and count > 1 then
			button.count:SetText(count)
		else
			button.count:SetText()
		end
	end

	if button.overlay then
		if element.showType or (isDebuff and element.showDebuffType) or (not isDebuff and element.showBuffType) then
			local color = element.__owner.colors.debuff[debuffType] or element.__owner.colors.debuff.none

			button.overlay:SetVertexColor(color[1], color[2], color[3])
			button.overlay:Show()
		else
			button.overlay:Hide()
		end
	end

	if button.icon then
		button.icon:SetTexture(icon)
	end

	button.setting = setting

	if not setting.sizeOffset or setting.sizeOffset == 0 then
		button:SetSize(element.size, element.size)
	else
		button:SetSize(setting.sizeOffset + element.size, setting.sizeOffset + element.size)
	end

	button:Show()
	button:ClearAllPoints()
	button:SetPoint(setting.point, setting.xOffset, setting.yOffset)
end

local missing = {}
local function preOnlyMissing(element)
	wipe(missing)

	for spellID, setting in pairs(element.watched) do
		if setting.onlyShowMissing then
			missing[spellID] = setting
		end
	end
end

-- Every name a watched buff can carry: its own (shared by all its ranks) and, from the element,
-- the buffs that count as the same thing, such as the version cast on a whole group
local buffNames = {}
local function getBuffNames(element, spellID)
	local names = buffNames[spellID]
	if not names then
		names = {}
		local function add(id)
			local info = C_Spell.GetSpellInfo(id)
			if info and info.name then
				names[info.name] = true
			end
		end
		add(spellID)
		for _, id in ipairs(element.sameBuff and element.sameBuff[spellID] or {}) do
			add(id)
		end
		-- Spell data can arrive late; try again next time instead of remembering nothing
		if next(names) then
			buffNames[spellID] = names
		end
	end
	return names
end

---The watched spell an aura belongs to. Classic clients give every rank its own spell ID, so
---there an aura also belongs to a watched spell that shares its name.
---@return number|nil
local function findWatched(element, AuraData)
	local spellID = AuraData.spellId
	if element.watched[spellID] then
		return spellID
	end
	if not isRetail and AuraData.name and SUI.BlizzAPI.canaccessvalue(AuraData.name) then
		for watchedID in pairs(element.watched) do
			if getBuffNames(element, watchedID)[AuraData.name] then
				return watchedID
			end
		end
	end
end

local function markPresent(element, AuraData)
	missing[AuraData.spellId] = nil
	if not isRetail and AuraData.name and SUI.BlizzAPI.canaccessvalue(AuraData.name) then
		for spellID in pairs(missing) do
			if getBuffNames(element, spellID)[AuraData.name] then
				missing[spellID] = nil
			end
		end
	end
end

local function postOnlyMissing(element, unit, offset)
	local visible = 0
	for spellID, setting in pairs(missing) do
		local button, position = getIcon(element, visible, offset)

		button.spellID = spellID
		button.auraInstanceID = nil

		local icon = C_Spell.GetSpellTexture(spellID)
		handleElements(element, unit, button, setting, icon)

		if element.PostUpdateIcon then
			element:PostUpdateIcon(unit, button, nil, position)
		end

		visible = visible + 1
	end

	return visible
end

local function updateIcon(element, unit, index, offset, filter, isDebuff, visible)
	-- Validate unit token before calling GetAuraDataByIndex
	-- API does not accept player/pet names or invalid tokens
	local isValidUnit = unit and type(unit) == 'string' and (unit:match('^[a-z]+%d*$') or unit == 'player' or unit == 'pet' or unit == 'target' or unit == 'focus')

	if not isValidUnit then
		-- Invalid unit token (probably a player/pet name), skip this icon
		-- Debug: Log the invalid unit for investigation
		if SUI and SUI.logger then
			SUI.logger.warning('AuraWatch: Invalid unit token detected: ' .. tostring(unit))
		end
		return
	end

	local canReadAuras, AuraData = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
	if not canReadAuras then
		element._suiCombatRestricted = true
		element:Hide()
		return
	end

	if not AuraData then
		return
	end

	-- In Retail instanced content, aura data fields are "secret values" that cannot be
	-- read, compared, or tested as booleans. Use SUI.BlizzAPI wrappers for version safety.
	local BlizzAPI = SUI and SUI.BlizzAPI
	local isSecret = BlizzAPI and BlizzAPI.issecretvalue(AuraData.spellId) or false

	local button, position = getIcon(element, visible, offset)

	if isSecret then
		-- Secret values: only set safe defaults, skip filtering
		button.caster = nil
		button.filter = filter
		button.spellID = nil
		button.isDebuff = isDebuff
		button.castByPlayer = nil
		button.isPlayer = nil
		button:SetID(index)
		-- Cannot filter or match watched spells with secret data, skip this aura
		return HIDDEN
	end

	local BlizzAPI_ref = SUI and SUI.BlizzAPI
	local canAccessSource = not BlizzAPI_ref or not BlizzAPI_ref.issecretvalue or not BlizzAPI_ref.issecretvalue(AuraData.sourceUnit)
	local canAccessCaster = not BlizzAPI_ref or not BlizzAPI_ref.issecretvalue or not BlizzAPI_ref.issecretvalue(AuraData.isFromPlayerOrPlayerPet)

	button.caster = canAccessSource and AuraData.sourceUnit or nil
	button.filter = filter
	button.spellID = findWatched(element, AuraData) or AuraData.spellId
	button.auraInstanceID = AuraData.auraInstanceID
	button.isDebuff = isDebuff
	button.castByPlayer = canAccessCaster and AuraData.isFromPlayerOrPlayerPet or nil
	button.isPlayer = canAccessSource and (AuraData.sourceUnit == 'player') or nil

	button:SetID(index)

	local show = (element.CustomFilter or customFilter)(element, unit, button, AuraData)

	local setting = element.watched[button.spellID]
	markPresent(element, AuraData)

	if show then
		handleElements(element, unit, button, setting, AuraData.icon, AuraData.applications or 1, AuraData.duration, AuraData.expirationTime, isDebuff, AuraData.isStealable, AuraData.timeMod)

		if element.PostUpdateIcon then
			element:PostUpdateIcon(unit, button, index, position, AuraData.duration, AuraData.expirationTime, AuraData.isStealable)
		end

		return VISIBLE
	else
		return HIDDEN
	end
end

local function filterIcons(element, unit, filter, limit, isDebuff, offset, dontHide)
	if not offset then
		offset = 0
	end

	local index, visible, hidden = 1, 0, 0
	while visible < limit do
		local result = updateIcon(element, unit, index, offset, filter, isDebuff, visible)
		if not result then
			break
		elseif result == VISIBLE then
			visible = visible + 1
		elseif result == HIDDEN then
			hidden = hidden + 1
		end

		index = index + 1
	end

	if not dontHide then
		for i = visible + offset + 1, #element do
			element[i]:Hide()
		end
	end

	return visible, hidden
end

local function UpdateAuras(self, event, unit, isFullUpdate, updatedAuras)
	-- Aura APIs cannot be called by tainted code while combat restrictions are
	-- active. Hide AuraWatch until the restriction clears instead of attempting
	-- to inspect secret aura data.
	local element = self.AuraWatch
	if element and SUI and SUI.BlizzAPI and SUI.BlizzAPI.IsCombatRestricted() then
		element._suiCombatRestricted = true
		element:Hide()
		return
	end

	-- PLAYER_REGEN_ENABLED has no unit payload. Use the frame's current token so
	-- the first unrestricted update rebuilds the icons immediately.
	if event == 'PLAYER_REGEN_ENABLED' then
		unit = self.unit
	end

	-- Validate event unit token - allows update even if self.unit is invalid (player name)
	-- This handles the case where frames have invalid unit tokens but events provide correct ones
	local isValidEventUnit = unit and type(unit) == 'string' and (unit:match('^[a-z]+%d*$') or unit == 'player' or unit == 'pet' or unit == 'target' or unit == 'focus')

	if not unit then
		return
	end

	-- If event unit is valid, use it (even if self.unit doesn't match)
	-- If event unit is invalid, require exact match with self.unit
	if not isValidEventUnit and self.unit ~= unit then
		return
	end

	if element then
		if element._suiCombatRestricted then
			element._suiCombatRestricted = nil
			element:Show()
		end

		if element.PreUpdate then
			element:PreUpdate(unit)
		end

		preOnlyMissing(element)

		local numBuffs = element.numBuffs or 32
		local numDebuffs = element.numDebuffs or 16
		local numAuras = element.numTotal or (numBuffs + numDebuffs)

		local visibleBuffs, hiddenBuffs = filterIcons(element, unit, element.buffFilter or element.filter or 'HELPFUL', min(numBuffs, numAuras), nil, 0, true)
		local visibleDebuffs, hiddenDebuffs = filterIcons(element, unit, element.buffFilter or element.filter or 'HARMFUL', min(numDebuffs, numAuras - visibleBuffs), true, visibleBuffs)

		element.visibleDebuffs = visibleDebuffs
		element.visibleBuffs = visibleBuffs

		element.visibleAuras = visibleBuffs + visibleDebuffs

		local visibleMissing = postOnlyMissing(element, unit, element.visibleAuras)

		element.allAuras = visibleBuffs + visibleDebuffs + hiddenBuffs + hiddenDebuffs + visibleMissing

		if element.PostUpdate then
			element:PostUpdate(unit)
		end
	end
end

local function Update(self, event, unit)
	-- Validate event unit token - allows update even if self.unit is invalid (player name)
	local isValidEventUnit = unit and type(unit) == 'string' and (unit:match('^[a-z]+%d*$') or unit == 'player' or unit == 'pet' or unit == 'target' or unit == 'focus')

	-- If event unit is valid, use it (even if self.unit doesn't match)
	-- If event unit is invalid, require exact match with self.unit
	if not unit or (not isValidEventUnit and self.unit ~= unit) then
		return
	end

	UpdateAuras(self, event, unit)
end

local function ForceUpdate(element)
	return Update(element.__owner, 'ForceUpdate', element.__owner.unit)
end

local function SetNewTable(element, table)
	element.watched = table or {}
end

local function Enable(self)
	local element = self.AuraWatch
	if element then
		element.__owner = self
		element.SetNewTable = SetNewTable
		element.ForceUpdate = ForceUpdate

		element.watched = element.watched or {}
		element.createdIcons = element.createdIcons or 0
		element.anchoredIcons = 0
		element.size = element.size or 8

		self:RegisterEvent('UNIT_AURA', UpdateAuras)
		self:RegisterEvent('PLAYER_REGEN_ENABLED', UpdateAuras, true)

		element:Show()

		return true
	end
end

local function Disable(self)
	if self.AuraWatch then
		self:UnregisterEvent('UNIT_AURA', UpdateAuras)
		self:UnregisterEvent('PLAYER_REGEN_ENABLED', UpdateAuras)

		if self.AuraWatch then
			self.AuraWatch:Hide()
		end
	end
end

oUF:AddElement('AuraWatch', Update, Enable, Disable)

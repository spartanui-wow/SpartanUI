local UF = SUI.UF
local L = SUI.L

-- Raid debuffs (Classic clients): the debuffs on a group member that matter most, as big icons.
-- Boss debuffs come first, then what the player can dispel. Retail and Forever use an aura
-- container for this instead.

local LibDispel = LibStub('LibDispel-1.0')
local MAX_AURAS = 40

---@param DB table
---@return integer
local function PerRow(DB)
	return math.max(1, math.ceil((DB.number or 3) / math.max(1, DB.rows or 1)))
end

---@param element table
local function SizeChange(element)
	local DB = element.DB
	local step = (DB.size or 12) + (DB.spacing or 1)
	element:SetSize(step * PerRow(DB), step * math.max(1, DB.rows or 1))
end

---Whether the element should stay hidden in battlegrounds and arenas.
---@param DB table
---@return boolean
local function HiddenInPvP(DB)
	if DB.retail and DB.retail.disableInPvP == false then
		return false
	end
	local _, instanceType = IsInInstance()
	return instanceType == 'pvp' or instanceType == 'arena'
end

---How much a debuff matters, or nil to leave it out.
---@param isBossAura boolean|nil
---@param dispelType string|nil
---@param canDispel boolean Whether the unit can be dispelled at all
---@return integer|nil
local function DebuffPriority(isBossAura, dispelType, canDispel)
	local dispellable = canDispel and dispelType and LibDispel:IsDispellableByMe(dispelType)
	if isBossAura then
		return dispellable and 3 or 2
	end
	return dispellable and 1 or nil
end

---@param element table
---@return Button
local function CreateIcon(element)
	local button = CreateFrame('Button', nil, element, BackdropTemplateMixin and 'BackdropTemplate')
	button:EnableMouse(false)
	button:SetBackdrop({ edgeFile = [[Interface\Buttons\WHITE8X8]], edgeSize = 1 })

	button.Icon = button:CreateTexture(nil, 'BORDER')
	button.Icon:SetPoint('TOPLEFT', 1, -1)
	button.Icon:SetPoint('BOTTOMRIGHT', -1, 1)
	button.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	button.Cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	button.Cooldown:SetAllPoints(button.Icon)
	button.Cooldown:SetReverse(true)
	button.Cooldown:SetDrawBling(false)
	button.Cooldown:SetDrawEdge(false)

	local textParent = CreateFrame('Frame', nil, button)
	textParent:SetAllPoints(button)
	textParent:SetFrameLevel(button.Cooldown:GetFrameLevel() + 1)
	button.Count = textParent:CreateFontString(nil, 'OVERLAY')
	button.Count:SetFontObject(SUI.Font:GetFontObject('UnitFrames', 10, 'OUTLINE'))
	button.Count:SetPoint('BOTTOMRIGHT', button, 2, -2)
	return button
end

---@param button Button
---@param aura table
---@param DB table
local function FillIcon(button, aura, DB)
	button.Icon:SetTexture(aura.icon)
	button.Count:SetText(aura.count and aura.count > 1 and aura.count or '')
	if DB.showCooldown ~= false and aura.duration and aura.duration > 0 then
		button.Cooldown:SetHideCountdownNumbers(DB.showDuration == false)
		button.Cooldown:SetCooldown(aura.expiration - aura.duration, aura.duration)
		button.Cooldown:Show()
	else
		button.Cooldown:Hide()
	end
	local colors = LibDispel:GetDebuffTypeColor()
	local color = colors[aura.dispelType] or colors.none
	button:SetBackdropBorderColor(color.r, color.g, color.b)
end

---Place the icons in use. An element placed by its middle keeps its icons in the middle.
---@param element table
---@param count integer
local function PlaceIcons(element, count)
	local DB = element.DB
	local size = DB.size or 12
	local step = size + (DB.spacing or 1)
	local perRow = PerRow(DB)
	local anchor = DB.position and DB.position.anchor or 'BOTTOMLEFT'
	local centred = not (anchor:find('LEFT') or anchor:find('RIGHT'))
	local dx = DB.growthx == 'LEFT' and -1 or 1
	local dy = DB.growthy == 'UP' and 1 or -1
	for i = 1, count do
		local column, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
		local shift = 0
		if centred then
			shift = (math.min(perRow, count - row * perRow) - 1) / 2
		end
		local button = element.icons[i]
		button:SetSize(size, size)
		button:ClearAllPoints()
		button:SetPoint(anchor, element, anchor, (column - shift) * step * dx, row * step * dy)
	end
end

local found = {}

---@param a table
---@param b table
---@return boolean
local function ByPriority(a, b)
	if a.priority ~= b.priority then
		return a.priority > b.priority
	end
	return a.index < b.index
end

---@param self table
---@param unit UnitId
local function UpdateIcons(self, _, unit)
	local element = self.RaidDebuffs
	if not element or not unit or self.unit ~= unit then
		return
	end
	local DB = element.DB
	wipe(found)
	if DB.enabled and not HiddenInPvP(DB) then
		-- A charmed group member is hostile, and dispels do not work on them
		local canDispel = not UnitIsCharmed(unit) and not UnitCanAttack('player', unit)
		for index = 1, MAX_AURAS do
			local name, icon, count, dispelType, duration, expiration, _, _, _, _, _, isBossAura = SUIUF:GetAuraData(unit, index, 'HARMFUL')
			if not name then
				break
			end
			local priority = DebuffPriority(isBossAura, dispelType, canDispel)
			if priority then
				found[#found + 1] = { index = index, priority = priority, icon = icon, count = count, dispelType = dispelType, duration = duration, expiration = expiration }
			end
		end
		table.sort(found, ByPriority)
	end

	local shown = math.min(#found, DB.number or 3)
	for i = 1, shown do
		element.icons[i] = element.icons[i] or CreateIcon(element)
		FillIcon(element.icons[i], found[i], DB)
		element.icons[i]:Show()
	end
	for i = shown + 1, #element.icons do
		element.icons[i]:Hide()
	end
	PlaceIcons(element, shown)
end

---@param frame table
---@param DB table
local function Build(frame, DB)
	local element = CreateFrame('Frame', nil, frame.raised or frame)
	element.DB = DB
	element.icons = {}
	element.SizeChange = SizeChange
	frame.RaidDebuffs = element
end

---@param frame table
---@param settings? table
local function Update(frame, settings)
	local element = frame.RaidDebuffs
	element.DB = settings or element.DB
	SizeChange(element)
end

---@param unitName string
---@param OptionSet AceConfig.OptionsTable
local function Options(unitName, OptionSet)
	local ElementSettings = UF.CurrentSettings[unitName].elements.RaidDebuffs

	local function OptUpdate(option, val)
		UF.CurrentSettings[unitName].elements.RaidDebuffs[option] = val
		UF.DB.UserSettings[UF:GetPresetForFrame(unitName)][unitName].elements.RaidDebuffs[option] = val
		UF.Unit[unitName]:ElementUpdate('RaidDebuffs')
	end

	OptionSet.args.Display = {
		name = L['Display'],
		type = 'group',
		order = 10,
		inline = true,
		args = {
			size = {
				name = L['Icon Size'],
				type = 'range',
				order = 1,
				min = 10,
				max = 60,
				step = 1,
				get = function()
					return ElementSettings.size or 20
				end,
				set = function(_, val)
					OptUpdate('size', val)
				end,
			},
			number = {
				name = L['Icon Count'],
				type = 'range',
				order = 2,
				min = 1,
				max = 10,
				step = 1,
				get = function()
					return ElementSettings.number or 3
				end,
				set = function(_, val)
					OptUpdate('number', val)
				end,
			},
			rows = {
				name = L['Rows'],
				type = 'range',
				order = 3,
				min = 1,
				max = 5,
				step = 1,
				get = function()
					return ElementSettings.rows or 1
				end,
				set = function(_, val)
					OptUpdate('rows', val)
				end,
			},
			spacing = {
				name = L['Spacing'],
				type = 'range',
				order = 4,
				min = 0,
				max = 10,
				step = 1,
				get = function()
					return ElementSettings.spacing or 1
				end,
				set = function(_, val)
					OptUpdate('spacing', val)
				end,
			},
			growthx = {
				name = L['Horizontal Growth'],
				type = 'select',
				order = 5,
				values = {
					LEFT = L['Left'],
					RIGHT = L['Right'],
				},
				get = function()
					return ElementSettings.growthx or 'RIGHT'
				end,
				set = function(_, val)
					OptUpdate('growthx', val)
				end,
			},
			growthy = {
				name = L['Vertical Growth'],
				type = 'select',
				order = 6,
				values = {
					UP = L['Up'],
					DOWN = L['Down'],
				},
				get = function()
					return ElementSettings.growthy or 'DOWN'
				end,
				set = function(_, val)
					OptUpdate('growthy', val)
				end,
			},
			showCooldown = {
				name = L['Show cooldown spiral'],
				type = 'toggle',
				order = 7,
				get = function()
					return ElementSettings.showCooldown ~= false
				end,
				set = function(_, val)
					OptUpdate('showCooldown', val)
				end,
			},
		},
	}

	OptionSet.args.filterInfo = {
		name = L['Filter'],
		type = 'group',
		inline = true,
		order = 20,
		args = {
			filterDesc = {
				name = L['Shows debuffs from bosses first, then the ones you can dispel.'],
				type = 'description',
				order = 1,
				fontSize = 'medium',
				width = 'full',
			},
		},
	}
end

---@type SUI.UF.Elements.Settings
local Settings = {
	enabled = true,
	size = 12,
	number = 3,
	rows = 1,
	spacing = 1,
	growthx = 'RIGHT',
	growthy = 'DOWN',
	showCooldown = true,
	position = {
		anchor = 'BOTTOMLEFT',
		relativePoint = 'BOTTOMLEFT',
		x = 1,
		y = 1,
	},
	retail = {
		filterMode = 'raid_debuffs',
		disableInPvP = true,
	},
	config = {
		type = 'Auras',
		DisplayName = 'Raid Debuffs',
	},
}

UF.Elements:Register('RaidDebuffs', Build, Update, Options, Settings)

if not UF.IsModernOUF then
	SUIUF:AddElement('RaidDebuffs', UpdateIcons, function(self)
		local element = self.RaidDebuffs
		if element then
			element.ForceUpdate = function()
				UpdateIcons(self, 'ForceUpdate', self.unit)
			end
			self:RegisterEvent('UNIT_AURA', UpdateIcons)
			element:Show()
			return true
		end
	end, function(self)
		if self.RaidDebuffs then
			self:UnregisterEvent('UNIT_AURA', UpdateIcons)
			self.RaidDebuffs:Hide()
		end
	end)
end

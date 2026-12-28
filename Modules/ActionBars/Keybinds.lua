---@type SUI
local SUI = SUI
local L = SUI.L
---@class SUI.Module.ActionBars
local module = SUI:GetModule('ActionBars')

local LibKeyBound = LibStub('LibKeyBound-1.0', true)

-- Keys bound to Blizzard's own action commands (ACTIONBUTTON1, MULTIACTIONBAR1BUTTON1 ...)
-- are redirected to SpartanUI's buttons with override bindings. The redirects live on a
-- secure frame so they can be dropped and restored in combat: in pet battles, and in
-- vehicles when Blizzard's vehicle bar is in use, the keys must reach Blizzard's UI.

-- Press and Hold Casting. The game repeats a held spell only when its own key command presses one
-- of its own buttons; a key bound to a click on our button never counts as held. While the player
-- has that game setting on, keys with a Blizzard command keep it, and the hidden Blizzard button
-- the command presses (the "twin" of ours) is given the action slot our button shows. Everything
-- else stays on clicks: spell fly-outs (they would open at the hidden button), vehicles, and
-- pages where a button leaves the vehicle instead of using a slot.
local HOLD_SETTING = 'ActionButtonUseKeyHeldSpell'
local NUM_BUTTONS = 12
local TWIN_NAMES = {
	[1] = 'ActionButton%d',
	[3] = 'MultiBarRightButton%d',
	[4] = 'MultiBarLeftButton%d',
	[5] = 'MultiBarBottomRightButton%d',
	[6] = 'MultiBarBottomLeftButton%d',
	[13] = 'MultiBar5Button%d',
	[14] = 'MultiBar6Button%d',
	[15] = 'MultiBar7Button%d',
}

local controller

-- Runs on a bar after its page changed: hand the new slots to the twins, then route their keys
local TWIN_SNIPPET = [[
	local page = tonumber(self:GetAttribute('state'))
	if not page or page < 1 then
		return
	end
	for i = 1, self:GetAttribute('twinCount') or 0 do
		local twin = self:GetFrameRef('twin' .. i)
		local slot = (page - 1) * 12 + self:GetAttribute('twinSlot' .. i)
		if twin and twin:GetAttribute('action') ~= slot then
			twin:SetAttribute('action', slot)
		end
	end
	local bindings = self:GetFrameRef('bindings')
	if bindings then
		bindings:RunAttribute('RouteKeys', self:GetAttribute('twinFirst'), self:GetAttribute('twinLast'))
	end
]]

-- Point a range of keys at the right place. Only keys whose route changed are bound again.
local ROUTE_SNIPPET = [[
	local first, last = ...
	local mode = self:GetAttribute('mode')
	if self:GetAttribute('suspended') or mode == 'clear' or not first then
		return
	end
	-- With Blizzard's vehicle bar turned off it can stay "shown" out of sight after a vehicle, and
	-- the game would send the main bar's keys to it
	local overrideBar = self:GetAttribute('checkOverride') and self:GetFrameRef('overrideBar')
	local stuck = overrideBar and overrideBar:IsShown()
	for i = first, last do
		local key = self:GetAttribute('bindKey' .. i)
		local target = self:GetAttribute('bindTarget' .. i)
		if key and target then
			local command = self:GetAttribute('bindCommand' .. i)
			local twin = command and self:GetFrameRef('bindTwin' .. i)
			local slot = twin and twin:GetAttribute('action')
			local route = 'click'
			if mode == 'bind' and slot and not self:GetAttribute('flyout' .. slot) and not (stuck and self:GetAttribute('bindMain' .. i)) then
				route = 'command'
			end
			if route ~= self:GetAttribute('route' .. i) then
				self:SetAttribute('route' .. i, route)
				if route == 'command' then
					self:SetBinding(false, key, command)
				else
					self:SetBindingClick(false, key, target, 'Keybind')
				end
			end
		end
	end
]]

local APPLY_SNIPPET = [[
	self:ClearBindings()
	local count = self:GetAttribute('bindCount') or 0
	for i = 1, count do
		self:SetAttribute('route' .. i, nil)
	end
	local mode = self:GetAttribute('mode')
	if self:GetAttribute('suspended') or mode == 'clear' then
		return
	end
	-- An override bar showing a vehicle page counts as a vehicle
	if mode == 'override' then
		local overrideBar = self:GetFrameRef('overrideBar')
		local page = overrideBar and tonumber(overrideBar:GetAttribute('actionpage')) or 0
		if page > 10 or (HasVehicleActionBar and HasVehicleActionBar()) then
			mode = 'vehicle'
		end
	end
	if count > 0 then
		self:RunAttribute('RouteKeys', 1, count)
	end
	if mode == 'bind' and self:GetAttribute('checkOverride') then
		self:CallMethod('QueueOverrideCheck')
	end
	-- Blizzard's vehicle bar is on screen: the first six action keys drive it
	if mode == 'vehicle' then
		for i = 1, 6 do
			local command = 'ACTIONBUTTON' .. i
			for k = 1, select('#', GetBindingKey(command)) do
				local key = select(k, GetBindingKey(command))
				if key and key ~= '' then
					-- The game's own command picks the vehicle button and counts as a key press
					self:SetBinding(true, key, command)
				end
			end
		end
	end
]]

local function GetController()
	if controller then
		return controller
	end
	controller = CreateFrame('Frame', 'SUI_ActionBarBindings', UIParent, 'SecureHandlerStateTemplate')
	controller:SetAttribute('ApplyBindings', APPLY_SNIPPET)
	controller:SetAttribute('RouteKeys', ROUTE_SNIPPET)
	controller.QueueOverrideCheck = function()
		C_Timer.After(1, function()
			module:RunOutOfCombat('overridecheck', module.ReleaseOverrideBar, module)
		end)
	end
	controller:SetAttribute(
		'_onstate-bindmode',
		[[
		self:SetAttribute('mode', newstate)
		self:RunAttribute('ApplyBindings')
	]]
	)
	if OverrideActionBar then
		controller:SetFrameRef('overrideBar', OverrideActionBar)
	end
	return controller
end

---Whether this client has the game's Press and Hold Casting setting.
---@return boolean
function module:HasPressAndHold()
	return TryUseActionButton ~= nil and GetCVar(HOLD_SETTING) ~= nil
end

---Whether the player has it turned on.
---@return boolean
function module:UsesPressAndHold()
	return self:HasPressAndHold() and GetCVarBool(HOLD_SETTING)
end

---Put a vehicle bar away that stayed "shown" out of sight, then route the keys again.
function module:ReleaseOverrideBar()
	if self:UseBlizzardVehicleUI() or not (controller and OverrideActionBar) then
		return
	end
	local inUse = ActionBarController_GetCurrentActionBarState and ActionBarController_GetCurrentActionBarState() == LE_ACTIONBAR_STATE_OVERRIDE
	if not inUse and OverrideActionBar:IsShown() then
		OverrideActionBar:Hide()
	end
	controller:Execute([[ self:RunAttribute('RouteKeys', 1, self:GetAttribute('bindCount') or 0) ]])
end

-- [twin] = our button, to show on ours what the key presses on the twin
local pressTargets = {}
-- Action slots that hold a spell fly-out
local flyoutSlots = {}

---A bar's cast options for its twins, so a key does the same thing on both routes.
---@param bar SUI.ActionBars.ActionBar
function module:SyncTwinCasting(bar)
	if not bar.hasTwins then
		return
	end
	local global, db = self.CurrentSettings, bar:GetDB()
	for i = 1, NUM_BUTTONS do
		local twin = _G[TWIN_NAMES[bar.id]:format(i)]
		twin:SetAttribute('checkselfcast', global.checkSelfCast and true or nil)
		twin:SetAttribute('checkfocuscast', global.checkFocusCast and true or nil)
		twin:SetAttribute('checkmouseovercast', db.mouseoverCast and true or nil)
	end
end

---Make the hidden Blizzard buttons follow a bar, or give them back to the game.
---@param bar SUI.ActionBars.ActionBar
---@param follow boolean
---@return boolean following
local function SetTwins(bar, follow)
	local name = TWIN_NAMES[bar.id]
	if follow then
		for i = 1, NUM_BUTTONS do
			if not (name and _G[name:format(i)]) then
				follow = false
			end
		end
	end
	if follow then
		local offset = bar.appliedOffset or 0
		for i = 1, NUM_BUTTONS do
			local twin = _G[name:format(i)]
			local slot = (i + offset - 1) % NUM_BUTTONS + 1
			bar:SetFrameRef('twin' .. i, twin)
			bar:SetAttribute('twinSlot' .. i, slot)
			if not bar.hasTwins then
				-- Without an ID the button takes its slot from the attribute instead of its bar's page
				twin:SetAttribute('action', (bar.id - 1) * NUM_BUTTONS + slot)
				twin:SetID(0)
			end
			pressTargets[twin] = bar.buttons[i]
		end
		bar.hasTwins = true
		bar:SetFrameRef('bindings', controller)
		bar:SetAttribute('UpdateTwins', TWIN_SNIPPET)
		bar:SetAttribute('twinCount', NUM_BUTTONS)
		module:SyncTwinCasting(bar)
	elseif bar.hasTwins then
		bar.hasTwins = nil
		bar:SetAttribute('twinCount', nil)
		for i = 1, NUM_BUTTONS do
			local twin = _G[name:format(i)]
			pressTargets[twin] = nil
			twin:SetID(i)
			twin:SetAttribute('action', nil)
			twin:SetAttribute('checkselfcast', true)
			twin:SetAttribute('checkfocuscast', true)
			twin:SetAttribute('checkmouseovercast', true)
		end
	end
	return follow
end

---@param slot number
---@return boolean|nil
local function IsFlyout(slot)
	local kind = GetActionInfo(slot)
	return SUI.BlizzAPI.canaccessvalue(kind) and kind == 'flyout' or nil
end

---Tell the key routing which action slots hold a fly-out.
---@param frame Frame
local function UpdateFlyoutSlots(frame)
	for slot = 1, 18 * NUM_BUTTONS do
		local isFlyout = IsFlyout(slot)
		if flyoutSlots[slot] ~= isFlyout then
			flyoutSlots[slot] = isFlyout
			frame:SetAttribute('flyout' .. slot, isFlyout)
		end
	end
end

---The game pushes its own hidden button in; do the same to ours.
---@param twin Button|nil
---@param pressed boolean
local function MirrorPress(twin, pressed)
	local button = twin and pressTargets[twin]
	if button then
		button:SetButtonState(pressed and twin:GetButtonState() == 'PUSHED' and 'PUSHED' or 'NORMAL')
	end
end

local pressHooked = false
local function HookPresses()
	if pressHooked then
		return
	end
	pressHooked = true
	for _, pressed in ipairs({ true, false }) do
		local suffix = pressed and 'Down' or 'Up'
		hooksecurefunc('ActionButton' .. suffix, function(id)
			MirrorPress(_G['ActionButton' .. id], pressed)
		end)
		hooksecurefunc('MultiActionButton' .. suffix, function(barName, id)
			local bar = _G[barName]
			MirrorPress(bar and bar.actionButtons and bar.actionButtons[id], pressed)
		end)
	end
end

---Keep the routing right when a fly-out is placed or removed and when the game setting changes.
local function WatchPressAndHold()
	local watcher = CreateFrame('Frame')
	watcher:RegisterEvent('CVAR_UPDATE')
	watcher:RegisterEvent('ACTIONBAR_SLOT_CHANGED')
	watcher:SetScript('OnEvent', function(_, event, arg)
		if event == 'CVAR_UPDATE' then
			if arg == HOLD_SETTING then
				module:RunOutOfCombat('keybinds', module.UpdateKeybinds, module)
			end
		elseif module.pressAndHoldActive then
			local changed = not arg or arg == 0
			if not changed then
				changed = IsFlyout(arg) ~= flyoutSlots[arg]
			end
			if changed then
				module:RunOutOfCombat('keybinds', module.UpdateKeybinds, module)
			end
		end
	end)
end

---Conditions under which SpartanUI's key redirects step aside.
---@return string
function module:GetBindingDriver()
	local driver = ''
	if SUI.IsRetail or SUI.IsMOP or SUI.IsCata then
		driver = '[petbattle] clear; '
	end
	if self:UseBlizzardVehicleUI() then
		driver = driver .. '[vehicleui] vehicle; [overridebar] override; '
	end
	if self.pressAndHoldActive then
		driver = driver .. '[vehicleui][overridebar][possessbar][shapeshift] click; '
	end
	return driver .. 'bind'
end

---Keys bound to Bartender4's own buttons do nothing once Bartender4 is gone. Move them to
---the matching SpartanUI buttons: bars on Blizzard pages go to Blizzard's binding names,
---so the keys still work if the player switches back to Bartender4.
---Bartender4 binding commands and the SpartanUI command each one moves to.
---@return table<string, string>
function module:GetBartender4BindingMap()
	local map = {}
	for _, id in ipairs(self.ACTION_BAR_IDS) do
		for i = 1, 12 do
			local command = self:GetActionButtonBinding(id, i)
			local abs = (id - 1) * 12 + i
			map[('CLICK BT4Button%d:Keybind'):format(abs)] = command
			map[('CLICK BT4Button%d:LeftButton'):format(abs)] = command
		end
	end
	for i = 1, 10 do
		map[('CLICK BT4PetButton%d:LeftButton'):format(i)] = ('BONUSACTIONBUTTON%d'):format(i)
		map[('CLICK BT4StanceButton%d:LeftButton'):format(i)] = ('SHAPESHIFTBUTTON%d'):format(i)
	end
	return map
end

---How many keys are still bound to Bartender4's buttons.
---@return number
function module:CountBartender4Bindings()
	local count = 0
	for command in pairs(self:GetBartender4BindingMap()) do
		for _, key in ipairs({ GetBindingKey(command) }) do
			if GetBindingAction(key) == command then
				count = count + 1
			end
		end
	end
	return count
end

---@param final? boolean Bindings are surely loaded, so this is the last pass this session
function module:MigrateBartender4Bindings(final)
	if self.bt4BindingsMigrated or _G.Bartender4 or InCombatLockdown() then
		return
	end
	if final then
		self.bt4BindingsMigrated = true
	end
	local moved = self:MigrateBindings(self:GetBartender4BindingMap())
	if moved > 0 then
		SUI:Print((L['Moved %d key bindings from Bartender4 to SpartanUI action bars.']):format(moved))
	end
end

function module:SetupKeybinds()
	GetController()
	if self:HasPressAndHold() then
		WatchPressAndHold()
	end

	-- Key bindings are not loaded yet when the bars are built at login, so the Bartender4
	-- move waits for the first binding update and for entering the world
	self:RegisterEvent('UPDATE_BINDINGS', function()
		module:RunOutOfCombat('bt4bindings', module.MigrateBartender4Bindings, module)
		module:RunOutOfCombat('keybinds', module.UpdateKeybinds, module)
	end)
	local migrateWatcher = CreateFrame('Frame')
	migrateWatcher:RegisterEvent('PLAYER_ENTERING_WORLD')
	migrateWatcher:SetScript('OnEvent', function()
		module:RunOutOfCombat('bt4bindings', module.MigrateBartender4Bindings, module, true)
	end)

	-- The housing editor uses the number keys for its own tools
	if EventRegistry and C_HouseEditor then
		EventRegistry:RegisterCallback('HouseEditor.StateUpdated', function(_, active)
			module:RunOutOfCombat('keybind-suspend', module.SetKeybindsSuspended, module, active and true or false)
		end, self)
	end

	if LibKeyBound then
		LibKeyBound.RegisterCallback(self, 'LIBKEYBOUND_ENABLED', function()
			module.keyBoundMode = true
			module.gridShown = true
			for _, bar in pairs(module.bars) do
				bar:UpdateFade()
			end
			module:UpdateGlobalFade()
		end)
		LibKeyBound.RegisterCallback(self, 'LIBKEYBOUND_DISABLED', function()
			module.keyBoundMode = false
			module.gridShown = false
			for _, bar in pairs(module.bars) do
				bar:UpdateFade()
			end
			module:UpdateGlobalFade()
		end)
	end
end

---@param suspended boolean
function module:SetKeybindsSuspended(suspended)
	local frame = GetController()
	frame:SetAttribute('suspended', suspended or nil)
	frame:Execute([[ self:RunAttribute('ApplyBindings') ]])
end

---Rebuild the key redirect table and re-apply it.
function module:UpdateKeybinds()
	if not self.active then
		return
	end
	if InCombatLockdown() then
		self:RunOutOfCombat('keybinds', self.UpdateKeybinds, self)
		return
	end
	local frame = GetController()
	local hold = self:UsesPressAndHold()
	self.pressAndHoldActive = hold
	if hold then
		HookPresses()
		UpdateFlyoutSlots(frame)
	end
	frame:SetAttribute('checkOverride', hold and OverrideActionBar and not self:UseBlizzardVehicleUI() or nil)

	local count = 0
	for id, bar in self:IterateActionBars() do
		local db = bar and bar:GetDB()
		if bar and self.BLIZZARD_BINDINGS[id] then
			local enabled = db and db.enabled and true or false
			local twins = SetTwins(bar, hold and enabled)
			local first = count + 1
			for i, button in ipairs(enabled and bar.buttons or {}) do
				local command = self:GetActionButtonBinding(id, i)
				if not command:find('^CLICK ') then
					for _, key in ipairs({ GetBindingKey(command) }) do
						count = count + 1
						frame:SetAttribute('bindKey' .. count, key)
						frame:SetAttribute('bindTarget' .. count, button:GetName())
						frame:SetAttribute('bindCommand' .. count, twins and command or nil)
						frame:SetAttribute('bindMain' .. count, id == 1 or nil)
						if twins then
							frame:SetFrameRef('bindTwin' .. count, _G[TWIN_NAMES[id]:format(i)])
						end
					end
				end
			end
			if twins then
				bar:SetAttribute('twinFirst', count >= first and first or nil)
				bar:SetAttribute('twinLast', count)
			end
		end
	end
	-- Drop stale entries left over from a longer previous list
	local old = frame:GetAttribute('bindCount') or 0
	for i = count + 1, old do
		frame:SetAttribute('bindKey' .. i, nil)
		frame:SetAttribute('bindTarget' .. i, nil)
		frame:SetAttribute('bindCommand' .. i, nil)
	end
	frame:SetAttribute('bindCount', count)
	for _, bar in self:IterateActionBars() do
		if bar and bar.hasTwins then
			bar:Execute([[ self:RunAttribute('UpdateTwins') ]])
		end
	end

	UnregisterStateDriver(frame, 'bindmode')
	RegisterStateDriver(frame, 'bindmode', self:GetBindingDriver())
	frame:Execute([[ self:RunAttribute('ApplyBindings') ]])
end

---Toggle hover-to-bind mode.
function module:ToggleKeybindMode()
	if InCombatLockdown() then
		SUI:Print(ERR_NOT_IN_COMBAT)
		return
	end
	if LibKeyBound then
		LibKeyBound:Toggle()
	elseif QuickKeybindFrame then
		QuickKeybindFrame:Show()
	end
end

-- Readable names for the bars without a Blizzard binding, shown in the key bindings screen
for _, barID in ipairs({ 2, 7, 8, 9, 10 }) do
	_G['BINDING_HEADER_SUIBAR' .. barID] = ('SpartanUI %s %d'):format(L['Bar'], barID)
	for i = 1, 12 do
		_G[('BINDING_NAME_CLICK SUI_ActionBar%dButton%d:Keybind'):format(barID, i)] = ('%s %d %s %d'):format(L['Bar'], barID, L['Button'], i)
	end
end

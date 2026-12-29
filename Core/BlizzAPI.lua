--[[
	BlizzAPI.lua - Blizzard API Compatibility Layer

	PURPOSE:
	This file provides wrapper functions for Blizzard APIs that have DIFFERENT signatures
	or return values between WoW versions (Retail vs Classic variants).

	IMPORTANT NOTES:
	- As of Patch 1.15.2 (Dec 2024), many APIs were unified across all WoW versions
	- C_Item.*, C_Spell.*, and C_Container.* APIs are now IDENTICAL across all versions
	- These unified APIs should be called DIRECTLY - no wrapper needed
	- This file should ONLY contain wrappers for APIs that still differ between versions

	UNIFIED APIs (use directly, no wrapper):
	- C_Item.GetItemInfo() - Available in ALL versions (1.15.2+)
	- C_Item.GetDetailedItemLevelInfo() - Available in ALL versions (1.15.2+)
	- C_Spell.GetSpellInfo() - Available in ALL versions
	- C_Container.GetContainerItemInfo() - Available in ALL versions (1.15.0+)
	- C_Container.GetContainerNumSlots() - Available in ALL versions (1.15.0+)

	APIs THAT STILL NEED WRAPPERS:
	- Merchant APIs (C_MerchantFrame vs GetMerchantItemInfo - different return structures)

	USAGE:
	Only add wrappers here when an API has genuinely different signatures or return types
	across WoW versions. Document the differences clearly.
]]
---@class SUI
local SUI = SUI

---@class SUI.BlizzAPI
local BlizzAPI = {}

-- ============================================
-- MERCHANT API
-- ============================================

---@class MerchantItemInfo
---@field name string?
---@field texture number
---@field price number
---@field stackCount number
---@field numAvailable number
---@field isPurchasable boolean
---@field isUsable boolean
---@field hasExtendedCost boolean
---@field currencyID number?
---@field spellID number?
---@field isQuestStartItem boolean?

---Get merchant item info (normalized to retail MerchantItemInfo structure)
---@param index number
---@return MerchantItemInfo
function BlizzAPI.GetMerchantItemInfo(index)
	-- Use modern API if available (retail, or backported to classic)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		return C_MerchantFrame.GetItemInfo(index)
	end

	-- Fallback to classic API, wrap in retail-style table
	---@diagnostic disable-next-line: deprecated
	local name, texture, price, quantity, numAvailable, isPurchasable, isUsable, extendedCost, currencyID, spellID = GetMerchantItemInfo(index)
	return {
		name = name,
		texture = texture,
		price = price,
		stackCount = quantity,
		numAvailable = numAvailable,
		isPurchasable = isPurchasable,
		isUsable = isUsable,
		hasExtendedCost = extendedCost and true or false,
		currencyID = currencyID,
		spellID = spellID,
		isQuestStartItem = false, -- Not available in classic
	}
end

-- ============================================
-- FEATURE DETECTION
-- ============================================

---Check if EditMode is available (being progressively backported to classic clients)
---Prefer checking C_EditMode directly where needed rather than using this wrapper
---@return boolean
function BlizzAPI.HasEditMode()
	return C_EditMode ~= nil
end

---Check whether this client draws the modern MinimapCluster layout.
---Retail and Forever (Classic content on the modern engine) both use it, and the two will
---keep drifting apart, so this only reports what this client has - never that the flavors
---match anywhere else. Themes and the Minimap module both key their layout off this.
---@return boolean
function BlizzAPI.HasModernMinimap()
	return (MinimapCluster and MinimapCluster.IndicatorFrame) and true or false
end

-- ============================================
-- SECRET VALUE API (Retail 12.0.0+)
-- ============================================
-- In Retail WoW 12.0.0+, certain aura properties become "secret values" during combat
-- when viewing other players' auras. These functions provide safe access patterns.
--
-- Classic/TBC/Wrath/Cata/MoP do NOT have secret values - all aura data is accessible.
-- These wrappers return safe defaults when the API doesn't exist.
--
-- Blizzard API reference: https://warcraft.wiki.gg/wiki/API_issecretvalue
-- ============================================

---Check if a value is a "secret value" (inaccessible during combat in Retail)
---Secret values cannot be used in comparisons, arithmetic, or string concatenation.
---@param value any The value to check
---@return boolean isSecret True if the value is secret and cannot be accessed
function BlizzAPI.issecretvalue(value)
	if not issecretvalue then
		return false -- Classic: no secret values exist, value is NOT secret
	end
	return issecretvalue(value)
end

---Check if a single value can be accessed (not a secret value)
---@param value any The value to check
---@return boolean canAccess True if the value can be safely read and used
function BlizzAPI.canaccessvalue(value)
	if not canaccessvalue then
		return true -- Classic: no secret values exist, value IS accessible
	end
	return canaccessvalue(value)
end

---Check if a table's contents can be accessed (no secret values within)
---Used primarily for aura data tables from C_UnitAuras functions.
---@param tbl table The table to check
---@return boolean canAccess True if the table contents can be safely read
function BlizzAPI.canaccesstable(tbl)
	if not canaccesstable then
		return true -- Classic: no secret values exist, table IS accessible
	end
	return canaccesstable(tbl)
end

-- ============================================
-- HIDDEN VALUES WITH A USE (Retail 12.2.0+)
-- ============================================
-- From 12.2.0 on a secret value carries what it may be used for (a bar's length, a yes or no, a
-- color, text, a picture), and the game refuses it everywhere else. Some calls hand out secrets
-- with no use at all. Those need another way, or whatever they drive has to stay off.
-- ============================================

---Whether this client tags secret values with their use.
BlizzAPI.HasSecretCaps = hasallsecretcaps ~= nil

local secretProbe
local secretAccepted = {}

---Whether a value may drive a widget. Plain values always may. A secret one is tried once per
---session and source on a hidden widget of ours, so a source the game opens up later works again.
---@param source string The call the value came from
---@param use 'Toggle'|'Scalar' A yes or no (SetAlphaFromBoolean), or a bar's length (SetValue)
---@param value any May be secret
---@return boolean
function BlizzAPI.CanShowSecret(source, use, value)
	if not BlizzAPI.HasSecretCaps or not issecretvalue(value) then
		return true
	end
	local accepted = secretAccepted[source]
	if accepted == nil then
		if not secretProbe then
			secretProbe = CreateFrame('StatusBar')
			secretProbe:Hide()
		end
		if use == 'Toggle' then
			accepted = pcall(secretProbe.SetAlphaFromBoolean, secretProbe, value, 1, 0)
		else
			accepted = pcall(secretProbe.SetValue, secretProbe, value)
		end
		secretAccepted[source] = accepted
	end
	return accepted
end

---The picture for an aura, as something SetTexture takes.
---A hidden aura icon is not known to be allowed as a picture on clients that tag secrets; the
---spell's own icon always is, and the game looks it up from a hidden spell ID too.
---@param aura table Aura data from C_UnitAuras
---@return number|string|nil icon May be secret
function BlizzAPI.GetAuraIcon(aura)
	local icon = aura.icon
	if not BlizzAPI.HasSecretCaps or not issecretvalue(icon) then
		return icon
	end
	local spellIcon = aura.spellId and C_Spell.GetSpellTexture(aura.spellId)
	return spellIcon or 'Interface\\Icons\\INV_Misc_QuestionMark'
end

---Whether two unit tokens are the same unit, as something SetAlphaFromBoolean takes.
---The game can refuse to show UnitIsUnit's hidden answer. It never hides who a group member is, so
---comparing GUIDs still finds them; two units outside the group then count as different.
---@param unit1 string
---@param unit2 string
---@return boolean same May be secret
function BlizzAPI.IsSameUnit(unit1, unit2)
	local same = UnitIsUnit(unit1, unit2)
	if BlizzAPI.CanShowSecret('UnitIsUnit', 'Toggle', same) then
		return same
	end
	local guid1, guid2 = UnitGUID(unit1), UnitGUID(unit2)
	return BlizzAPI.canaccessvalue(guid1) and BlizzAPI.canaccessvalue(guid2) and guid1 ~= nil and guid1 == guid2
end

---The color a unit's health percent has on a color curve.
---@param calculator table A filled heal prediction calculator
---@param curve table A color curve from 0 to 1
---@return table color May hold secret numbers
function BlizzAPI.GetHealthColor(calculator, curve)
	if BlizzAPI.HasSecretCaps then
		-- The calculator's answer is a number and never a color there; the curve's own answer is one
		return curve:Evaluate(calculator:GetCurrentHealthPercent())
	end
	return calculator:EvaluateCurrentHealthPercent(curve)
end

local thresholdCurves = {}

---An alpha that depends on a health or power percent the game hides from us.
---@param percentFor fun(curve?: table): any Reads the percent, through the curve when given one
---@param threshold number 0 to 1
---@param below number Alpha under the threshold
---@param above number Alpha from the threshold up
---@return number|nil alpha May be secret; only for SetAlpha. nil when the client cannot do this
function BlizzAPI.GetThresholdAlpha(percentFor, threshold, below, above)
	if not (C_CurveUtil and C_CurveUtil.CreateColorCurve) then
		return nil
	end
	local key = ('%.2f|%.2f|%.2f'):format(threshold, below, above)
	local curve = thresholdCurves[key]
	if not curve then
		curve = C_CurveUtil.CreateColorCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, CreateColor(1, 1, 1, below))
		curve:AddPoint(threshold, CreateColor(1, 1, 1, above))
		thresholdCurves[key] = curve
	end
	-- Where secrets carry a use, only the curve's own answer may set an alpha
	local color
	if BlizzAPI.HasSecretCaps then
		color = curve:Evaluate(percentFor())
	else
		color = percentFor(curve)
	end
	return color and color.a
end

-- ============================================
-- DURATION TEXT BINDING (Retail 12.0.7+)
-- ============================================

---@class LuaDurationObject
---@field SetTimeSpan fun(self: LuaDurationObject, startTime: number, endTime: number)
---@field SetTimeFromEnd fun(self: LuaDurationObject, endTime: number, duration: number, modRate?: number)
---@field SetTimeFromStart fun(self: LuaDurationObject, startTime: number, duration: number, modRate?: number)

---@class NumericFormatter
---@field SetDefaultAbbreviation fun(self: NumericFormatter, abbreviation: number)
---@field SetStripIntervalWhitespace fun(self: NumericFormatter, strip: number)
---@field SetMillisecondsThreshold fun(self: NumericFormatter, threshold: number)

---@class DurationTextBindingObject
---@field SetFontString fun(self: DurationTextBindingObject, fontString: FontString)
---@field SetFormatter fun(self: DurationTextBindingObject, formatter: NumericFormatter)
---@field SetDuration fun(self: DurationTextBindingObject, duration: LuaDurationObject)
---@field SetExpiredText fun(self: DurationTextBindingObject, text: string)
---@field SetZeroDurationText fun(self: DurationTextBindingObject, text: string)
---@field SetEnabled fun(self: DurationTextBindingObject, enabled: boolean)
---@field UpdateFontString fun(self: DurationTextBindingObject)

--[[
	Secret-safe live countdown text.

	WoW 12.0 makes aura expirationTime/duration secret values, so addons can no
	longer do arithmetic on them to draw "12s" countdown text on aura icons. Retail
	12.0.7 adds C_DurationUtil.CreateDurationTextBinding: we hand the engine a font
	string plus a (possibly secret) start/end time span, and the engine formats and
	updates the text itself. Our code never reads the secret value.

	Returns nil when the API is unavailable (older Retail / Classic), so callers can
	fall back to their existing OnUpdate path.
]]
local durationBindingAvailable = (C_DurationUtil and C_DurationUtil.CreateDurationTextBinding and C_StringUtil and C_StringUtil.CreateSecondsFormatter) and true or false

---Whether secret-safe duration text binding is supported on this client.
---@return boolean
function BlizzAPI.HasDurationTextBinding()
	return durationBindingAvailable
end

---Build a SecondsFormatter that renders short countdowns (e.g. "1h", "5m", "12s", "3.4").
---Enum/method availability is feature-detected: the formatter still works if a
---given knob is missing on the current build, it just uses the engine default.
---@return NumericFormatter|nil
local function CreateCountdownFormatter()
	local formatter = C_StringUtil.CreateSecondsFormatter()
	if not formatter then
		return nil
	end
	if formatter.SetDefaultAbbreviation and Enum.SecondsFormatterAbbreviation then
		formatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
	end
	if formatter.SetStripIntervalWhitespace and Enum.SecondsFormatterIntervalWhitespace then
		formatter:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.StripIgnoreLocale or Enum.SecondsFormatterIntervalWhitespace.Strip)
	end
	if formatter.SetMillisecondsThreshold then
		formatter:SetMillisecondsThreshold(5)
	end
	return formatter
end

---Create a reusable duration text binding bound to a FontString.
---The binding persists on the FontString; call BindDuration to (re)point it at a span.
---@param fontString FontString The text region to drive
---@return DurationTextBindingObject|nil binding nil if unsupported
function BlizzAPI.CreateDurationText(fontString)
	if not durationBindingAvailable or not fontString then
		return nil
	end
	local binding = C_DurationUtil.CreateDurationTextBinding()
	binding:SetFontString(fontString)
	local formatter = CreateCountdownFormatter()
	if formatter then
		binding:SetFormatter(formatter)
	end
	binding:SetExpiredText('')
	binding:SetZeroDurationText('')
	binding:SetEnabled(true)
	return binding
end

---Point an existing binding at a start/end time span and start updating.
---startTime/endTime may be secret values (e.g. aura.expirationTime) - the engine
---consumes them natively without exposing the value to addon code.
---@param binding DurationTextBindingObject The binding from CreateDurationText
---@param startTime number Span start (GetTime-relative, may be secret)
---@param endTime number Span end (GetTime-relative, may be secret)
function BlizzAPI.BindDuration(binding, startTime, endTime)
	if not binding then
		return
	end
	local duration = C_DurationUtil.CreateDuration()
	duration:SetTimeSpan(startTime, endTime)
	binding:SetDuration(duration)
	binding:SetEnabled(true)
end

---Point a binding at an end time plus a length (the shape aura data comes in).
---expirationTime/length may be secret values (aura.expirationTime / aura.duration);
---the engine consumes them natively, so addon code never reads the secret.
---@param binding DurationTextBindingObject The binding from CreateDurationText
---@param expirationTime number When the span ends (GetTime-relative, may be secret)
---@param length number Total length of the span in seconds (may be secret)
function BlizzAPI.BindDurationFromEnd(binding, expirationTime, length)
	if not binding then
		return
	end
	local duration = C_DurationUtil.CreateDuration()
	duration:SetTimeFromEnd(expirationTime, length)
	binding:SetDuration(duration)
	binding:SetEnabled(true)
end

---Stop a binding from updating and clear its text.
---@param binding DurationTextBindingObject|nil
function BlizzAPI.ClearDuration(binding)
	if not binding then
		return
	end
	binding:SetEnabled(false)
	binding:UpdateFontString()
end

---Whether an addon restriction of the given kind is currently active.
---
---This is not the same question as InCombatLockdown. Restrictions can be on
---while out of combat (an encounter, a mythic+ run, a rated match) and the
---forced CVars turn them on outright, so a lockdown check both misses those
---and defers work that would have been allowed.
---@param which string Key of Enum.AddOnRestrictionType, e.g. 'Combat'
---@return boolean
function BlizzAPI.IsRestricted(which)
	local getState = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState or GetAddOnRestrictionState
	if not getState then
		return false
	end

	local restrictionType = Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType[which]
	if restrictionType == nil then
		return false
	end

	-- Absent on older clients, and it errors rather than returning nil there.
	local ok, state = pcall(getState, restrictionType)
	if not ok or type(state) ~= 'number' then
		return false
	end

	-- Inactive = 0, Activating = 1, Active = 2. Only Active restricts.
	return state > 1
end

---Whether one kind of restriction is active, CVar override included.
---
---Each restriction type has a matching `addon<Type>RestrictionsForced` CVar
---that turns it on outright, so both have to be asked.
---@param which string Key of Enum.AddOnRestrictionType, e.g. 'Combat'
---@return boolean
function BlizzAPI.IsRestrictedBy(which)
	local cvar = 'addon' .. which .. 'RestrictionsForced'
	if GetCVarBool and GetCVarBool(cvar) then
		return true
	end

	return BlizzAPI.IsRestricted(which)
end

---Whether combat restrictions are active, by the game's own reckoning.
---
---Prefer this over InCombatLockdown when the question is "can I touch aura
---state right now", since that is what the restriction actually governs.
---@return boolean
function BlizzAPI.IsCombatRestricted()
	return BlizzAPI.IsRestrictedBy('Combat')
end

---Whether aura state is restricted for any reason.
---
---Combat is not the only one: an encounter, a mythic+ run and a rated match
---each restrict auras on their own, and any of them can be active while out
---of combat. Asking only about combat misses all three. Aura buttons deny addon access for as long
---as auras are secret, so the game's own answer to that counts too.
---@return boolean
function BlizzAPI.AreAurasRestricted()
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then
		return true
	end
	return BlizzAPI.IsRestrictedBy('Combat') or BlizzAPI.IsRestrictedBy('Encounter') or BlizzAPI.IsRestrictedBy('ChallengeMode') or BlizzAPI.IsRestrictedBy('PvPMatch')
end

---Get the colour for a class token, secret or not.
---
---A secret token cannot be used as a table key, which is why the colour
---tables are only reachable when the value is accessible. C_ClassColor
---accepts a secret and does the lookup engine side, so a restricted unit
---still gets its class colour instead of falling back to grey.
---@param classToken? string
---@return table? color A table with r, g and b fields
function BlizzAPI.GetClassColor(classToken)
	if not classToken then
		return nil
	end

	if BlizzAPI.canaccessvalue(classToken) then
		return (_G.CUSTOM_CLASS_COLORS and _G.CUSTOM_CLASS_COLORS[classToken]) or _G.RAID_CLASS_COLORS[classToken]
	end

	if C_ClassColor and C_ClassColor.GetClassColor then
		return C_ClassColor.GetClassColor(classToken)
	end

	return nil
end

---Apply a frame strata, ignoring one that cannot be read.
---
---A frame carrying secret values reports a secret strata, which cannot be
---passed back to SetFrameStrata. A child inherits its parent's strata anyway,
---so skipping the call in that case loses nothing.
---@param frame table The frame to set the strata on
---@param strata? string An explicit strata, used as-is when given
---@param inheritFrom? table Frame to inherit from when no strata is given
function BlizzAPI.SetFrameStrataSafe(frame, strata, inheritFrom)
	if not frame or not frame.SetFrameStrata then
		return
	end

	if not strata and inheritFrom and inheritFrom.GetFrameStrata then
		local inherited = inheritFrom:GetFrameStrata()
		if BlizzAPI.canaccessvalue(inherited) then
			strata = inherited
		end
	end

	if strata then
		frame:SetFrameStrata(strata)
	end
end

SUI.BlizzAPI = BlizzAPI

-- ============================================
-- ARTWORK ACCESSOR FALLBACKS
-- ============================================
-- These three SUI: functions are defined by the Artwork module, but modules and themes
-- that load before it (or run when it is disabled) still call them. Define no-op
-- fallbacks here - BlizzAPI loads ahead of every module, and Artwork overwrites all
-- three unconditionally when it loads, so the real versions always win.

if not SUI.GetActiveStyle then
	---Get the active artwork style name
	---@return string
	function SUI:GetActiveStyle()
		return (SUI.DB and SUI.DB.Artwork and SUI.DB.Artwork.Style) or 'War'
	end
end

if not SUI.SetActiveStyle then
	---Set the active artwork style
	---@param style string
	function SUI:SetActiveStyle(style)
		if SUI.DB and SUI.DB.Artwork then
			SUI.DB.Artwork.Style = style
		end
	end
end

if not SUI.GetArtworkSetting then
	---Get an Artwork module setting (for external modules)
	---@param key string Dot-notation path like 'VehicleUI' or 'Viewport.enabled'
	---@return any
	function SUI:GetArtworkSetting(key)
		return nil
	end
end

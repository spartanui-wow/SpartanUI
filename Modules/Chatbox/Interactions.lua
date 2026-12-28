---@class SUI
local SUI = SUI
local L = SUI.L
---@class SUI.Module.Chatbox
local module = SUI:GetModule('Chatbox')

-- Track last-used chat channel per session

----------------------------------------------------------------------------------------------------
-- Alt+Click Invite
----------------------------------------------------------------------------------------------------

local function OnHyperlinkClick(chatFrame, link, text, button)
	if not module.CurrentSettings.altClickInvite then
		return
	end
	if not IsAltKeyDown() then
		return
	end

	local linkType, playerName = strsplit(':', link, 3)
	if linkType ~= 'player' or not playerName then
		return
	end

	-- Strip realm if same realm
	local name, realm = strsplit('-', playerName)
	local myRealm = GetRealmName():gsub('%s+', '')

	local inviteName
	if realm and realm ~= '' and realm ~= myRealm then
		inviteName = playerName
	else
		inviteName = name
	end

	if C_PartyInfo and C_PartyInfo.InviteUnit then
		C_PartyInfo.InviteUnit(inviteName)
	else
		InviteUnit(inviteName)
	end

	SUI:Print(string.format(L['Invited %s to group'], inviteName))
end

----------------------------------------------------------------------------------------------------
-- /tt - Whisper Target
----------------------------------------------------------------------------------------------------

local function HandleTellTarget()
	if not module.CurrentSettings.tellTarget then
		return
	end

	local target = UnitName('target')
	if not target then
		SUI:Print(L['No target selected'])
		return
	end

	if not UnitIsPlayer('target') then
		SUI:Print(L['Target is not a player'])
		return
	end

	local _, realm = UnitFullName('target')
	if realm and realm ~= '' then
		target = target .. '-' .. realm
	end

	ChatFrame_OpenChat('/w ' .. target .. ' ', DEFAULT_CHAT_FRAME)
end

----------------------------------------------------------------------------------------------------
-- Spam Throttle
----------------------------------------------------------------------------------------------------

local recentMessages = {}
local THROTTLE_CLEANUP_INTERVAL = 30

local function SpamFilter(self, event, msg, sender, ...)
	if not module.CurrentSettings.spamThrottle.enabled then
		return
	end
	if SUI.BlizzAPI.issecretvalue(msg) or SUI.BlizzAPI.issecretvalue(sender) then
		return
	end

	local key = sender .. ':' .. msg
	local now = GetTime()
	local window = module.CurrentSettings.spamThrottle.window or 5
	local threshold = module.CurrentSettings.spamThrottle.threshold or 3

	if not recentMessages[key] then
		recentMessages[key] = { count = 1, first = now, last = now }
		return
	end

	local entry = recentMessages[key]
	if now - entry.first > window then
		-- Reset window
		entry.count = 1
		entry.first = now
		entry.last = now
		return
	end

	entry.count = entry.count + 1
	entry.last = now

	if entry.count > threshold then
		-- Suppress and show count on first suppression
		if entry.count == threshold + 1 then
			local countMsg = string.format('|cff888888[%dx] %s|r', entry.count, msg)
			return false, countMsg, sender, ...
		end
		return true -- suppress completely
	end
end

local function CleanupThrottleCache()
	local now = GetTime()
	for key, entry in pairs(recentMessages) do
		if now - entry.last > 60 then
			recentMessages[key] = nil
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Setup
----------------------------------------------------------------------------------------------------

function module:SetupInteractions()
	if SUI:IsModuleDisabled(module) then
		return
	end

	-- Alt+Click invite
	if module.CurrentSettings.altClickInvite then
		for i = 1, 10 do
			local chatFrame = _G['ChatFrame' .. i]
			if chatFrame then
				chatFrame:HookScript('OnHyperlinkClick', OnHyperlinkClick)
			end
		end
	end

	-- /tt command
	if module.CurrentSettings.tellTarget then
		SLASH_SUITARGETWHISPER1 = '/tt'
		SlashCmdList['SUITARGETWHISPER'] = HandleTellTarget
	end

	-- Spam throttle
	if module.CurrentSettings.spamThrottle.enabled then
		local spamEvents = {
			'CHAT_MSG_SAY',
			'CHAT_MSG_YELL',
			'CHAT_MSG_CHANNEL',
		}
		for _, event in ipairs(spamEvents) do
			ChatFrame_AddMessageEventFilter(event, SpamFilter)
		end

		-- Periodic cleanup
		module:ScheduleRepeatingTimer('SpamThrottleCleanup', THROTTLE_CLEANUP_INTERVAL)
	end

	module.SpamThrottleCleanup = CleanupThrottleCache
end

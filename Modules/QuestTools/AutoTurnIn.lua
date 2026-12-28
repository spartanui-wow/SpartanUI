local SUI, L = SUI, SUI.L
---@class SUI.Module.QuestTools
local module = SUI:GetModule('QuestTools')
----------------------------------------------------------------------------------------------------

function module:InitializeAutoTurnIn()
	-- Nothing special needed, just ensure module functions are available
end

-- Turns quest in printing reward text if `ChatText` option is set.
-- Prints appropriate message if item is taken by greed
-- Equips received reward if such option selected
---@param rewardIndex number
---@return boolean|nil turnedIn
function module:TurnInQuest(rewardIndex)
	local DB = module:GetDB()
	module.debug('TurnInQuest')
	module.debug(rewardIndex)

	if DB.ChatText then
		SUI:Print((UnitName('target') and UnitName('target') or '') .. '\n', GetRewardText())
	end

	if IsAltKeyDown() then
		SUI:Print('Override key held, turn in disabled')
		module:CancelAllTimers()
		return
	end

	if module.Blacklist.isBlacklisted(GetQuestID()) then
		SUI:Print('Quest is blacklisted, not turning in.')
		return
	end

	-- The game asks before it takes gold, so that choice stays with the player
	local money = GetQuestMoneyToGet and GetQuestMoneyToGet() or 0
	if money > 0 then
		module:LeaveToPlayer(L['This quest costs gold to finish, so it was not turned in automatically.'])
		return
	end

	GetQuestReward(rewardIndex)
	return true
end

---Say why a quest was left open, and do not open it again by itself this session.
---@param reason string
function module:LeaveToPlayer(reason)
	SUI:Print(reason)
	local title = GetTitleText()
	if title and title ~= '' then
		module.TempBlackList[title] = true
	end
end

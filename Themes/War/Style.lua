local SUI, L = SUI, SUI.L
---@class SUI.Theme.Tribal : SUI.Theme.StyleBase
local module = SUI:NewModule('Style.War')
local artFrame = CreateFrame('Frame', 'SUI_Art_War', SpartanUI)
module.Settings = {}
----------------------------------------------------------------------------------------------------

function module:OnInitialize()
	SUI.ThemeRegistry:Register({
		name = 'War',
		displayName = 'War',
		apiVersion = 1,
		description = 'Faction-themed interface with sliding action bar trays',
		setup = {
			image = 'Interface\\AddOns\\SpartanUI\\images\\setup\\Style_Frames_War',
		},
		kit = 'war',
		applicableTo = SUI.ThemeArt.ApplicableTo(true),
		artGroups = { graphic = 'War', sections = { 'top', 'bg', 'bottom' } },
	}, function()
		local ImageInfo = {
			Alliance = {
				bg = {
					Coords = { 0.572265625, 0.96875, 0.74609375, 1 },
				},
				top = {
					Coords = { 0.03125, 0.458984375, 0, 0.1796875 },
				},
				bottom = {
					Coords = { 0.03125, 0.458984375, 0.37109375, 0.421875 },
				},
			},
			Horde = {
				bg = {
					Coords = { 0.572265625, 0.96875, 0.74609375, 1 },
				},
				top = {
					Coords = { 0.541015625, 1, 0, 0.1796875 },
				},
				bottom = {
					Coords = { 0.541015625, 1, 0.37109375, 0.421875 },
				},
			},
		}
		local pathFunc = function(frame, position)
			local factionGroup = select(1, UnitFactionGroup('player'))
			if frame then
				factionGroup = select(1, UnitFactionGroup(frame.unit)) or 'Neutral'
			end

			if factionGroup == 'Horde' or factionGroup == 'Alliance' then
				return 'Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\UnitFrames'
			end
			if position == 'bg' then
				return 'Interface\\AddOns\\SpartanUI\\images\\statusbars\\Smoothv2'
			end

			return false
		end
		local TexCoordFunc = function(frame, position)
			local factionGroup = select(1, UnitFactionGroup('player'))
			if frame then
				factionGroup = select(1, UnitFactionGroup(frame.unit)) or 'Neutral'
			end

			if ImageInfo[factionGroup] and ImageInfo[factionGroup][position] then
				return ImageInfo[factionGroup][position].Coords
			else
				return { 1, 1, 1, 1 }
			end
		end

		local barPositions = {
			['BT4BarExtraActionBar'] = 'BOTTOM,SUI_BottomAnchor,TOP,0,70',
			['BT4BarZoneAbilityBar'] = 'BOTTOM,SUI_BottomAnchor,TOP,0,70',
			['MultiCastActionBarFrame'] = 'TOP,SpartanUI,TOP,-280,0',
		}
		if SUI.ModernActionButtons then
			barPositions['BT4BarStanceBar'] = 'TOP,SpartanUI,TOP,-301,0'
			barPositions['BT4BarPetBar'] = 'TOP,SpartanUI,TOP,-558,0'
			barPositions['BT4BarMicroMenu'] = 'TOP,SpartanUI,TOP,324,0'
			barPositions['BT4BarBagBar'] = 'TOP,SpartanUI,TOP,595,0'
		end

		return {
			frames = {
				player = {
					elements = {
						SpartanArt = {
							top = {
								enabled = true,
								graphic = 'War',
							},
							bg = {
								enabled = true,
								graphic = 'War',
							},
							bottom = {
								enabled = true,
								graphic = 'War',
							},
						},
						Name = {
							enabled = true,
							SetJustifyH = 'LEFT',
							position = {
								anchor = 'BOTTOM',
								x = 0,
								y = -16,
							},
						},
						Buffs = {
							position = {
								relativeTo = 'Name',
								y = -15,
							},
						},
						Debuffs = {
							position = {
								relativeTo = 'Name',
								y = -15,
							},
						},
					},
				},
				target = {
					elements = {
						SpartanArt = {
							top = {
								enabled = true,
								graphic = 'War',
							},
							bg = {
								enabled = true,
								graphic = 'War',
							},
							bottom = {
								enabled = true,
								graphic = 'War',
							},
						},
						Name = {
							enabled = true,
							SetJustifyH = 'LEFT',
							position = {
								anchor = 'BOTTOM',
								x = 0,
								y = -16,
							},
						},
						Buffs = {
							position = {
								relativeTo = 'Name',
								y = -5,
							},
						},
						Debuffs = {
							position = {
								relativeTo = 'Name',
								y = -5,
							},
						},
					},
				},
			},
			slidingTrays = {
				left = {
					enabled = true,
					collapsed = false,
				},
				right = {
					enabled = true,
					collapsed = false,
				},
			},
			barPositions = barPositions,
			minimap = SUI.BlizzAPI.HasModernMinimap() and {
				size = { 180, 180 },
				position = 'BOTTOM,SUI_Art_War_Left,BOTTOMRIGHT,-19,-1',
				elements = {
					background = {
						texture = 'Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\minimap',
						size = { 180, 180 },
					},
				},
			} or {
				size = { 140, 140 },
				position = 'BOTTOM,SUI_Art_War_Left,BOTTOMRIGHT,1,-10',
				background = {
					texture = 'Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\minimap',
					size = { 180, 180 },
				},
			},
			unitframes = {
				displayName = 'War',
				setup = {
					image = 'Interface\\AddOns\\SpartanUI\\images\\setup\\Style_Frames_War',
				},
				artwork = {
					top = {
						path = pathFunc,
						TexCoord = TexCoordFunc,
						heightScale = 0.225,
						yScale = -0.0555,
						PVPAlpha = 0.6,
					},
					bg = {
						path = pathFunc,
						TexCoord = TexCoordFunc,
						PVPAlpha = 0.7,
					},
					bottom = {
						path = pathFunc,
						TexCoord = TexCoordFunc,
						heightScale = 0.0825,
						yScale = 0.0223,
						PVPAlpha = 0.7,
					},
				},
				positions = {
					['player'] = 'BOTTOMRIGHT,SUI_BottomAnchor,BOTTOM,-45,250',
				},
			},
			dataBars = SUI.ThemeDataBars.DataBars(SUI.ThemeDataBars.WarId()),
			-- "Match my look" draws the War nameplate style: the player's faction banner behind the bar
			nameplates = {
				style = 'war',
				art = { banner = 'Interface\\AddOns\\SpartanUI\\images\\war\\Nameplate' .. (UnitFactionGroup('Player') == 'Horde' and 'Horde' or 'Alliance') },
			},
			statusBars = {
				Left = {
					bgTexture = 'Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\StatusBar-' .. UnitFactionGroup('Player'),
					alpha = 0.9,
					size = { 370, 20 },
					TooltipSize = { 350, 100 },
					TooltipTextSize = { 330, 80 },
					texCords = { 0.0546875, 0.9140625, 0.5555555555555556, 0 },
					GlowPoint = { x = 1, y = 0 },
					MaxWidth = 18,
					Position = SUI.IsRetail and 'BOTTOMRIGHT,SUI_BottomAnchor,BOTTOM,-40,-2' or 'BOTTOMRIGHT,SUI_BottomAnchor,BOTTOM,-80,-2',
				},
				Right = {
					bgTexture = 'Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\StatusBar-' .. UnitFactionGroup('Player'),
					alpha = 0.9,
					size = { 370, 20 },
					TooltipSize = { 350, 100 },
					TooltipTextSize = { 330, 80 },
					texCords = { 0.0546875, 0.9140625, 0.5555555555555556, 0 },
					GlowPoint = { x = 1, y = 0 },
					MaxWidth = 18,
					Position = SUI.IsRetail and 'BOTTOMLEFT,SUI_BottomAnchor,BOTTOM,100,-2' or 'BOTTOMLEFT,SUI_BottomAnchor,BOTTOM,90,-2',
				},
			},
		}
	end)

	if SUI.Artwork then
		module:CreateArtwork()
	end
end

---Build wizard options for War theme - called by Artwork Options wizard page
---@param frame Frame The container frame to populate
---@param width number Available width
---@return number height Total height used
function module:BuildWizardOptions(frame, width)
	if not LibAT then
		return 0
	end

	local artwork = SUI:GetModule('Artwork', true)
	if not artwork then
		return 0
	end

	local _, h = LibAT.UI.BuildWidgets(frame, {
		trayHeader = {
			type = 'header',
			name = 'Sliding Trays',
			order = 1,
		},
		leftTrayEnable = {
			type = 'checkbox',
			name = 'Enable left tray',
			desc = 'Show the sliding tray on the left side of the action bar',
			order = 2,
			get = function()
				return artwork:GetTraySettings('left').enabled
			end,
			set = function(_, val)
				artwork:SetTraySettings('left', 'enabled', val)
				artwork:trayWatcherEvents()
			end,
		},
		rightTrayEnable = {
			type = 'checkbox',
			name = 'Enable right tray',
			desc = 'Show the sliding tray on the right side of the action bar',
			order = 3,
			get = function()
				return artwork:GetTraySettings('right').enabled
			end,
			set = function(_, val)
				artwork:SetTraySettings('right', 'enabled', val)
				artwork:trayWatcherEvents()
			end,
		},
	}, width)

	frame:SetHeight(h)
	return h
end

function module:OnEnable()
	if SUI:GetActiveStyle() ~= 'War' then
		module:Disable()
	else
		--Setup Sliding Trays
		if SUI.Artwork then
			module:SlidingTrays()
		end

		-- Classic only: the global, TutorialFrameAlertButton and the legacy
		-- CastingBarFrame were all removed on Retail.
		if type(UIParent_ManageFramePositions) == 'function' then
			hooksecurefunc('UIParent_ManageFramePositions', function()
				if TutorialFrameAlertButton then
					TutorialFrameAlertButton:SetParent(Minimap)
					TutorialFrameAlertButton:ClearAllPoints()
					TutorialFrameAlertButton:SetPoint('CENTER', Minimap, 'TOP', -2, 30)
				end
				if CastingBarFrame then
					CastingBarFrame:ClearAllPoints()
					CastingBarFrame:SetPoint('BOTTOM', SUI_Art_War, 'TOP', 0, 90)
				end
			end)
		end

		module:SetupVehicleUI()

		if SUI:IsModuleEnabled('Minimap') then
			module:MiniMap()
		end
	end
end

function module:OnDisable()
	SUI_Art_War:Hide()
	UnregisterStateDriver(SUI_Art_War, 'visibility')
end

--	Module Calls
function module:TooltipLoc(tooltip, parent)
	if parent == 'UIParent' then
		tooltip:ClearAllPoints()
		tooltip:SetPoint('BOTTOMRIGHT', 'SUI_Art_War', 'TOPRIGHT', 0, 10)
	end
end

function module:SetupVehicleUI()
	if SUI:GetArtworkSetting('VehicleUI') then
		RegisterStateDriver(SUI_Art_War, 'visibility', '[overridebar][vehicleui] hide; show')
	end
end

function module:RemoveVehicleUI()
	UnregisterStateDriver(SUI_Art_War, 'visibility')
	SUI_Art_War:Show()
end

function module:CreateArtwork()
	if War_ActionBarPlate then
		return
	end

	-- Set faction-based colors
	local factionColor = { 1, 1, 1, 0.25 } -- Default white
	if UnitFactionGroup('PLAYER') == 'Horde' then
		factionColor = { 1, 0, 0, 0.25 } -- Red for Horde
	else
		factionColor = { 0, 0, 1, 0.25 } -- Blue for Alliance
	end

	local BarBGSettings = {
		name = 'War',
		TexturePath = 'Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\Barbg',
		TexCoord = { 0.07421875, 0.92578125, 0.359375, 0.6796875 },
		alpha = 0.5,
		color = factionColor, -- Pass faction color to the framework
	}

	local plate = CreateFrame('Frame', 'War_ActionBarPlate', SUI_Art_War)
	plate:SetSize(1002, 139)
	plate:SetFrameStrata('BACKGROUND')
	plate:SetFrameLevel(1)
	plate:SetAllPoints(SUI_BottomAnchor)

	for i = 1, 4 do
		plate['BG' .. i] = SUI.Artwork:CreateBarBG(BarBGSettings, i, War_ActionBarPlate)
	end
	plate.BG1:SetPoint('BOTTOMRIGHT', plate, 'BOTTOM', -110, 70)
	plate.BG2:SetPoint('BOTTOMRIGHT', plate, 'BOTTOM', -110, 25)
	plate.BG3:SetPoint('BOTTOMLEFT', plate, 'BOTTOM', 110, 70)
	plate.BG4:SetPoint('BOTTOMLEFT', plate, 'BOTTOM', 110, 25)

	--Setup the Bottom Artwork
	artFrame:SetFrameStrata('BACKGROUND')
	artFrame:SetFrameLevel(1)
	artFrame:SetSize(2, 2)
	artFrame:SetPoint('BOTTOM', SUI_BottomAnchor)

	artFrame.Left = artFrame:CreateTexture('SUI_Art_War_Left', 'BORDER')
	artFrame.Left:SetTexture('Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\Base_Bar_Left')
	artFrame.Left:SetPoint('BOTTOMRIGHT', artFrame, 'BOTTOM', 0, 0)
	artFrame.Left:SetScale(0.75)

	artFrame.Right = artFrame:CreateTexture('SUI_Art_War_Right', 'BORDER')
	artFrame.Right:SetTexture('Interface\\AddOns\\SpartanUI\\Themes\\War\\Images\\Base_Bar_Right')
	artFrame.Right:SetPoint('BOTTOMLEFT', artFrame, 'BOTTOM')
	artFrame.Right:SetScale(0.75)
end

-- Artwork Stuff
function module:SlidingTrays()
	-- Determine faction-based color
	local factionColor = { r = 1, g = 1, b = 1, a = 1 } -- Default white/none
	local faction = UnitFactionGroup('Player')
	if faction == 'Horde' then
		factionColor = { r = 1, g = 0, b = 0, a = 1 } -- Red
	elseif faction == 'Alliance' then
		factionColor = { r = 0, g = 0, b = 1, a = 1 } -- Blue
	end

	local Settings = {
		defaultTrayColor = factionColor,
	}

	SUI.Artwork:SlidingTrays(Settings)

	-- Register frames that this skin places in trays
	SUI.Artwork:RegisterSkinTrayFrames('War', {
		left = 'BT4BarPetBar,BT4BarStanceBar,MultiCastActionBarFrame',
		right = 'BT4BarMicroMenu,BT4BarBagBar',
	})

	local BarSystem = SUI.Handlers.BarSystem
	BarSystem:PositionBar('BT4BarPetBar', 'TOPLEFT', 'SlidingTray_left', 'TOPLEFT', 50, -2)
	BarSystem:PositionBar('BT4BarStanceBar', 'TOPRIGHT', 'SlidingTray_left', 'TOPRIGHT', -50, -2)
	BarSystem:PositionBar('MultiCastActionBarFrame', 'TOPRIGHT', 'SlidingTray_left', 'TOPRIGHT', -20, -2)
	BarSystem:PositionBar('BT4BarMicroMenu', 'TOPLEFT', 'SlidingTray_right', 'TOPLEFT', 50, -2)
	BarSystem:PositionBar('BT4BarBagBar', 'TOPRIGHT', 'SlidingTray_right', 'TOPRIGHT', -100, -2)
end

-- Minimap
function module:MiniMap()
	if Minimap.ZoneText ~= nil then
		Minimap.ZoneText:ClearAllPoints()
		Minimap.ZoneText:SetPoint('TOPLEFT', Minimap, 'BOTTOMLEFT', 0, -5)
		Minimap.ZoneText:SetPoint('TOPRIGHT', Minimap, 'BOTTOMRIGHT', 0, -5)
		Minimap.ZoneText:Hide()
		MinimapZoneText:Show()
	end
end

-- @runtime lua51
-- 12.2.0: every secret carries what it may be used for, and widgets refuse any other. The mock
-- enforces it from Blizzard's docs (SecretCaps, SecretRequiredCaps), so these run on the clients
-- whose docs have them and check what plates fall back to.

local M, H = ...
local S = M.S
M.Login('NameplatesTestHost')
local P = H.FreshCore()
local Secret = P.Secret

local HAS_CAPS = rawget(_G, 'hasallsecretcaps') ~= nil

---A secret the game hands out without any use.
local function Untagged(value)
	return S.Tag(S.Wrap(value), '')
end

local function NeedCaps()
	if not HAS_CAPS then
		skip('secrets have no uses on this client')
	end
end

describe('secret uses: the mock', function()
	it('refuses a secret without the use a widget asks for', function()
		NeedCaps()
		local frame, bar = CreateFrame('Frame'), CreateFrame('StatusBar')
		assert.is_false((pcall(frame.SetAlphaFromBoolean, frame, Untagged(true), 1, 0)))
		assert.is_false((pcall(bar.SetValue, bar, Untagged(5))))
		assert.is_false((pcall(bar.SetStatusBarColor, bar, S.Tag(S.Wrap(1), 'Scalar'), 0, 0)))
		assert.is_true((pcall(bar.SetValue, bar, S.Tag(S.Wrap(5), 'Scalar+Format'))))
		assert.is_true((pcall(frame.SetAlphaFromBoolean, frame, S.Tag(S.Wrap(true), 'Toggle'), 1, 0)))
	end)
end)

describe('secret uses: helpers', function()
	it('tries a source once and remembers the answer', function()
		assert.is_true(Secret.Usable('plain', true))
		assert.is_true(Secret.Usable('nothing', nil))
		NeedCaps()
		assert.is_false(Secret.Usable('spec refused', Untagged(true)))
		assert.is_false(Secret.Usable('spec refused', S.Wrap(true)), 'one try per source')
		assert.is_true(Secret.Usable('spec taken', S.Tag(S.Wrap(true), 'Toggle')))
		assert.is_false(Secret.Usable('spec amount', Untagged(12)))
		assert.is_true(Secret.Usable('spec total', S.Tag(S.Wrap(12), 'Scalar+Format')))
	end)

	it('makes alpha curves whose answer an alpha takes', function()
		if not C_CurveUtil then
			skip('no curves on this client')
		end
		local curve, AddPoint = Secret.CreateAlphaCurve()
		AddPoint(0, 0.75)
		AddPoint(0.5, 0)
		local answer = curve:Evaluate(0.2)
		assert.equal(P.Caps:Get('secretCaps') and answer.a or answer, 0.75)
	end)
end)

describe('secret uses: plates', function()
	local token = 'nameplate12'
	local src, unit

	before_each(function()
		unit = M.AddUnit({ canAttack = true, reaction = 2, health = 300, healthMax = 1000 })
		M.SetToken(token, unit)
		src = P.Source.NewLive(token)
	end)
	after_each(function()
		M.SetRestricted(false)
		M.SetToken(token, nil)
	end)

	it('turns hidden health into a color and an alpha that widgets take', function()
		NeedCaps()
		M.SetRestricted(true)
		local texture = CreateFrame('Frame'):CreateTexture()
		local color = C_CurveUtil.CreateColorCurve()
		color:AddPoint(0, CreateColor(1, 0, 0, 1))
		color:AddPoint(0.5, CreateColor(0, 1, 0, 1))
		local answerSecret = src:HealthPercentSecret(color)
		texture:SetVertexColor(answerSecret.r, answerSecret.g, answerSecret.b, answerSecret.a)
		assert.equal(M.Get(texture, 'vertex')[1], 1)
		local curve, AddPoint = Secret.CreateAlphaCurve()
		AddPoint(0, 0.5)
		AddPoint(0.35, 0)
		texture:SetVertexColor(1, 1, 1, src:HealthAlphaSecret(curve))
		assert.equal(M.Get(texture, 'vertex')[4], 0.5)
	end)

	it('gives no answer where no widget may show it', function()
		NeedCaps()
		M.SetRestricted(true)
		assert.is_nil(src:IsUnitSecret('target'))
		local tank = M.AddUnit({ isPlayer = true, role = 'TANK' })
		M.SetToken('party1', tank)
		M.SetThreat(unit, tank, { status = 3 })
		assert.is_nil(src:IsTankingSecret('party1'))
		M.SetToken('party1', nil)
	end)

	it('shows that another tank holds it from their threat percent', function()
		NeedCaps()
		local tank = M.AddUnit({ isPlayer = true, role = 'TANK' })
		M.SetToken('party1', tank)
		M.SetRestricted(true, { 'threat' })
		local texture = CreateFrame('Frame'):CreateTexture()
		local held = { 0.35, 0.55, 1, 1 }
		for status, want in pairs({ [3] = 0.35, [0] = 0.9 }) do
			M.SetThreat(unit, tank, { status = status })
			texture:SetVertexColor(P.Colors:FoldTankSecret(src, 'party1', held, 0.9, 0.15, 0.15, 1))
			assert.equal(M.Get(texture, 'vertex')[1], want)
		end
		M.SetToken('party1', nil)
	end)
end)

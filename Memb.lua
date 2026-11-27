local Players, UIS, RunService, TweenService, VirtualUser = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("RunService"), game:GetService("TweenService"), game:GetService("VirtualUser")
local player, camera = Players.LocalPlayer, workspace.CurrentCamera
local mouse = player:GetMouse()

local CFG = {
	flySpeed = 50, flyStep = 50, minSpeed = 0, orbitRadius = 10, orbitSpeed = 50, orbitCamDist = 14, orbitCamH = 4,
	freecamMult = 0.65, hoverOffset = 3, boostSpeed = 30, boostStep = 10, jumpBoost = 35, jumpStep = 10,
	antiVoidDist = 30, antiHitBox = 15, touchX = 0.0135, touchY = 0.0115, mouseX = 0.0115, mouseY = 0.0095,
	fovBoost = 20, maxFov = 115, fovLerp = 12, maxAimDist = 50
}

local T = {
	panelBg = Color3.fromRGB(249, 252, 255), headerBg = Color3.fromRGB(220, 239, 255), pillBg = Color3.fromRGB(255, 255, 255),
	btnIce = Color3.fromRGB(235, 246, 255), btnSky = Color3.fromRGB(205, 230, 255), btnSkyDeep = Color3.fromRGB(174, 212, 252),
	btnActive = Color3.fromRGB(42, 124, 224), borderSoft = Color3.fromRGB(172, 206, 246), borderFocus = Color3.fromRGB(72, 150, 242),
	textInk = Color3.fromRGB(17, 43, 79), textSub = Color3.fromRGB(66, 102, 146), textLight = Color3.fromRGB(255, 255, 255),
	dotIdle = Color3.fromRGB(112, 168, 235), dotLive = Color3.fromRGB(52, 211, 153), closeBg = Color3.fromRGB(232, 244, 255),
	closeText = Color3.fromRGB(36, 104, 196), espFill = Color3.fromRGB(72, 158, 255), espOut = Color3.fromRGB(248, 252, 255),
	espBox = Color3.fromRGB(64, 152, 255), espHp = Color3.fromRGB(185, 226, 255), espDist = Color3.fromRGB(222, 240, 255), skel = Color3.fromRGB(108, 184, 255)
}

local flySpeed, activeMode, flying, noclip = CFG.flySpeed, nil, false, false
local toggleKey, waitingForKey, verticalDir = Enum.KeyCode.F, false, 0
local boostSpeedVal, boostSpeedEnabled, cframeSpeedEnabled, airWalkEnabled, airWalkFloorY, savedWalkSpeed = CFG.boostSpeed, false, false, false, nil, nil
local jumpBoostVal, jumpBoostEnabled, cframeJumpEnabled, infJumpEnabled, bunnyHopEnabled = CFG.jumpBoost, false, false, false, false
local savedJumpPower, savedJumpHeight, savedUseJumpPower, cfJumpCd, bhopCd = nil, nil, nil, 0, 0

local aimPlayerEnabled, aimNpcEnabled, aimLockEnabled, silentAimEnabled, wallCheckEnabled = true, false, false, false, true
local shiftLockEnabled, crosshairEnabled, aimAllPlayers = false, false, true
local aimSelectedTargets, silentAimPos, silentAimActive, shiftLockSavedOffset = {}, nil, false, nil

local espPlayerEnabled, espNpcEnabled = true, false
local espHighlightEnabled, espNameEnabled, espHpEnabled, espDistEnabled, espBoxEnabled, espSkeletonEnabled = false, false, false, false, false, false
local xrayEnabled, savedXrayParts, xrayDescConn = false, {}, nil
local selectedTargetName, spectateEnabled, activeSpectatePlr, spectateConn, spectateSavedType, spectateSavedSubject = "Random", false, nil, nil, nil, nil

local antiAfkEnabled, antiFlingEnabled, antiVoidEnabled, antiHitEnabled = false, false, false, false
local afkConn, antiFlingConn, antiVoidCd, savedSpawnCF, cachedHazards, hazardTimer, antiHitTargets = nil, nil, 0, nil, {}, 0, {}

local wallTpEnabled, wallTpCd, anchorPlayerEnabled, safeFallEnabled, spinDodgeEnabled, airWalkPart = false, 0, false, false, false, nil
local blackScreenEnabled, blackScreenOverlay, animConn, crosshairGui = false, nil, nil, nil
local plrEspRecords, npcEspRecords = {}, {}
local npcScanTimer, antiHitScanTimer, espUpdateTimer = 0, 0, 0
local flyConn, renderConn, noclipConn, descConn, camConns, universalConn, jumpReqConn, stateConn, espRenderConn, combatRenderConn = nil, nil, nil, nil, {}, nil, nil, nil, nil, nil

local orbitCenter, orbitAngle, freecamPos, savedHrpCF, savedHrpAnch, savedHipHeight = nil, 0, nil, nil, nil, nil
local camYaw, camPitch, savedCamType, savedCamSub = 0, 0.22, nil, nil
local camTouch, lastCamTouch, rmbDown, lastMouse = nil, nil, false, nil
local origFov, savedCollide, bodyVel, bodyGyro = camera.FieldOfView, {}, nil, nil

local function disc(c) if c then pcall(function() c:Disconnect() end) end end
local function discList(t) for i = #t, 1, -1 do disc(t[i]) t[i] = nil end end
local function getRoot(m) return m and (m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")) end
local function getChar()
	local c = player.Character
	return c, c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end
local function clearMovers()
	if bodyVel then pcall(function() bodyVel:Destroy() end) bodyVel = nil end
	if bodyGyro then pcall(function() bodyGyro:Destroy() end) bodyGyro = nil end
end

local function captureStats(hum)
	if not hum then return end
	if savedWalkSpeed == nil then savedWalkSpeed = hum.WalkSpeed end
	if savedUseJumpPower == nil then
		pcall(function() savedUseJumpPower, savedJumpPower, savedJumpHeight = hum.UseJumpPower, hum.JumpPower, hum.JumpHeight end)
	end
end

local function restoreWalk()
	local _, _, hum = getChar()
	if hum and savedWalkSpeed ~= nil then pcall(function() hum.WalkSpeed = savedWalkSpeed end) end
end

local function restoreJump()
	local _, _, hum = getChar()
	if hum then
		pcall(function()
			if savedUseJumpPower ~= nil then hum.UseJumpPower = savedUseJumpPower end
			if savedJumpPower ~= nil then hum.JumpPower = savedJumpPower end
			if savedJumpHeight ~= nil then hum.JumpHeight = savedJumpHeight end
		end)
	end
end

local function restoreHover()
	local _, _, hum = getChar()
	if hum then
		pcall(function()
			if savedHipHeight ~= nil then hum.HipHeight = savedHipHeight end
			if savedWalkSpeed ~= nil and not boostSpeedEnabled then hum.WalkSpeed = savedWalkSpeed end
		end)
	end
	savedHipHeight = nil
end

local function applyJumpBoost(hum)
	if not hum then return end
	captureStats(hum)
	if jumpBoostEnabled then
		pcall(function()
			if hum.UseJumpPower then hum.JumpPower = math.max(0, (savedJumpPower or 50) + jumpBoostVal)
			else hum.JumpHeight = math.max(0, (savedJumpHeight or 7.2) + jumpBoostVal * 0.14) end
		end)
	else
		restoreJump()
	end
end

local function triggerCfJump()
	if not cframeJumpEnabled or cfJumpCd > 0 then return end
	local _, hrp, hum = getChar()
	if not hrp or not hum or hum.Health <= 0 then return end
	cfJumpCd = 0.22
	pcall(function()
		hrp.CFrame += Vector3.new(0, math.clamp(jumpBoostVal * 0.16, 2, 18), 0)
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, math.clamp(jumpBoostVal * 1.1, 20, 120)), v.Z)
	end)
end

local function autoJump(hum, hrp)
	if not hum or not hrp or hum.Health <= 0 then return end
	pcall(function() hum.Jump = true hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
	if cframeJumpEnabled then triggerCfJump() end
end

local function isGrounded(hum, hrp)
	if not hum or not hrp then return false end
	if hum.FloorMaterial ~= Enum.Material.Air then return true end
	local st = hum:GetState()
	return st == Enum.HumanoidStateType.Running or st == Enum.HumanoidStateType.RunningNoPhysics or st == Enum.HumanoidStateType.Landed
end

local function isJoystickZone(pos)
	local vp = camera.ViewportSize
	return vp.X > 0 and vp.Y > 0 and pos.X < vp.X * 0.42 and pos.Y > vp.Y * 0.35
end

local function bindCamLook()
	discList(camConns)
	camTouch, lastCamTouch, rmbDown, lastMouse = nil, nil, false, nil
	local function canLook() return flying and (activeMode == "Ofly" or activeMode == "Freecam") end

	table.insert(camConns, UIS.InputBegan:Connect(function(inp, gp)
		if not canLook() then return end
		if inp.UserInputType == Enum.UserInputType.Touch and not gp then
			local p = Vector2.new(inp.Position.X, inp.Position.Y)
			if not isJoystickZone(p) and not camTouch then camTouch, lastCamTouch = inp, p end
		elseif inp.UserInputType == Enum.UserInputType.MouseButton2 then
			rmbDown, lastMouse = true, Vector2.new(inp.Position.X, inp.Position.Y)
		end
	end))

	table.insert(camConns, UIS.InputChanged:Connect(function(inp)
		if not canLook() then return end
		local active = (inp.UserInputType == Enum.UserInputType.Touch and inp == camTouch) or (inp.UserInputType == Enum.UserInputType.MouseMovement and rmbDown)
		if not active then return end
		local p = Vector2.new(inp.Position.X, inp.Position.Y)
		local lp = inp.UserInputType == Enum.UserInputType.Touch and lastCamTouch or lastMouse
		if lp then
			local d = p - lp
			local mx = inp.UserInputType == Enum.UserInputType.Touch and CFG.touchX or CFG.mouseX
			local my = inp.UserInputType == Enum.UserInputType.Touch and CFG.touchY or CFG.mouseY
			local maxP = activeMode == "Ofly" and 1.22 or 1.35
			local minP = activeMode == "Ofly" and -0.78 or -1.35
			camYaw -= d.X * mx
			camPitch = math.clamp(camPitch - d.Y * my, minP, maxP)
		end
		if inp.UserInputType == Enum.UserInputType.Touch then lastCamTouch = p else lastMouse = p end
	end))

	table.insert(camConns, UIS.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.Touch and inp == camTouch then camTouch, lastCamTouch = nil, nil
		elseif inp.UserInputType == Enum.UserInputType.MouseButton2 then rmbDown, lastMouse = false, nil end
	end))
end

local function restoreCamAndPlr()
	discList(camConns)
	camTouch, lastCamTouch, rmbDown, lastMouse = nil, nil, false, nil
	local _, hrp, hum = getChar()
	pcall(function()
		camera.CameraType = savedCamType or (not shiftLockEnabled and Enum.CameraType.Custom or camera.CameraType)
		if savedCamSub and savedCamSub.Parent then camera.CameraSubject = savedCamSub elseif hum then camera.CameraSubject = hum end
		if origFov then camera.FieldOfView = origFov end
	end)
	if hrp and savedHrpCF then
		pcall(function()
			hrp.Anchored = savedHrpAnch == true
			hrp.CFrame = savedHrpCF
			hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end)
	end
	savedCamType, savedCamSub, savedHrpCF, savedHrpAnch, orbitCenter, freecamPos = nil, nil, nil, nil, nil, nil
end

local function restoreCollide()
	for part, v in pairs(savedCollide) do
		if part and part.Parent then pcall(function() part.CanCollide = v end) end
	end
	table.clear(savedCollide)
end

local function setPartCollide(part, off)
	if not part or not part:IsA("BasePart") then return end
	if off then
		if savedCollide[part] == nil then savedCollide[part] = part.CanCollide end
		pcall(function() part.CanCollide = false end)
	elseif savedCollide[part] ~= nil then
		pcall(function() part.CanCollide = savedCollide[part] end)
		savedCollide[part] = nil
	end
end

local function setNoclip(state, refreshUi)
	noclip = state
	disc(noclipConn) noclipConn = nil
	disc(descConn) descConn = nil
	local char = player.Character
	if noclip and char then
		for _, o in ipairs(char:GetDescendants()) do if o:IsA("BasePart") then setPartCollide(o, true) end end
		descConn = char.DescendantAdded:Connect(function(o) if noclip and o:IsA("BasePart") then setPartCollide(o, true) end end)
		noclipConn = RunService.Stepped:Connect(function()
			if not noclip or not player.Character then return end
			for _, o in ipairs(player.Character:GetDescendants()) do
				if o:IsA("BasePart") and o.CanCollide then
					if savedCollide[o] == nil then savedCollide[o] = true end
					pcall(function() o.CanCollide = false end)
				end
			end
		end)
	else
		restoreCollide()
	end
	if refreshUi then refreshUi() end
end

local function getFlyVec(hum, basisCF)
	local cf = basisCF or camera.CFrame
	local md = hum.MoveDirection
	local lf = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local rf = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
	local fwd = (md.Magnitude > 0 and lf.Magnitude > 0.001) and md:Dot(lf.Unit) or 0
	local right = (md.Magnitude > 0 and rf.Magnitude > 0.001) and md:Dot(rf.Unit) or 0
	local up = verticalDir + (UIS:IsKeyDown(Enum.KeyCode.Space) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.LeftControl) and 1 or 0)
	return cf.LookVector * fwd + cf.RightVector * right + Vector3.new(0, up, 0)
end

local function stopFly()
	flying, verticalDir = false, 0
	disc(flyConn) flyConn = nil
	disc(renderConn) renderConn = nil
	clearMovers()
	restoreHover()
	restoreCamAndPlr()
	local _, hrp, hum = getChar()
	if hum then pcall(function() hum.PlatformStand = false end) end
	if hrp and not savedHrpCF then
		pcall(function()
			hrp.Anchored = anchorPlayerEnabled
			hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end)
	end
end

local function startFly(mode)
	local _, hrp, hum = getChar()
	if not hrp or not hum then return end
	stopFly()
	captureStats(hum)
	activeMode = mode or activeMode or "CFly"
	flying = true
	origFov = camera.FieldOfView

	if activeMode == "Hfly" then
		savedHipHeight = hum.HipHeight
		pcall(function() hum.PlatformStand = false hum.HipHeight = savedHipHeight + CFG.hoverOffset end)
	elseif activeMode == "Freecam" then
		savedCamType, savedCamSub, savedHrpCF, savedHrpAnch = camera.CameraType, camera.CameraSubject, hrp.CFrame, hrp.Anchored
		freecamPos = camera.CFrame.Position
		local lk = camera.CFrame.LookVector
		camYaw, camPitch = math.atan2(-lk.X, -lk.Z), math.clamp(math.asin(math.clamp(lk.Y, -0.95, 0.95)), -1.35, 1.35)
		pcall(function()
			hrp.Anchored = true
			hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			camera.CameraType = Enum.CameraType.Scriptable
		end)
		bindCamLook()
	else
		pcall(function() hum.PlatformStand = true end)
		if activeMode == "VFly" then
			pcall(function()
				bodyVel = Instance.new("BodyVelocity")
				bodyVel.MaxForce, bodyVel.Velocity, bodyVel.Parent = Vector3.one * 1e6, Vector3.zero, hrp
				bodyGyro = Instance.new("BodyGyro")
				bodyGyro.MaxTorque, bodyGyro.P, bodyGyro.CFrame, bodyGyro.Parent = Vector3.one * 1e6, 1e4, hrp.CFrame, hrp
			end)
		elseif activeMode == "Ofly" then
			savedCamType, savedCamSub = camera.CameraType, camera.CameraSubject
			orbitCenter, orbitAngle = hrp.Position, 0
			local lk = camera.CFrame.LookVector
			camYaw, camPitch = math.atan2(-lk.X, -lk.Z), math.clamp(math.asin(math.clamp(lk.Y, -0.95, 0.95)), -0.78, 1.22)
			pcall(function() camera.CameraType = Enum.CameraType.Scriptable end)
			bindCamLook()
		end
	end

	renderConn = RunService.RenderStepped:Connect(function()
		if not flying then return end
		if activeMode == "Freecam" and freecamPos then
			pcall(function()
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = CFrame.new(freecamPos) * CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0)
			end)
		elseif activeMode == "Ofly" and orbitCenter then
			local rot = CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0)
			local focus = orbitCenter + Vector3.new(0, CFG.orbitCamH * 0.5, 0)
			local cPos = orbitCenter + Vector3.new(0, CFG.orbitCamH, 0) - rot.LookVector * CFG.orbitCamDist
			pcall(function()
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = CFrame.lookAt(cPos, focus)
			end)
		end
	end)

	flyConn = RunService.Heartbeat:Connect(function(dt)
		if not flying then return end
		local _, cHrp, cHum = getChar()
		if not cHrp or not cHum or cHum.Health <= 0 then stopFly() return end
		local spd = (flySpeed > 0) and flySpeed or CFG.orbitSpeed

		if activeMode == "Hfly" then
			local bHip = savedHipHeight or cHum.HipHeight
			local moving = cHum.MoveDirection.Magnitude > 0.01
			pcall(function()
				cHum.PlatformStand = false
				cHum.HipHeight = bHip + CFG.hoverOffset
				cHum.WalkSpeed = moving and flySpeed or (savedWalkSpeed or 16)
			end)
			local tf = moving and math.clamp(origFov + CFG.fovBoost + math.clamp(math.abs(flySpeed) * 0.04, 0, 20), origFov, CFG.maxFov) or origFov
			camera.FieldOfView += (tf - camera.FieldOfView) * math.clamp(dt * CFG.fovLerp, 0, 1)
			return
		end

		if activeMode == "Freecam" then
			if savedHrpCF then
				cHrp.Anchored, cHrp.CFrame = true, savedHrpCF
				cHrp.AssemblyLinearVelocity, cHrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			end
			freecamPos = freecamPos or camera.CFrame.Position
			local vec = getFlyVec(cHum, CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0))
			local moving = vec.Magnitude > 0.01
			if moving then freecamPos += vec.Unit * (spd * CFG.freecamMult) * dt end
			local tf = moving and math.clamp(origFov + CFG.fovBoost + math.clamp(math.abs(spd) * 0.04, 0, 20), origFov, CFG.maxFov) or origFov
			camera.FieldOfView += (tf - camera.FieldOfView) * math.clamp(dt * CFG.fovLerp, 0, 1)
			return
		end

		local vec = getFlyVec(cHum, camera.CFrame)
		local moving = vec.Magnitude > 0.01
		local camCF = camera.CFrame

		if activeMode == "VFly" and bodyVel and bodyGyro then
			cHrp.Anchored = false
			bodyGyro.CFrame = CFrame.lookAt(cHrp.Position, cHrp.Position + camCF.LookVector)
			if moving then bodyVel.Velocity = vec.Unit * spd
			else bodyVel.Velocity, cHrp.AssemblyLinearVelocity = Vector3.zero, Vector3.zero end
		elseif activeMode == "SFly" then
			local pos = cHrp.Position
			local lf = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
			if lf.Magnitude < 0.001 then lf = Vector3.new(0, 0, -1) end
			cHrp.AssemblyLinearVelocity, cHrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			if moving then
				cHrp.Anchored = false
				local hz = Vector3.new(vec.X, 0, vec.Z)
				pos += (hz.Magnitude > 0.01 and hz.Unit * spd * dt or Vector3.zero) + Vector3.new(0, vec.Y * spd * dt, 0)
				cHrp.CFrame = CFrame.lookAt(pos, pos + lf.Unit)
			else
				cHrp.CFrame, cHrp.Anchored = CFrame.lookAt(pos, pos + lf.Unit), true
			end
		elseif activeMode == "Ofly" then
			orbitCenter = orbitCenter or cHrp.Position
			if moving then
				local mf = Vector3.new(vec.X, 0, vec.Z)
				if mf.Magnitude > 0.01 then orbitCenter += mf.Unit * spd * dt end
				orbitCenter += Vector3.new(0, vec.Y * spd * dt, 0)
			end
			orbitAngle = (orbitAngle + (spd / math.max(CFG.orbitRadius, 1)) * dt) % (math.pi * 2)
			local oPos = orbitCenter + Vector3.new(math.cos(orbitAngle) * CFG.orbitRadius, 0, math.sin(orbitAngle) * CFG.orbitRadius)
			local tang = Vector3.new(-math.sin(orbitAngle), 0, math.cos(orbitAngle))
			cHrp.Anchored, cHrp.AssemblyLinearVelocity, cHrp.AssemblyAngularVelocity = true, Vector3.zero, Vector3.zero
			cHrp.CFrame = CFrame.lookAt(oPos, oPos + tang)
		else
			local pos = cHrp.Position
			cHrp.AssemblyLinearVelocity, cHrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			if moving then
				cHrp.Anchored = false
				pos += vec.Unit * spd * dt
				cHrp.CFrame = CFrame.lookAt(pos, pos + camCF.LookVector)
			else
				cHrp.CFrame, cHrp.Anchored = CFrame.lookAt(pos, pos + camCF.LookVector), true
			end
		end

		local tf = (moving or activeMode == "Ofly") and math.clamp(origFov + CFG.fovBoost + math.clamp(math.abs(spd) * 0.05, 0, 25), origFov, CFG.maxFov) or origFov
		camera.FieldOfView += (tf - camera.FieldOfView) * math.clamp(dt * CFG.fovLerp, 0, 1)
	end)
end

local function getHeadPart(model)
	if not model then return nil end
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then return head end
	local r = getRoot(model)
	return (r and r:IsA("BasePart")) and r or nil
end

local function isOnScreen(worldPos)
	local vpPos, onScreen = camera:WorldToViewportPoint(worldPos)
	if not onScreen or vpPos.Z <= 0 then return false end
	local vp = camera.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return true end
	return vpPos.X >= 0 and vpPos.X <= vp.X and vpPos.Y >= 0 and vpPos.Y <= vp.Y
end

local function hasClearLineOfSight(fromPos, targetPart, targetModel)
	local char = player.Character
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local excl = { camera }
	if char then table.insert(excl, char) end
	if targetModel then table.insert(excl, targetModel) end
	rp.FilterDescendantsInstances = excl
	local delta = targetPart.Position - fromPos
	if delta.Magnitude <= 0.1 then return true end
	local res = workspace:Raycast(fromPos, delta, rp)
	if not res or not res.Instance then return true end
	if targetModel and res.Instance:IsDescendantOf(targetModel) then return true end
	return res.Instance.Transparency >= 0.85 or not res.Instance.CanCollide
end

local function canAimAtTarget(fromPos, head, targetModel)
	return head and head.Parent and isOnScreen(head.Position) and (not wallCheckEnabled or hasClearLineOfSight(fromPos, head, targetModel))
end

local function isAimPlayerAllowed(plr)
	if aimAllPlayers then return true end
	for _, flag in pairs(aimSelectedTargets) do if flag then return aimSelectedTargets[plr.Name] == true end end
	return true
end

local function findNearestCombatTarget()
	local char, myHrp = getChar()
	local refPos, camOrigin = (myHrp and myHrp.Position) or camera.CFrame.Position, camera.CFrame.Position
	local bestHead, bestDist = nil, CFG.maxAimDist

	if aimPlayerEnabled then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= player and isAimPlayerAllowed(plr) then
				local tc = plr.Character
				local th = tc and tc:FindFirstChildOfClass("Humanoid")
				if tc and th and th.Health > 0 then
					local head = getHeadPart(tc)
					if head then
						local d = (head.Position - refPos).Magnitude
						if d <= CFG.maxAimDist and d < bestDist and canAimAtTarget(camOrigin, head, tc) then bestDist, bestHead = d, head end
					end
				end
			end
		end
	end

	if aimNpcEnabled then
		for _, obj in ipairs(workspace:GetChildren()) do
			if obj:IsA("Model") and obj ~= char and Players:GetPlayerFromCharacter(obj) == nil then
				local hum = obj:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					local head = getHeadPart(obj)
					if head then
						local d = (head.Position - refPos).Magnitude
						if d <= CFG.maxAimDist and d < bestDist and canAimAtTarget(camOrigin, head, obj) then bestDist, bestHead = d, head end
					end
				end
			end
		end
	end
	return bestHead
end

local function rotateHrpToward(hrp, hum, worldPos)
	if not hrp or not hum or hum.Health <= 0 or flying then return end
	pcall(function()
		local oldAuto = hum.AutoRotate
		hum.AutoRotate = false
		local lookTo = Vector3.new(worldPos.X, hrp.Position.Y, worldPos.Z)
		if (lookTo - hrp.Position).Magnitude > 0.02 then hrp.CFrame = CFrame.lookAt(hrp.Position, lookTo) end
		hum.AutoRotate = oldAuto
	end)
end

local function setShiftLock(state)
	shiftLockEnabled = state
	local _, _, hum = getChar()
	if shiftLockEnabled then
		if shiftLockSavedOffset == nil and hum then pcall(function() shiftLockSavedOffset = hum.CameraOffset end) end
		pcall(function() if hum then hum.CameraOffset = Vector3.new(1.75, 0.25, 0) end end)
	else
		pcall(function() if hum then hum.CameraOffset = shiftLockSavedOffset or Vector3.zero end end)
		shiftLockSavedOffset = nil
	end
end

local function getGuiParent()
	local ok, hui = pcall(function() return gethui and gethui() end)
	return (ok and hui) and hui or player:FindFirstChildOfClass("PlayerGui")
end

local function ensureCrosshair()
	if crosshairGui and crosshairGui.Parent then return crosshairGui end
	local par = getGuiParent()
	if not par then return nil end
	local sg = Instance.new("ScreenGui")
	sg.Name, sg.ResetOnSpawn, sg.IgnoreGuiInset, sg.ZIndexBehavior, sg.Parent = "UniCrosshairGui", false, true, Enum.ZIndexBehavior.Sibling, par
	local root = Instance.new("Frame")
	root.AnchorPoint, root.Position, root.Size, root.BackgroundTransparency, root.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(28, 28), 1, sg
	local dot = Instance.new("Frame")
	dot.AnchorPoint, dot.Position, dot.Size, dot.BackgroundColor3, dot.BorderSizePixel, dot.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(3, 3), T.btnActive, 0, root
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	for _, spec in ipairs({
		{UDim2.new(0.5, -1, 0, 1), UDim2.fromOffset(2, 8)},
		{UDim2.new(0.5, -1, 1, -9), UDim2.fromOffset(2, 8)},
		{UDim2.new(0, 1, 0.5, -1), UDim2.fromOffset(8, 2)},
		{UDim2.new(1, -9, 0.5, -1), UDim2.fromOffset(8, 2)}
	}) do
		local f = Instance.new("Frame")
		f.Position, f.Size, f.BackgroundColor3, f.BorderColor3, f.BorderSizePixel, f.Parent = spec[1], spec[2], T.textLight, T.textInk, 1, root
	end
	crosshairGui = sg
	return sg
end

local function setCrosshair(state)
	crosshairEnabled = state
	local g = ensureCrosshair()
	if g then g.Enabled = crosshairEnabled end
end

local function setupSilentAimHook()
	pcall(function()
		if not getrawmetatable or not setreadonly or not newcclosure then return end
		local mt = getrawmetatable(game)
		if not mt or mt.__uniSilentHooked then return end
		local oldIdx, oldNamecall = mt.__index, mt.__namecall
		setreadonly(mt, false)
		mt.__index = newcclosure(function(self, key)
			if silentAimEnabled and silentAimActive and silentAimPos and self == mouse then
				if key == "Hit" then return CFrame.new(silentAimPos)
				elseif key == "Target" then return nil
				elseif key == "UnitRay" then
					local orig, dir = camera.CFrame.Position, silentAimPos - camera.CFrame.Position
					if dir.Magnitude > 0.001 then return Ray.new(orig, dir.Unit) end
				end
			end
			return oldIdx(self, key)
		end)
		if oldNamecall then
			mt.__namecall = newcclosure(function(self, ...)
				if silentAimEnabled and silentAimActive and silentAimPos and self == camera then
					local mName = (getnamecallmethod and getnamecallmethod()) or ""
					if mName == "ViewportPointToRay" or mName == "ScreenPointToRay" then
						local orig, dir = camera.CFrame.Position, silentAimPos - camera.CFrame.Position
						if dir.Magnitude > 0.001 then return Ray.new(orig, dir.Unit) end
					end
				end
				return oldNamecall(self, ...)
			end)
		end
		mt.__uniSilentHooked = true
		setreadonly(mt, true)
	end)
end

local function stepCombat(dt)
	local _, hrp, hum = getChar()
	local targetHead = (aimLockEnabled or silentAimEnabled) and findNearestCombatTarget() or nil
	if silentAimEnabled and targetHead then
		silentAimActive, silentAimPos = true, targetHead.Position
		rotateHrpToward(hrp, hum, targetHead.Position)
	else
		silentAimActive, silentAimPos = false, nil
		if shiftLockEnabled and hrp and hum and hum.Health > 0 and not flying then
			pcall(function()
				local fl = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
				if fl.Magnitude > 0.01 then hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + fl.Unit) end
			end)
		end
	end
	if aimLockEnabled and targetHead and not flying then
		pcall(function() camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(camera.CFrame.Position, targetHead.Position), math.clamp(dt * 28, 0.25, 1)) end)
	end
end

local function skipXray(part)
	if not part or not part:IsA("BasePart") or part:IsDescendantOf(camera) then return true end
	if player.Character and part:IsDescendantOf(player.Character) then return true end
	for _, plr in ipairs(Players:GetPlayers()) do if plr.Character and part:IsDescendantOf(plr.Character) then return true end end
	local m = part:FindFirstAncestorOfClass("Model")
	return m and m:FindFirstChildOfClass("Humanoid") ~= nil
end

local function applyXrayPart(part)
	if skipXray(part) then return end
	if savedXrayParts[part] == nil then savedXrayParts[part] = part.LocalTransparencyModifier end
	pcall(function() part.LocalTransparencyModifier = math.max(savedXrayParts[part], 0.72) end)
end

local function setXray(state)
	xrayEnabled = state
	disc(xrayDescConn) xrayDescConn = nil
	if xrayEnabled then
		task.spawn(function()
			local n = 0
			for _, o in ipairs(workspace:GetDescendants()) do
				if not xrayEnabled then break end
				if o:IsA("BasePart") then
					applyXrayPart(o)
					n += 1
					if n % 400 == 0 then RunService.Heartbeat:Wait() end
				end
			end
		end)
		xrayDescConn = workspace.DescendantAdded:Connect(function(o) if xrayEnabled and o:IsA("BasePart") then applyXrayPart(o) end end)
	else
		for part, oldM in pairs(savedXrayParts) do if part and part.Parent then pcall(function() part.LocalTransparencyModifier = oldM end) end end
		table.clear(savedXrayParts)
	end
end

local function getOtherPlayers()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do if p ~= player then table.insert(list, p) end end
	table.sort(list, function(a, b) return a.Name:lower() < b.Name:lower() end)
	return list
end

local function pickTarget()
	local others = getOtherPlayers()
	if #others == 0 then return nil end
	if selectedTargetName == "Random" then
		if #others == 1 then return others[1] end
		local cand = {}
		for _, p in ipairs(others) do if p ~= activeSpectatePlr then table.insert(cand, p) end end
		return (cand[1] and cand or others)[math.random(1, #(cand[1] and cand or others))]
	end
	for _, p in ipairs(others) do if p.Name == selectedTargetName then return p end end
	selectedTargetName = "Random"
	return others[math.random(1, #others)]
end

local function stopSpectate()
	spectateEnabled, activeSpectatePlr = false, nil
	disc(spectateConn) spectateConn = nil
	local _, _, hum = getChar()
	pcall(function()
		if not flying then
			camera.CameraType = (spectateSavedType and spectateSavedType ~= Enum.CameraType.Scriptable) and spectateSavedType or Enum.CameraType.Custom
			if spectateSavedSubject and spectateSavedSubject.Parent then camera.CameraSubject = spectateSavedSubject elseif hum then camera.CameraSubject = hum end
		end
	end)
	spectateSavedType, spectateSavedSubject = nil, nil
end

local function startSpectate()
	local tPlr = pickTarget()
	if not tPlr then spectateEnabled = false return end
	stopSpectate()
	spectateEnabled, activeSpectatePlr = true, tPlr
	spectateSavedType = (camera.CameraType ~= Enum.CameraType.Scriptable) and camera.CameraType or Enum.CameraType.Custom
	spectateSavedSubject = camera.CameraSubject
	spectateConn = RunService.RenderStepped:Connect(function()
		if not spectateEnabled or (flying and (activeMode == "Freecam" or activeMode == "Ofly")) then return end
		if not activeSpectatePlr or not activeSpectatePlr.Parent then
			selectedTargetName = "Random"
			activeSpectatePlr = pickTarget()
			if not activeSpectatePlr then stopSpectate() return end
		end
		local tc = activeSpectatePlr.Character
		local th = tc and tc:FindFirstChildOfClass("Humanoid")
		local tr = tc and (tc:FindFirstChild("HumanoidRootPart") or tc:FindFirstChild("Head"))
		if th or tr then
			pcall(function()
				if camera.CameraType == Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Custom end
				camera.CameraSubject = th or tr
			end)
		end
	end)
end

local function setAntiAfk(state)
	antiAfkEnabled = state
	disc(afkConn) afkConn = nil
	if antiAfkEnabled then
		afkConn = player.Idled:Connect(function()
			if antiAfkEnabled then pcall(function() VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.zero) end) end
		end)
	end
end

local function applyAntiFling()
	if not antiFlingEnabled then return end
	local _, myHrp = getChar()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			for _, o in ipairs(plr.Character:GetDescendants()) do if o:IsA("BasePart") and o.CanCollide then pcall(function() o.CanCollide = false end) end end
		end
	end
	if myHrp and not flying then
		pcall(function()
			local lv = myHrp.AssemblyLinearVelocity
			if lv.Magnitude > 140 then myHrp.AssemblyLinearVelocity = Vector3.new(math.clamp(lv.X, -65, 65), math.clamp(lv.Y, -80, 80), math.clamp(lv.Z, -65, 65)) end
			if myHrp.AssemblyAngularVelocity.Magnitude > 25 then myHrp.AssemblyAngularVelocity = Vector3.zero end
		end)
	end
end

local function captureSpawn()
	local _, hrp = getChar()
	if hrp and savedSpawnCF == nil then savedSpawnCF = hrp.CFrame end
end

local function scanHazards()
	table.clear(cachedHazards)
	for _, o in ipairs(workspace:GetDescendants()) do
		if o:IsA("BasePart") then
			local n = o.Name:lower()
			if n:find("void") or n:find("kill") or n:find("death") or n:find("die") or n:find("lava") then table.insert(cachedHazards, o) end
		end
	end
end

local function tpSpawn()
	local _, hrp, hum = getChar()
	if not hrp or not hum or hum.Health <= 0 then return end
	antiVoidCd = 1.0
	local sp = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local cf = (sp and sp:IsA("BasePart")) and (sp.CFrame + Vector3.new(0, sp.Size.Y * 0.5 + 3.5, 0)) or savedSpawnCF
	if cf then
		pcall(function()
			hrp.Anchored, hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity, hrp.CFrame = anchorPlayerEnabled, Vector3.zero, Vector3.zero, cf
		end)
	end
end

local function stepAntiVoid(dt)
	if antiVoidCd > 0 then antiVoidCd = math.max(0, antiVoidCd - dt) end
	if not antiVoidEnabled or antiVoidCd > 0 then return end
	local _, hrp = getChar()
	if not hrp then return end
	hazardTimer += dt
	if hazardTimer >= 2.5 then hazardTimer = 0 scanHazards() end
	local pos, vy = hrp.Position, workspace.FallenPartsDestroyHeight
	if vy and vy > -50000 and (pos.Y - vy) <= CFG.antiVoidDist then tpSpawn() return end
	for i = #cachedHazards, 1, -1 do
		local hp = cachedHazards[i]
		if not hp or not hp.Parent then table.remove(cachedHazards, i)
		else
			local topY = hp.Position.Y + hp.Size.Y * 0.5
			if math.abs(pos.Y - topY) <= CFG.antiVoidDist and math.abs(pos.X - hp.Position.X) <= hp.Size.X * 0.5 + CFG.antiVoidDist and math.abs(pos.Z - hp.Position.Z) <= hp.Size.Z * 0.5 + CFG.antiVoidDist then
				tpSpawn() return
			end
		end
	end
end

local function syncAntiHit()
	if not antiHitEnabled then table.clear(antiHitTargets) return end
	local myChar, active = player.Character, {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			local hrp = getRoot(plr.Character)
			if hrp then local k = "PLR_" .. plr.UserId active[k] = true antiHitTargets[k] = { model = plr.Character, hrp = hrp } end
		end
	end
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj:IsA("Model") and obj ~= myChar and Players:GetPlayerFromCharacter(obj) == nil then
			local hum, hrp = obj:FindFirstChildOfClass("Humanoid"), getRoot(obj)
			if hum and hrp and hum.Health > 0 then local k = "NPC_" .. obj:GetDebugId() active[k] = true antiHitTargets[k] = { model = obj, hrp = hrp } end
		end
	end
	for k in pairs(antiHitTargets) do if not active[k] then antiHitTargets[k] = nil end end
end

local function stepAntiHit()
	if not antiHitEnabled then return end
	local _, myHrp = getChar()
	if not myHrp then return end
	local halfBox, trigR = CFG.antiHitBox * 0.5, CFG.antiHitBox * 0.5 + 4.5
	for _, entry in pairs(antiHitTargets) do
		local m, hrp = entry.model, entry.hrp
		if m and m.Parent and hrp and hrp.Parent then
			local off = myHrp.Position - hrp.Position
			local dist = off.Magnitude
			if dist <= trigR then
				for _, o in ipairs(m:GetDescendants()) do if o:IsA("BasePart") and o.CanCollide then pcall(function() o.CanCollide = false end) end end
				if not flying and dist < (halfBox + 2.5) then
					local push = Vector3.new(off.X, 0, off.Z)
					push = push.Magnitude < 0.01 and Vector3.new(1, 0, 0) or push.Unit
					local tPos = hrp.Position + push * (halfBox + 2.6)
					pcall(function()
						local lookPt = Vector3.new(tPos.X, myHrp.Position.Y, tPos.Z) + myHrp.CFrame.LookVector
						myHrp.CFrame = CFrame.lookAt(Vector3.new(tPos.X, myHrp.Position.Y, tPos.Z), lookPt)
						myHrp.AssemblyLinearVelocity = Vector3.new(0, math.min(myHrp.AssemblyLinearVelocity.Y, 0), 0)
					end)
				end
			end
		end
	end
end

local function ensureAirStep()
	if not airWalkPart or not airWalkPart.Parent then
		local p = Instance.new("Part")
		p.Name, p.Size, p.Anchored, p.CanCollide, p.Transparency = "UniAirWalkStep", Vector3.new(7, 0.5, 7), true, true, 0.72
		pcall(function() p.CastShadow = false end)
		p.Color, p.Material, p.Parent = T.btnSky, Enum.Material.SmoothPlastic, workspace
		airWalkPart = p
	end
	return airWalkPart
end

local function destroyAirStep()
	if airWalkPart then pcall(function() airWalkPart:Destroy() end) airWalkPart = nil end
	airWalkFloorY = nil
end

local function stepAirWalk(dt)
	if not airWalkEnabled or flying then
		if airWalkPart and airWalkPart.CanCollide then airWalkPart.CanCollide, airWalkPart.Transparency = false, 1 end
		return
	end
	local _, hrp, hum = getChar()
	if not hrp or not hum then return end
	airWalkFloorY = airWalkFloorY or (hrp.Position.Y - 3.25)
	if verticalDir < 0 or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
		airWalkFloorY -= 14 * dt
		if airWalkPart then airWalkPart.CanCollide, airWalkPart.Transparency = false, 1 end
		return
	end
	local sp = ensureAirStep()
	sp.CanCollide, sp.Transparency, sp.CFrame = true, 0.72, CFrame.new(hrp.Position.X, airWalkFloorY, hrp.Position.Z)
end

local function setAnchorPlr(state)
	anchorPlayerEnabled = state
	local _, hrp = getChar()
	if hrp then
		pcall(function()
			hrp.Anchored = state
			if state then hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end
		end)
	end
end

local function stepWallTp(dt)
	if wallTpCd > 0 then wallTpCd = math.max(0, wallTpCd - dt) end
	if not wallTpEnabled or wallTpCd > 0 then return end
	local char, hrp, hum = getChar()
	if not char or not hrp or not hum then return end
	local dir = hum.MoveDirection.Magnitude >= 0.05 and Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z) or Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if dir.Magnitude < 0.01 then return end
	dir = dir.Unit
	local rp = RaycastParams.new()
	rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { char, camera }
	local hit = workspace:Raycast(hrp.Position, dir * 3.2, rp)
	if hit and hit.Instance and hit.Instance:IsA("BasePart") then
		local topY = hit.Instance.Position.Y + hit.Instance.Size.Y * 0.5 + 3.2
		if topY > hrp.Position.Y + 1.5 and topY < hrp.Position.Y + 45 then
			wallTpCd = 0.28
			local dest = hit.Position + dir * 2.2
			pcall(function()
				hrp.CFrame = CFrame.new(dest.X, topY, dest.Z) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0)
				hrp.AssemblyLinearVelocity = Vector3.zero
			end)
		end
	end
end

local function gfxDelTex()
	for _, o in ipairs(workspace:GetDescendants()) do
		if o:IsA("Texture") or o:IsA("Decal") then pcall(function() o:Destroy() end)
		elseif o:IsA("BasePart") then pcall(function() o.Material, o.CastShadow = Enum.Material.SmoothPlastic, false end) end
	end
end

local function gfxDelEff()
	for _, o in ipairs(workspace:GetDescendants()) do
		if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Fire") or o:IsA("Smoke") or o:IsA("Sparkles") or o:IsA("PointLight") or o:IsA("SpotLight") or o:IsA("SurfaceLight") or o:IsA("Explosion") or o:IsA("Sound") then
			pcall(function() o:Destroy() end)
		end
	end
	destroyAirStep()
	for _, o in ipairs(workspace:GetChildren()) do if o.Name == "UniAirWalkStep" then pcall(function() o:Destroy() end) end end
end

local function clearModelAnims(m)
	if not m then return end
	local hum = m:FindFirstChildOfClass("Humanoid")
	local anim = hum and hum:FindFirstChildOfClass("Animator")
	if anim then pcall(function() for _, tr in ipairs(anim:GetPlayingAnimationTracks()) do tr:Stop(0) tr:Destroy() end anim:Destroy() end) end
	for _, o in ipairs(m:GetDescendants()) do
		if o:IsA("Animation") or o:IsA("AnimationTrack") then pcall(function() if o:IsA("AnimationTrack") then o:Stop(0) end o:Destroy() end) end
	end
end

local function gfxDelAnim()
	local function sweep()
		local c = player.Character
		if c then clearModelAnims(c) end
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then clearModelAnims(p.Character) end end
		for _, m in ipairs(workspace:GetChildren()) do if m:IsA("Model") and m ~= c and m:FindFirstChildOfClass("Humanoid") then clearModelAnims(m) end end
	end
	sweep()
	disc(animConn)
	animConn = RunService.Heartbeat:Connect(sweep)
end

local function gfxLowChunk()
	pcall(function() workspace.StreamingEnabled, workspace.StreamingMinRadius, workspace.StreamingTargetRadius = true, 24, 64 end)
	local _, hrp = getChar()
	local cp = hrp and hrp.Position or camera.CFrame.Position
	for _, o in ipairs(workspace:GetDescendants()) do
		if o:IsA("BasePart") and not o:IsDescendantOf(player.Character or workspace) then
			pcall(function() if (o.Position - cp).Magnitude > 140 then o.LocalTransparencyModifier = 1 end o.CastShadow = false end)
		end
	end
end

local function gfxDelSkin()
	local function strip(m)
		if not m then return end
		for _, o in ipairs(m:GetDescendants()) do
			if o:IsA("Accessory") or o:IsA("Shirt") or o:IsA("Pants") or o:IsA("ShirtGraphic") or o:IsA("CharacterMesh") or o:IsA("Decal") then pcall(function() o:Destroy() end) end
		end
	end
	if player.Character then strip(player.Character) end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then strip(p.Character) end end
	for _, m in ipairs(workspace:GetChildren()) do if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then strip(m) end end
end

local SKEL_R15 = {
	{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
	{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},{"LowerTorso","LeftUpperLeg"},
	{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"}
}
local SKEL_R6 = {{"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},{"Torso","Left Leg"},{"Torso","Right Leg"}}

local function newSkelSeg(i)
	local b = Instance.new("BoxHandleAdornment")
	b.Name, b.Adornee, b.Color3, b.Transparency, b.AlwaysOnTop, b.ZIndex, b.Visible, b.Parent = "UniSkel_"..i, workspace.Terrain, T.skel, 0.2, true, 4, false, camera
	return b
end

local function hideSkel(segs) if segs then for _, s in ipairs(segs) do if s and s.Parent and s.Visible then s.Visible = false end end end end
local function destroySkel(segs) if segs then for i = #segs, 1, -1 do if segs[i] then pcall(function() segs[i]:Destroy() end) end segs[i] = nil end end end
local function hideRecordVisuals(r)
	if not r then return end
	if r.highlight and r.highlight.Enabled then r.highlight.Enabled = false end
	if r.headGui and r.headGui.Enabled then r.headGui.Enabled = false end
	if r.boxGui and r.boxGui.Enabled then r.boxGui.Enabled = false end
	hideSkel(r.skelSegments)
end

local function updSkel(model, segs, cache, vis)
	if not vis or not model or not model.Parent then hideSkel(segs) return end
	local list = model:FindFirstChild("UpperTorso") and SKEL_R15 or SKEL_R6
	local idx = 0
	for _, pair in ipairs(list) do
		local a, b = pair[1], pair[2]
		local pA = (cache[a] and cache[a].Parent) and cache[a] or model:FindFirstChild(a)
		local pB = (cache[b] and cache[b].Parent) and cache[b] or model:FindFirstChild(b)
		cache[a], cache[b] = pA, pB
		if pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart") then
			local d = pB.Position - pA.Position
			if d.Magnitude > 0.04 then
				idx += 1
				local seg = segs[idx]
				if not seg or not seg.Parent then seg = newSkelSeg(idx) segs[idx] = seg end
				pcall(function() seg.Adornee, seg.Size, seg.CFrame, seg.Visible = workspace.Terrain, Vector3.new(0.11, 0.11, d.Magnitude), CFrame.lookAt((pA.Position + pB.Position) * 0.5, pB.Position), true end)
			end
		end
	end
	for i = idx + 1, #segs do if segs[i] and segs[i].Parent and segs[i].Visible then segs[i].Visible = false end end
end

local function cleanRecord(pool, key)
	local r = pool[key]
	if not r then return end
	disc(r.charConn)
	if r.highlight then pcall(function() r.highlight:Destroy() end) end
	if r.headGui then pcall(function() r.headGui:Destroy() end) end
	if r.boxGui then pcall(function() r.boxGui:Destroy() end) end
	destroySkel(r.skelSegments)
	pool[key] = nil
end

local function buildRecordVisuals(pool, key, model, isNpc, title)
	local r = pool[key] or {}
	pool[key] = r
	r.model, r.isNpc, r.partsCache = model, isNpc, {}
	if r.highlight then pcall(function() r.highlight:Destroy() end) r.highlight = nil end
	if r.headGui then pcall(function() r.headGui:Destroy() end) r.headGui = nil end
	if r.boxGui then pcall(function() r.boxGui:Destroy() end) r.boxGui = nil end
	if not r.skelSegments then r.skelSegments = {} else hideSkel(r.skelSegments) end

	local hrp = model and model.Parent and getRoot(model)
	if not hrp then return end
	local head = model:FindFirstChild("Head") or hrp

	local hl = Instance.new("Highlight")
	hl.Name, hl.Adornee, hl.DepthMode = isNpc and "UniNpcHL" or "UniPlrHL", model, Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor, hl.OutlineColor, hl.FillTransparency, hl.OutlineTransparency, hl.Enabled, hl.Parent = T.espFill, T.espOut, 0.54, 0.1, false, model
	r.highlight = hl

	local hGui = Instance.new("BillboardGui")
	hGui.Name, hGui.Adornee, hGui.Size, hGui.StudsOffset = isNpc and "UniNpcInfo" or "UniPlrInfo", head, UDim2.fromOffset(180, 44), Vector3.new(0, 2.2, 0)
	hGui.AlwaysOnTop, hGui.ResetOnSpawn, hGui.ClipsDescendants, hGui.Enabled, hGui.Parent = true, false, false, false, head

	local lay = Instance.new("UIListLayout")
	lay.HorizontalAlignment, lay.VerticalAlignment, lay.SortOrder, lay.Padding, lay.Parent = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom, Enum.SortOrder.LayoutOrder, UDim.new(0, 1), hGui

	local function mkLbl(name, ord, col, h)
		local l = Instance.new("TextLabel")
		l.Name, l.LayoutOrder, l.Size, l.BackgroundTransparency = name, ord, UDim2.new(1, 0, 0, h), 1
		l.Font, l.TextSize, l.TextColor3, l.TextStrokeColor3, l.TextStrokeTransparency, l.Visible, l.Parent = Enum.Font.GothamBold, 11.5, col, T.textInk, 0.25, false, hGui
		return l
	end

	local nLbl = mkLbl("Name", 1, T.textLight, 14)
	nLbl.Text = isNpc and ("[NPC] " .. title) or title
	r.headGui, r.nameLbl, r.hpLbl, r.distLbl = hGui, nLbl, mkLbl("HP", 2, T.espHp, 13), mkLbl("Dist", 3, T.espDist, 13)

	local bGui = Instance.new("BillboardGui")
	bGui.Name, bGui.Adornee, bGui.Size, bGui.StudsOffset = isNpc and "UniNpcBox" or "UniPlrBox", hrp, UDim2.new(4.2, 0, 5.4, 0), Vector3.new(0, -0.15, 0)
	bGui.AlwaysOnTop, bGui.ResetOnSpawn, bGui.Enabled, bGui.Parent = true, false, false, hrp

	local ob = Instance.new("Frame")
	ob.Size, ob.BackgroundColor3, ob.BackgroundTransparency, ob.BorderSizePixel, ob.Parent = UDim2.fromScale(1, 1), T.espFill, 0.89, 0, bGui
	local os = Instance.new("UIStroke")
	os.Color, os.Thickness, os.Transparency, os.ApplyStrokeMode, os.Parent = T.espBox, 1.6, 0.05, Enum.ApplyStrokeMode.Border, ob

	local ib = Instance.new("Frame")
	ib.Position, ib.Size, ib.BackgroundTransparency, ib.BorderSizePixel, ib.Parent = UDim2.fromOffset(2, 2), UDim2.new(1, -4, 1, -4), 1, 0, ob
	local is = Instance.new("UIStroke")
	is.Color, is.Thickness, is.Transparency, is.ApplyStrokeMode, is.Parent = T.espOut, 0.9, 0.2, Enum.ApplyStrokeMode.Border, ib
	r.boxGui = bGui
end

local function setupPlayerEsp(plr)
	if plr == player then return end
	local k = "PLR_" .. plr.UserId
	cleanRecord(plrEspRecords, k)
	plrEspRecords[k] = { isNpc = false, partsCache = {}, skelSegments = {} }
	local function title() return plr.DisplayName ~= plr.Name and string.format("%s (@%s)", plr.DisplayName, plr.Name) or plr.Name end
	plrEspRecords[k].charConn = plr.CharacterAdded:Connect(function(nc) task.spawn(function() buildRecordVisuals(plrEspRecords, k, nc, false, title()) end) end)
	if plr.Character then task.spawn(function() buildRecordVisuals(plrEspRecords, k, plr.Character, false, title()) end) end
end

local function isRealNpcModel(obj)
	if not obj:IsA("Model") or obj == player.Character or Players:GetPlayerFromCharacter(obj) ~= nil then return false end
	local hum, hrp = obj:FindFirstChildOfClass("Humanoid"), getRoot(obj)
	return hum ~= nil and hrp ~= nil and hum.Health > 0
end

local function syncNpcEspPool()
	if not espNpcEnabled then for k in pairs(npcEspRecords) do cleanRecord(npcEspRecords, k) end return end
	local active = {}
	for _, o in ipairs(workspace:GetChildren()) do
		if isRealNpcModel(o) then
			local k = "NPC_" .. o:GetDebugId()
			active[k] = true
			if not npcEspRecords[k] or npcEspRecords[k].model ~= o then cleanRecord(npcEspRecords, k) buildRecordVisuals(npcEspRecords, k, o, true, o.Name) end
		end
	end
	for k in pairs(npcEspRecords) do if not active[k] then cleanRecord(npcEspRecords, k) end end
end

local function renderEspPool(pool, poolEnabled, originPos, updTxt)
	local anySub = espHighlightEnabled or espNameEnabled or espHpEnabled or espDistEnabled or espBoxEnabled or espSkeletonEnabled
	if not poolEnabled or not anySub then for _, r in pairs(pool) do hideRecordVisuals(r) end return end
	local showH = espNameEnabled or espHpEnabled or espDistEnabled
	for k, r in pairs(pool) do
		local m = r.model
		if not m or not m.Parent then
			if r.isNpc then cleanRecord(pool, k) else hideRecordVisuals(r) end
		else
			local hrp = getRoot(m)
			if not hrp then hideRecordVisuals(r)
			else
				if r.highlight then r.highlight.Enabled = espHighlightEnabled end
				if r.boxGui then r.boxGui.Enabled = espBoxEnabled end
				if r.headGui then r.headGui.Enabled = showH end
				if r.nameLbl then r.nameLbl.Visible = espNameEnabled end
				if r.hpLbl then r.hpLbl.Visible = espHpEnabled end
				if r.distLbl then r.distLbl.Visible = espDistEnabled end
				if showH and updTxt then
					if espHpEnabled and r.hpLbl then
						local hum = m:FindFirstChildOfClass("Humanoid")
						if hum then
							local ch, mh = math.max(0, math.floor(hum.Health + 0.5)), math.max(1, math.floor(hum.MaxHealth + 0.5))
							local rt = math.clamp(ch / mh, 0, 1)
							r.hpLbl.Text = string.format("HP: %d/%d", ch, mh)
							r.hpLbl.TextColor3 = rt > 0.5 and T.espHp or (rt > 0.25 and Color3.fromRGB(253, 224, 71) or Color3.fromRGB(248, 113, 113))
						end
					end
					if espDistEnabled and r.distLbl then r.distLbl.Text = string.format("[%d m]", math.floor((hrp.Position - originPos).Magnitude + 0.5)) end
				end
				updSkel(m, r.skelSegments, r.partsCache, espSkeletonEnabled)
			end
		end
	end
end

local function bindEsp(onListChange)
	disc(espRenderConn) disc(combatRenderConn)
	for _, p in ipairs(Players:GetPlayers()) do if p ~= player then setupPlayerEsp(p) end end
	if espNpcEnabled then syncNpcEspPool() end

	Players.PlayerAdded:Connect(function(p)
		setupPlayerEsp(p)
		if antiHitEnabled then syncAntiHit() end
		if onListChange then onListChange() end
	end)
	Players.PlayerRemoving:Connect(function(p)
		cleanRecord(plrEspRecords, "PLR_" .. p.UserId)
		if selectedTargetName == p.Name then selectedTargetName = "Random" if spectateEnabled then startSpectate() end end
		aimSelectedTargets[p.Name] = nil
		if onListChange then onListChange() end
	end)

	combatRenderConn = RunService.RenderStepped:Connect(function()
		if silentAimEnabled and silentAimActive and silentAimPos and not flying then
			local _, hrp, hum = getChar()
			rotateHrpToward(hrp, hum, silentAimPos)
		end
	end)

	espRenderConn = RunService.RenderStepped:Connect(function(dt)
		if espNpcEnabled then npcScanTimer += dt if npcScanTimer >= 2 then npcScanTimer = 0 syncNpcEspPool() end end
		if antiHitEnabled then antiHitScanTimer += dt if antiHitScanTimer >= 2 then antiHitScanTimer = 0 syncAntiHit() end end
		espUpdateTimer += dt
		local updTxt = espUpdateTimer >= 0.1
		if updTxt then espUpdateTimer = 0 end
		local _, myHrp = getChar()
		local originPos = (myHrp and myHrp.Position) or camera.CFrame.Position
		renderEspPool(plrEspRecords, espPlayerEnabled, originPos, updTxt)
		renderEspPool(npcEspRecords, espNpcEnabled, originPos, updTxt)
	end)
end

local function hookHum(hum)
	disc(stateConn) stateConn = nil
	if not hum then return end
	stateConn = hum.StateChanged:Connect(function(_, ns)
		if not bunnyHopEnabled or flying or bhopCd > 0 then return end
		if ns == Enum.HumanoidStateType.Landed or ns == Enum.HumanoidStateType.Running then
			bhopCd = 0.08
			autoJump(hum, hum.Parent and hum.Parent:FindFirstChild("HumanoidRootPart"))
		end
	end)
end

local function onCharSpawn(newChar)
	savedWalkSpeed, savedJumpPower, savedJumpHeight, savedUseJumpPower, airWalkFloorY = nil, nil, nil, nil, nil
	stopFly()
	setNoclip(false)
	local h, root = newChar:WaitForChild("Humanoid", 10), newChar:WaitForChild("HumanoidRootPart", 10)
	if root and savedSpawnCF == nil then savedSpawnCF = root.CFrame end
	if root and anchorPlayerEnabled then pcall(function() root.Anchored = true end) end
	if h then
		captureStats(h) hookHum(h)
		if shiftLockEnabled then pcall(function() h.CameraOffset = Vector3.new(1.75, 0.25, 0) end) end
		if jumpBoostEnabled then applyJumpBoost(h) end
	end
	if antiHitEnabled then syncAntiHit() end
end

local function bindUniversal()
	disc(universalConn) disc(jumpReqConn) disc(antiFlingConn)
	setupSilentAimHook() captureSpawn() scanHazards()
	antiFlingConn = RunService.Stepped:Connect(function() if antiFlingEnabled then applyAntiFling() end end)
	jumpReqConn = UIS.JumpRequest:Connect(function()
		local _, hrp, hum = getChar()
		if not hrp or not hum or hum.Health <= 0 or flying then return end
		if cframeJumpEnabled then triggerCfJump() end
		if infJumpEnabled then pcall(function() hum.Jump = true hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
	end)
	local _, _, initHum = getChar()
	if initHum then captureStats(initHum) hookHum(initHum) if shiftLockEnabled then pcall(function() initHum.CameraOffset = Vector3.new(1.75, 0.25, 0) end) end end
	player.CharacterAdded:Connect(onCharSpawn)

	universalConn = RunService.Heartbeat:Connect(function(dt)
		cfJumpCd, bhopCd = math.max(0, cfJumpCd - dt), math.max(0, bhopCd - dt)
		stepCombat(dt) stepAntiVoid(dt) stepAntiHit() stepWallTp(dt) stepAirWalk(dt)
		local _, hrp, hum = getChar()
		if not hrp or not hum or hum.Health <= 0 then return end
		captureStats(hum)
		if safeFallEnabled and not flying then pcall(function() local v = hrp.AssemblyLinearVelocity if v.Y < -55 then hrp.AssemblyLinearVelocity = Vector3.new(v.X, -35, v.Z) end end) end
		if spinDodgeEnabled and not flying and not hrp.Anchored then pcall(function() hrp.CFrame *= CFrame.Angles(0, 14 * dt, 0) end) end
		if anchorPlayerEnabled and not flying and not hrp.Anchored then pcall(function() hrp.Anchored = true end) end
		if not (flying and activeMode == "Hfly") then
			if boostSpeedEnabled then
				local ts = math.max(0, (savedWalkSpeed or 16) + boostSpeedVal)
				if hum.WalkSpeed ~= ts then pcall(function() hum.WalkSpeed = ts end) end
			elseif savedWalkSpeed ~= nil and hum.WalkSpeed ~= savedWalkSpeed and not flying then pcall(function() hum.WalkSpeed = savedWalkSpeed end) end
		end
		if cframeSpeedEnabled and not flying and hum.MoveDirection.Magnitude > 0.01 then
			local fd = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
			if fd.Magnitude > 0.001 then pcall(function() hrp.CFrame += fd.Unit * math.max(0, boostSpeedVal) * dt end) end
		end
		if jumpBoostEnabled then applyJumpBoost(hum) end
		if bunnyHopEnabled and not flying and bhopCd <= 0 and isGrounded(hum, hrp) then bhopCd = 0.09 autoJump(hum, hrp) end
	end)
end

local function round(o, r) Instance.new("UICorner", o).CornerRadius = UDim.new(0, r) end
local function stroke(o, col, th, tr)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Transparency, s.ApplyStrokeMode, s.Parent = col, th or 1, tr or 0, Enum.ApplyStrokeMode.Border, o
end

local function drag(frame, onTap, isLockedFn)
	frame.Active = true
	local dragging, moved, dInp, dStart, sPos = false, false, nil, nil, nil
	frame.InputBegan:Connect(function(inp)
		if isLockedFn and isLockedFn() then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, dInp, dStart, sPos = true, false, inp, inp.Position, frame.Position
			inp.Changed:Connect(function()
				if inp.UserInputState == Enum.UserInputState.End then
					local tap = dragging and not moved
					dragging = false
					if tap and onTap and not (isLockedFn and isLockedFn()) then onTap() end
				end
			end)
		end
	end)
	frame.InputChanged:Connect(function(inp)
		if not (isLockedFn and isLockedFn()) and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then dInp = inp end
	end)
	UIS.InputChanged:Connect(function(inp)
		if isLockedFn and isLockedFn() then dragging = false return end
		if dragging and inp == dInp and dStart and sPos then
			local d = inp.Position - dStart
			if d.Magnitude > 5 then moved = true end
			frame.Position = UDim2.new(sPos.X.Scale, sPos.X.Offset + d.X, sPos.Y.Scale, sPos.Y.Offset + d.Y)
		end
	end)
end

local function createGui()
	local pg = getGuiParent()
	if not pg then return end
	local old = pg:FindFirstChild("UniversalGuiV7")
	if old then pcall(function() old:Destroy() end) end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior, gui.Parent = "UniversalGuiV7", false, Enum.ZIndexBehavior.Sibling, pg

	local blk = Instance.new("Frame")
	blk.Name, blk.Size, blk.Position, blk.BackgroundColor3, blk.BorderSizePixel, blk.ZIndex, blk.Visible, blk.Parent =
		"BlackOverlay", UDim2.fromScale(1.2, 1.2), UDim2.fromScale(-0.1, -0.1), Color3.new(), 0, 2, false, gui
	blackScreenOverlay = blk

	local aimMenuOpen, lockedFramePos = false, nil
	local function isGuiLocked() return aimMenuOpen end

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name, toggleBtn.Size, toggleBtn.Position, toggleBtn.BackgroundColor3, toggleBtn.Text, toggleBtn.AutoButtonColor, toggleBtn.BorderSizePixel, toggleBtn.ZIndex, toggleBtn.Parent =
		"ToggleBtn", UDim2.fromOffset(76, 30), UDim2.new(0, 12, 0.36, 0), T.panelBg, "", false, 0, 10, gui
	round(toggleBtn, 11) stroke(toggleBtn, T.borderFocus, 1.3, 0.05)

	local dot = Instance.new("Frame")
	dot.Position, dot.Size, dot.BackgroundColor3, dot.BorderSizePixel, dot.ZIndex, dot.Parent = UDim2.new(0, 9, 0.5, -4), UDim2.fromOffset(8, 8), T.dotIdle, 0, 11, toggleBtn
	round(dot, 99)

	local tLbl = Instance.new("TextLabel")
	tLbl.Position, tLbl.Size, tLbl.BackgroundTransparency, tLbl.TextColor3, tLbl.Font, tLbl.TextSize, tLbl.TextXAlignment, tLbl.Text, tLbl.ZIndex, tLbl.Parent =
		UDim2.fromOffset(21, 0), UDim2.new(1, -25, 1, 0), 1, T.textInk, Enum.Font.GothamBold, 10.5, Enum.TextXAlignment.Left, "Uni v7", 11, toggleBtn

	local pad, gap, hh, bh, tbh, pw = 7, 4, 22, 76, 23, 272
	local ph = pad * 2 + hh + gap + bh + gap + tbh
	local centerPos, startPos = UDim2.new(0.5, -math.floor(pw / 2), 0.5, -math.floor(ph / 2)), UDim2.new(0.5, -math.floor(pw / 2), 0.5, -math.floor(ph / 2) + 14)

	local mf = Instance.new("Frame")
	mf.Size, mf.Position, mf.BackgroundColor3, mf.BackgroundTransparency, mf.BorderSizePixel, mf.ZIndex, mf.Parent =
		UDim2.fromOffset(pw, ph), centerPos, T.panelBg, 0.03, 0, 5, gui
	round(mf, 12) stroke(mf, T.borderSoft, 1.2, 0.1) drag(mf, nil, isGuiLocked)

	local hdr = Instance.new("Frame")
	hdr.Position, hdr.Size, hdr.BackgroundColor3, hdr.BorderSizePixel, hdr.ZIndex, hdr.Parent = UDim2.fromOffset(pad, pad), UDim2.fromOffset(pw - pad * 2, hh), T.headerBg, 0, 6, mf
	round(hdr, 8) stroke(hdr, T.borderSoft, 0.85, 0.2)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position, titleLbl.Size, titleLbl.BackgroundTransparency, titleLbl.TextColor3, titleLbl.Font, titleLbl.TextSize, titleLbl.TextXAlignment, titleLbl.Text, titleLbl.ZIndex, titleLbl.Parent =
		UDim2.fromOffset(8, 0), UDim2.fromOffset(82, hh), 1, T.textInk, Enum.Font.GothamBold, 10.5, Enum.TextXAlignment.Left, "Universal v7", 7, hdr

	local pill = Instance.new("Frame")
	pill.Position, pill.Size, pill.BackgroundColor3, pill.BorderSizePixel, pill.ZIndex, pill.Parent = UDim2.new(1, -108, 0.5, -8), UDim2.fromOffset(82, 16), T.pillBg, 0, 7, hdr
	round(pill, 6) stroke(pill, T.borderSoft, 0.75, 0.25)

	local stLbl = Instance.new("TextLabel")
	stLbl.Size, stLbl.BackgroundTransparency, stLbl.TextColor3, stLbl.Font, stLbl.TextSize, stLbl.Text, stLbl.ZIndex, stLbl.Parent =
		UDim2.fromScale(1, 1), 1, T.textSub, Enum.Font.GothamBold, 9, "FLY • 50", 8, pill

	local minBtn = Instance.new("TextButton")
	minBtn.Position, minBtn.Size, minBtn.BackgroundColor3, minBtn.TextColor3, minBtn.Font, minBtn.TextSize, minBtn.Text, minBtn.BorderSizePixel, minBtn.ZIndex, minBtn.Parent =
		UDim2.new(1, -21, 0.5, -8), UDim2.fromOffset(17, 16), T.closeBg, T.closeText, Enum.Font.GothamBold, 11.5, "−", 0, 7, hdr
	round(minBtn, 5) stroke(minBtn, T.borderSoft, 0.75, 0.2)

	local iw, by, tby = pw - pad * 2, pad + hh + gap, pad + hh + gap + bh + gap
	local function mkPage(name)
		local p = Instance.new("Frame")
		p.Name, p.Position, p.Size, p.BackgroundTransparency, p.BorderSizePixel, p.ZIndex, p.Visible, p.Parent = name, UDim2.fromOffset(pad, by), UDim2.fromOffset(iw, bh), 1, 0, 6, false, mf
		return p
	end

	local pages = { Fly = mkPage("FlyPage"), Walk = mkPage("WalkPage"), Jump = mkPage("JumpPage"), Anti = mkPage("AntiPage"), Player = mkPage("PlayerPage"), Graphic = mkPage("GraphicPage") }
	local scrollHints = {}

	local function attachScrollHint(sf)
		local cue = Instance.new("TextLabel")
		cue.Name, cue.AnchorPoint, cue.Position, cue.Size, cue.BackgroundColor3, cue.BackgroundTransparency, cue.BorderSizePixel, cue.Font, cue.TextSize, cue.TextColor3, cue.Text, cue.ZIndex, cue.Active, cue.Parent =
			"MoreBelowCue", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, 0), UDim2.new(1, -10, 0, 12), T.headerBg, 0.25, 0, Enum.Font.GothamBold, 8, T.textSub, "▼ cuộn thêm", 12, false, sf
		round(cue, 4)
		local function updHint()
			if not sf.Visible then cue.Visible = false return end
			local maxY = math.max(0, sf.CanvasSize.Y.Offset - sf.AbsoluteSize.Y)
			cue.Visible = maxY > 4 and sf.CanvasPosition.Y < (maxY - 4)
		end
		sf:GetPropertyChangedSignal("CanvasPosition"):Connect(updHint)
		sf:GetPropertyChangedSignal("CanvasSize"):Connect(updHint)
		sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(updHint)
		sf:GetPropertyChangedSignal("Visible"):Connect(updHint)
		scrollHints[sf] = updHint
		updHint()
	end

	local function mkScrollPage(name, canvasH)
		local sf = Instance.new("ScrollingFrame")
		sf.Name, sf.Position, sf.Size, sf.BackgroundTransparency, sf.BorderSizePixel, sf.ZIndex, sf.Visible, sf.Parent = name, UDim2.fromOffset(pad, by), UDim2.fromOffset(iw, bh), 1, 0, 6, false, mf
		sf.ScrollingDirection, sf.ScrollBarThickness, sf.ScrollBarImageColor3, sf.ScrollBarImageTransparency, sf.CanvasSize, sf.ElasticBehavior =
			Enum.ScrollingDirection.Y, 3, T.borderFocus, 0.25, UDim2.fromOffset(0, canvasH), Enum.ElasticBehavior.WhenScrollable
		attachScrollHint(sf)
		return sf
	end

	pages.Combat = mkScrollPage("CombatPage", 94)
	pages.Visual = mkScrollPage("VisualPage", 122)

	local posTween
	local function cancelPosTween() if posTween then pcall(function() posTween:Cancel() end) posTween = nil end end

	local function mkBtn(par, name, x, y, w, h, bg, fg, txt, fs)
		local b = Instance.new("TextButton")
		b.Name, b.Position, b.Size, b.BackgroundColor3, b.TextColor3, b.Font, b.TextSize, b.Text, b.BorderSizePixel, b.ZIndex, b.Parent =
			name, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), bg, fg or T.textInk, Enum.Font.GothamBold, fs or 10, txt, 0, 7, par
		round(b, 7) stroke(b, T.borderSoft, 0.85, 0.18)
		return b
	end

	local function mkBox(par, name, x, y, w, h, val, fs)
		local bx = Instance.new("TextBox")
		bx.Name, bx.Position, bx.Size, bx.BackgroundColor3, bx.TextColor3, bx.Font, bx.TextSize, bx.ClearTextOnFocus, bx.Text, bx.BorderSizePixel, bx.ZIndex, bx.Parent =
			name, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), T.pillBg, T.textInk, Enum.Font.GothamBold, fs or 10.5, false, tostring(val), 0, 7, par
		round(bx, 7) stroke(bx, T.borderFocus, 1.05, 0)
		return bx
	end

	local mw = math.floor((iw - 15) / 6)
	local cflyBtn = mkBtn(pages.Fly, "CFly", 0, 0, mw, 22, T.btnSky, T.textInk, "CFly", 9.5)
	local vflyBtn = mkBtn(pages.Fly, "VFly", mw + 3, 0, mw, 22, T.btnSky, T.textInk, "VFly", 9.5)
	local sflyBtn = mkBtn(pages.Fly, "SFly", (mw + 3)*2, 0, mw, 22, T.btnSky, T.textInk, "Sfly", 9.5)
	local oflyBtn = mkBtn(pages.Fly, "OFly", (mw + 3)*3, 0, mw, 22, T.btnSky, T.textInk, "Ofly", 9.5)
	local fcamBtn = mkBtn(pages.Fly, "FCam", (mw + 3)*4, 0, mw, 22, T.btnSky, T.textInk, "FCam", 9.5)
	local hflyBtn = mkBtn(pages.Fly, "HFly", (mw + 3)*5, 0, iw - (mw + 3)*5, 22, T.btnSky, T.textInk, "Hfly", 9.5)
	local bw = iw - 76
	local flyMinusBtn = mkBtn(pages.Fly, "FlyMinus", 0, 26, 34, 22, T.btnSky, T.textInk, "-", 12.5)
	local flySpeedBox = mkBox(pages.Fly, "FlySpeedBox", 38, 26, bw, 22, flySpeed, 10.5)
	local flyPlusBtn = mkBtn(pages.Fly, "FlyPlus", 42 + bw, 26, 34, 22, T.btnSkyDeep, T.textInk, "+", 12.5)
	local upBtn = mkBtn(pages.Fly, "Up", 0, 52, 44, 22, T.btnIce, T.textInk, "up", 9.5)
	local downBtn = mkBtn(pages.Fly, "Down", 48, 52, 44, 22, T.btnIce, T.textInk, "down", 9.5)
	local flyNoclipBtn = mkBtn(pages.Fly, "FlyNoclip", 96, 52, 54, 22, T.btnSky, T.textInk, "Noclip", 9)
	local keyBtn = mkBtn(pages.Fly, "KeyBtn", 154, 52, 38, 22, T.btnIce, T.textInk, toggleKey.Name, 9)
	local setKeyBtn = mkBtn(pages.Fly, "SetKey", 196, 52, iw - 196, 22, T.btnSky, T.textInk, "SetKey", 9)

	local wbw, whw = iw - 80, math.floor((iw - 4) / 2)
	local boostMinusBtn = mkBtn(pages.Walk, "BoostMinus", 0, 0, 36, 22, T.btnSky, T.textInk, "-", 12.5)
	local boostSpeedBox = mkBox(pages.Walk, "BoostSpeedBox", 40, 0, wbw, 22, boostSpeedVal, 10.5)
	local boostPlusBtn = mkBtn(pages.Walk, "BoostPlus", 44 + wbw, 0, 36, 22, T.btnSkyDeep, T.textInk, "+", 12.5)
	local boostToggleBtn = mkBtn(pages.Walk, "BoostToggle", 0, 26, whw, 22, T.btnSky, T.textInk, "Boost: OFF", 9.5)
	local cfSpeedToggleBtn = mkBtn(pages.Walk, "CFSpeedToggle", whw + 4, 26, iw - whw - 4, 22, T.btnSky, T.textInk, "CF Speed: OFF", 9.5)
	local airWalkBtn = mkBtn(pages.Walk, "AirWalkToggle", 0, 52, iw, 22, T.btnIce, T.textInk, "Air Walk: OFF", 9.5)

	local jbw, jtw = iw - 164, math.floor((iw - 8) / 3)
	local jumpMinusBtn = mkBtn(pages.Jump, "JumpMinus", 0, 0, 30, 23, T.btnSky, T.textInk, "-", 12)
	local jumpBoostBox = mkBox(pages.Jump, "JumpBoostBox", 34, 0, jbw, 23, jumpBoostVal, 10.5)
	local jumpPlusBtn = mkBtn(pages.Jump, "JumpPlus", 38 + jbw, 0, 30, 23, T.btnSkyDeep, T.textInk, "+", 12)
	local jumpToggleBtn = mkBtn(pages.Jump, "JumpToggle", 72 + jbw, 0, 92, 23, T.btnSky, T.textInk, "Jump Boost: OFF", 9.5)
	local cfJumpBtn = mkBtn(pages.Jump, "CFJumpToggle", 0, 27, jtw, 25, T.btnIce, T.textInk, "CF Jump: OFF", 9.5)
	local infJumpBtn = mkBtn(pages.Jump, "InfJumpToggle", jtw + 4, 27, jtw, 25, T.btnIce, T.textInk, "Inf Jump: OFF", 9.5)
	local bhopBtn = mkBtn(pages.Jump, "BHopToggle", (jtw + 4)*2, 27, iw - (jtw + 4)*2, 25, T.btnIce, T.textInk, "Bunny Hop: OFF", 9.5)

	local cScroll, cw = pages.Combat, iw - 6
	local chw, ctw = math.floor((cw - 3) / 2), math.floor((cw - 6) / 3)
	local aimPlrBtn = mkBtn(cScroll, "AimPlayer", 0, 0, chw, 20, T.btnActive, T.textLight, "Aim Player: ON", 9)
	local aimNpcBtn = mkBtn(cScroll, "AimNpc", chw + 3, 0, cw - chw - 3, 20, T.btnSky, T.textInk, "Aim NPC: OFF", 9)
	local aimLockBtn = mkBtn(cScroll, "AimLock", 0, 23, ctw, 20, T.btnSky, T.textInk, "Aim Lock: OFF", 8.5)
	local silentAimBtn = mkBtn(cScroll, "SilentAim", ctw + 3, 23, ctw, 20, T.btnSky, T.textInk, "Silent Aim: OFF", 8.5)
	local wallCheckBtn = mkBtn(cScroll, "WallCheck", (ctw + 3)*2, 23, cw - (ctw + 3)*2, 20, T.btnActive, T.textLight, "Wall Check: ON", 8.5)

	local targetDropBtn = Instance.new("TextButton")
	targetDropBtn.Name, targetDropBtn.Position, targetDropBtn.Size, targetDropBtn.BackgroundColor3, targetDropBtn.TextColor3, targetDropBtn.Font, targetDropBtn.TextSize, targetDropBtn.Text, targetDropBtn.BorderSizePixel, targetDropBtn.ZIndex, targetDropBtn.Parent =
		"AimTargetDrop", UDim2.fromOffset(0, 46), UDim2.fromOffset(cw, 20), T.pillBg, T.textInk, Enum.Font.GothamBold, 8.5, "Target: All Players ▼", 0, 7, cScroll
	round(targetDropBtn, 7) stroke(targetDropBtn, T.borderFocus, 1, 0)

	local dropMenu = Instance.new("ScrollingFrame")
	dropMenu.Name, dropMenu.Position, dropMenu.Size, dropMenu.BackgroundColor3, dropMenu.BorderSizePixel, dropMenu.ZIndex, dropMenu.Visible, dropMenu.Parent =
		"AimTargetMenu", UDim2.fromOffset(0, 68), UDim2.fromOffset(cw, 42), T.panelBg, 0, 9, false, cScroll
	dropMenu.ScrollingDirection, dropMenu.ScrollBarThickness, dropMenu.ScrollBarImageColor3, dropMenu.ScrollBarImageTransparency, dropMenu.CanvasSize, dropMenu.ElasticBehavior =
		Enum.ScrollingDirection.Y, 3, T.borderFocus, 0.25, UDim2.fromOffset(0, 22), Enum.ElasticBehavior.WhenScrollable
	round(dropMenu, 7) stroke(dropMenu, T.borderFocus, 1.1, 0.05)

	local menuLay = Instance.new("UIListLayout")
	menuLay.Padding, menuLay.SortOrder, menuLay.Parent = UDim.new(0, 2), Enum.SortOrder.LayoutOrder, dropMenu
	local menuPad = Instance.new("UIPadding")
	menuPad.PaddingTop, menuPad.PaddingBottom, menuPad.PaddingLeft, menuPad.PaddingRight, menuPad.Parent = UDim.new(0, 2), UDim.new(0, 2), UDim.new(0, 2), UDim.new(0, 2), dropMenu

	local shiftLockBtn = mkBtn(cScroll, "ShiftLock", 0, 69, chw, 20, T.btnIce, T.textInk, "Shift Lock: OFF", 9)
	local crosshairBtn = mkBtn(cScroll, "Crosshair", chw + 3, 69, cw - chw - 3, 20, T.btnIce, T.textInk, "Crosshair: OFF", 9)

	local function layoutCombatRows()
		local y = dropMenu.Visible and 113 or 69
		shiftLockBtn.Position, crosshairBtn.Position = UDim2.fromOffset(0, y), UDim2.fromOffset(chw + 3, y)
		cScroll.CanvasSize = UDim2.fromOffset(0, dropMenu.Visible and 137 or 93)
	end

	local vScroll, vw = pages.Visual, iw - 6
	local vhw, vtw = math.floor((vw - 3) / 2), math.floor((vw - 6) / 3)
	local espPlrBtn = mkBtn(vScroll, "EspPlayer", 0, 0, vhw, 21, T.btnActive, T.textLight, "ESP Player: ON", 9)
	local espNpcBtn = mkBtn(vScroll, "EspNpc", vhw + 3, 0, vw - vhw - 3, 21, T.btnSky, T.textInk, "ESP NPC: OFF", 9)
	local espHlBtn = mkBtn(vScroll, "EspHighlight", 0, 24, vtw, 21, T.btnSky, T.textInk, "Highlight: OFF", 9)
	local espNameBtn = mkBtn(vScroll, "EspName", vtw + 3, 24, vtw, 21, T.btnSky, T.textInk, "Name: OFF", 9)
	local espHpBtn = mkBtn(vScroll, "EspHp", (vtw + 3)*2, 24, vw - (vtw + 3)*2, 21, T.btnIce, T.textInk, "HP: OFF", 9)
	local espDistBtn = mkBtn(vScroll, "EspDist", 0, 48, vtw, 21, T.btnIce, T.textInk, "Dist: OFF", 9)
	local espBoxBtn = mkBtn(vScroll, "EspBox", vtw + 3, 48, vtw, 21, T.btnIce, T.textInk, "Box: OFF", 9)
	local espSkelBtn = mkBtn(vScroll, "EspSkeleton", (vtw + 3)*2, 48, vw - (vtw + 3)*2, 21, T.btnSky, T.textInk, "Skeleton: OFF", 9)
	local xrayBtn = mkBtn(vScroll, "XrayToggle", 0, 74, vw, 21, T.btnSky, T.textInk, "X-Ray: OFF", 9.5)

	local selW = vw - 131
	local prevPlrBtn = mkBtn(vScroll, "PrevPlr", 0, 98, 24, 22, T.btnSky, T.textInk, "<", 11)
	local targetPickerBtn = Instance.new("TextButton")
	targetPickerBtn.Name, targetPickerBtn.Position, targetPickerBtn.Size, targetPickerBtn.BackgroundColor3, targetPickerBtn.TextColor3, targetPickerBtn.Font, targetPickerBtn.TextSize, targetPickerBtn.Text, targetPickerBtn.BorderSizePixel, targetPickerBtn.ZIndex, targetPickerBtn.Parent =
		"TargetPicker", UDim2.fromOffset(27, 98), UDim2.fromOffset(selW, 22), T.pillBg, T.textInk, Enum.Font.GothamBold, 9, "Plr: Random", 0, 7, vScroll
	round(targetPickerBtn, 7) stroke(targetPickerBtn, T.borderFocus, 1, 0)
	local nextPlrBtn = mkBtn(vScroll, "NextPlr", 30 + selW, 98, 24, 22, T.btnSky, T.textInk, ">", 11)
	local spectateBtn = mkBtn(vScroll, "SpectateToggle", 57 + selW, 98, 74, 22, T.btnSkyDeep, T.textInk, "Spectate: OFF", 9)

	local ahw, phw = math.floor((iw - 5) / 2), math.floor((iw - 4) / 2)
	local antiAfkBtn = mkBtn(pages.Anti, "AntiAfk", 0, 0, ahw, 34, T.btnSky, T.textInk, "Anti AFK: OFF", 9.5)
	local antiFlingBtn = mkBtn(pages.Anti, "AntiFling", ahw + 5, 0, iw - ahw - 5, 34, T.btnSky, T.textInk, "Anti Fling: OFF", 9.5)
	local antiVoidBtn = mkBtn(pages.Anti, "AntiVoid", 0, 39, ahw, 34, T.btnIce, T.textInk, "Anti Void: OFF", 9.5)
	local antiHitBtn = mkBtn(pages.Anti, "AntiHit", ahw + 5, 39, iw - ahw - 5, 34, T.btnIce, T.textInk, "Anti Hit: OFF", 9.5)

	local plrNoclipBtn = mkBtn(pages.Player, "PlrNoclip", 0, 0, phw, 35, T.btnSky, T.textInk, "Noclip: OFF", 9.5)
	local plrWallTpBtn = mkBtn(pages.Player, "PlrWallTp", phw + 4, 0, iw - phw - 4, 35, T.btnSky, T.textInk, "WallTP: OFF", 9.5)
	local plrAnchorBtn = mkBtn(pages.Player, "PlrAnchor", 0, 39, phw, 35, T.btnIce, T.textInk, "Anchor: OFF", 9.5)
	local safeFallBtn = mkBtn(pages.Player, "PlrSafeFall", phw + 4, 39, iw - phw - 4, 35, T.btnIce, T.textInk, "Safe Fall: OFF", 9.5)

	local delTexBtn = mkBtn(pages.Graphic, "DelTex", 0, 0, phw, 23, T.btnSky, T.textInk, "Del Texture", 9.5)
	local delEffBtn = mkBtn(pages.Graphic, "DelEff", phw + 4, 0, iw - phw - 4, 23, T.btnSky, T.textInk, "Del Effect", 9.5)
	local delAnimBtn = mkBtn(pages.Graphic, "DelAnim", 0, 27, phw, 23, T.btnIce, T.textInk, "Del Anim", 9.5)
	local lowChunkBtn = mkBtn(pages.Graphic, "LowChunk", phw + 4, 27, iw - phw - 4, 23, T.btnIce, T.textInk, "Low Chunk", 9.5)
	local blackScrBtn = mkBtn(pages.Graphic, "BlackScreen", 0, 54, phw, 23, T.btnSkyDeep, T.textInk, "Black Screen: OFF", 9)
	local delSkinBtn = mkBtn(pages.Graphic, "DelSkin", phw + 4, 54, iw - phw - 4, 23, T.btnSky, T.textInk, "Del Skin", 9.5)

	local tabBar = Instance.new("ScrollingFrame")
	tabBar.Name, tabBar.Position, tabBar.Size, tabBar.BackgroundColor3, tabBar.BorderSizePixel, tabBar.ZIndex, tabBar.Parent =
		"TabBar", UDim2.fromOffset(pad, tby), UDim2.fromOffset(iw, tbh), T.headerBg, 0, 6, mf
	tabBar.ScrollingDirection, tabBar.ScrollBarThickness, tabBar.ScrollBarImageColor3, tabBar.ScrollBarImageTransparency, tabBar.AutomaticCanvasSize, tabBar.CanvasSize, tabBar.ElasticBehavior =
		Enum.ScrollingDirection.X, 3, T.borderFocus, 0.25, Enum.AutomaticSize.X, UDim2.fromOffset(0, 0), Enum.ElasticBehavior.WhenScrollable
	round(tabBar, 8) stroke(tabBar, T.borderSoft, 0.85, 0.2)

	local tPad = Instance.new("UIPadding")
	tPad.PaddingLeft, tPad.PaddingRight, tPad.PaddingTop, tPad.PaddingBottom, tPad.Parent = UDim.new(0, 3), UDim.new(0, 3), UDim.new(0, 2), UDim.new(0, 2), tabBar
	local tLay = Instance.new("UIListLayout")
	tLay.FillDirection, tLay.HorizontalAlignment, tLay.VerticalAlignment, tLay.Padding, tLay.SortOrder, tLay.Parent =
		Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center, UDim.new(0, 4), Enum.SortOrder.LayoutOrder, tabBar

	local tabBtns, curTab = {}, "Fly"
	for idx, info in ipairs({{"Fly",36},{"Walk",42},{"Jump",42},{"Combat",50},{"Visual",48},{"Anti",36},{"Player",48},{"Graphic",54}}) do
		local tb = Instance.new("TextButton")
		tb.Name, tb.LayoutOrder, tb.Size, tb.BackgroundColor3, tb.TextColor3, tb.Font, tb.TextSize, tb.Text, tb.BorderSizePixel, tb.ZIndex, tb.Parent =
			"Tab"..info[1], idx, UDim2.fromOffset(info[2], tbh - 5), T.pillBg, T.textSub, Enum.Font.GothamBold, 9.5, info[1], 0, 7, tabBar
		round(tb, 6)
		tabBtns[info[1]] = tb
	end

	local function hidePanel()
		if isGuiLocked() then return end
		cancelPosTween()
		mf.Visible, mf.Position = false, centerPos
	end

	local function showPanel()
		cancelPosTween()
		mf.Position, mf.Visible = startPos, true
		posTween = TweenService:Create(mf, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = centerPos })
		posTween:Play()
	end

	local function styleTgl(b, on, onT, offT, offC)
		b.BackgroundColor3, b.TextColor3, b.Text = on and T.btnActive or (offC or T.btnSky), on and T.textLight or T.textInk, on and onT or offT
	end

	local function styleMode(b, act)
		b.BackgroundColor3, b.TextColor3 = act and T.btnActive or T.btnSky, act and T.textLight or T.textInk
	end

	local function getTargetSummary()
		if aimAllPlayers then return "All Players" end
		local picked = {}
		for _, p in ipairs(getOtherPlayers()) do if aimSelectedTargets[p.Name] then table.insert(picked, p.Name) end end
		return #picked == 0 and "All Players" or (#picked == 1 and picked[1] or (#picked .. " Players"))
	end

	local function setGuiLockState(locked)
		aimMenuOpen = locked
		if locked then
			lockedFramePos, mf.Active, minBtn.Active, minBtn.Text = mf.Position, false, false, "🔒"
			for k, tb in pairs(tabBtns) do tb.Active = (k == "Combat") end
		else
			mf.Active, minBtn.Active, minBtn.Text = true, true, "−"
			for _, tb in pairs(tabBtns) do tb.Active = true end
			if lockedFramePos then mf.Position = lockedFramePos end
		end
	end

	local function rebuildAimTargetMenu()
		for _, ch in ipairs(dropMenu:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
		local others = getOtherPlayers()
		for nm, val in pairs(aimSelectedTargets) do
			if val then
				local exists = false
				for _, p in ipairs(others) do if p.Name == nm then exists = true break end end
				if not exists then aimSelectedTargets[nm] = nil end
			end
		end

		local allBtn = Instance.new("TextButton")
		allBtn.Name, allBtn.LayoutOrder, allBtn.Size, allBtn.BorderSizePixel, allBtn.ZIndex, allBtn.Parent = "Opt_All", 1, UDim2.new(1, 0, 0, 17), 0, 10, dropMenu
		allBtn.Font, allBtn.TextSize = Enum.Font.GothamBold, 8.5
		allBtn.Text, allBtn.BackgroundColor3, allBtn.TextColor3 = (aimAllPlayers and "✓ " or "") .. "All Players", aimAllPlayers and T.btnActive or T.btnSky, aimAllPlayers and T.textLight or T.textInk
		round(allBtn, 5)
		allBtn.MouseButton1Click:Connect(function()
			aimAllPlayers = true
			table.clear(aimSelectedTargets)
			targetDropBtn.Text = "Target: " .. getTargetSummary() .. " ▲"
			rebuildAimTargetMenu()
		end)

		for idx, p in ipairs(others) do
			local sel = (not aimAllPlayers) and (aimSelectedTargets[p.Name] == true)
			local ib = Instance.new("TextButton")
			ib.Name, ib.LayoutOrder, ib.Size, ib.BorderSizePixel, ib.ZIndex, ib.Parent = "Opt_" .. (idx + 1), idx + 1, UDim2.new(1, 0, 0, 17), 0, 10, dropMenu
			ib.Font, ib.TextSize = Enum.Font.GothamBold, 8.5
			ib.Text, ib.BackgroundColor3, ib.TextColor3 = (sel and "✓ " or "+ ") .. p.Name, sel and T.btnActive or T.btnIce, sel and T.textLight or T.textInk
			round(ib, 5)
			ib.MouseButton1Click:Connect(function()
				if aimAllPlayers then aimAllPlayers = false table.clear(aimSelectedTargets) end
				aimSelectedTargets[p.Name] = not (aimSelectedTargets[p.Name] == true)
				local anySel = false
				for _, v in pairs(aimSelectedTargets) do if v then anySel = true break end end
				if not anySel then aimAllPlayers = true end
				targetDropBtn.Text = "Target: " .. getTargetSummary() .. " ▲"
				rebuildAimTargetMenu()
			end)
		end
		dropMenu.CanvasSize = UDim2.fromOffset(0, (#others + 1) * 19 + 4)
	end

	local function refreshUi()
		flySpeedBox.Text, boostSpeedBox.Text, jumpBoostBox.Text = tostring(flySpeed), tostring(boostSpeedVal), tostring(jumpBoostVal)
		keyBtn.Text, blk.Visible = waitingForKey and "..." or toggleKey.Name, blackScreenEnabled
		if curTab ~= "Combat" then dropMenu.Visible = false setGuiLockState(false) end
		layoutCombatRows()
		if isGuiLocked() and lockedFramePos then mf.Position = lockedFramePos end
		for k, p in pairs(pages) do p.Visible = (curTab == k) end
		for _, updFn in pairs(scrollHints) do updFn() end
		for k, tb in pairs(tabBtns) do
			tb.BackgroundColor3, tb.TextColor3 = (curTab == k) and T.btnActive or T.pillBg, (curTab == k) and T.textLight or T.textSub
		end

		local anySubEsp = espHighlightEnabled or espNameEnabled or espHpEnabled or espDistEnabled or espBoxEnabled or espSkeletonEnabled
		local anyEsp = (espPlayerEnabled or espNpcEnabled) and anySubEsp
		local anyCombat = aimLockEnabled or silentAimEnabled or shiftLockEnabled or crosshairEnabled
		local anyAnti = antiAfkEnabled or antiFlingEnabled or antiVoidEnabled or antiHitEnabled
		local anyPlr = wallTpEnabled or anchorPlayerEnabled or safeFallEnabled or spinDodgeEnabled
		local anyWalk = boostSpeedEnabled or cframeSpeedEnabled or airWalkEnabled
		local anyAct = flying or anyWalk or jumpBoostEnabled or cframeJumpEnabled or infJumpEnabled or bunnyHopEnabled or anyCombat or anyEsp or xrayEnabled or spectateEnabled or anyAnti or anyPlr or noclip or blackScreenEnabled

		if flying then stLbl.Text = string.format("%s • %d", activeMode == "Freecam" and "FCam" or (activeMode or "CFly"), flySpeed)
		elseif anyCombat then stLbl.Text = (aimLockEnabled and "LOCK • ON") or (silentAimEnabled and "SLNT • ON") or "CMB • ON"
		elseif anyWalk then stLbl.Text = airWalkEnabled and "AIR • ON" or string.format("SPD • +%d", boostSpeedVal)
		elseif jumpBoostEnabled or infJumpEnabled or bunnyHopEnabled or cframeJumpEnabled then stLbl.Text = string.format("JMP • +%d", jumpBoostVal)
		elseif anyAnti then stLbl.Text = "ANTI • ON"
		elseif anyPlr then stLbl.Text = "PLR • ON"
		elseif blackScreenEnabled then stLbl.Text = "BLK • ON"
		elseif spectateEnabled then stLbl.Text = "SPEC • ON"
		elseif xrayEnabled then stLbl.Text = "XRAY • ON"
		elseif anyEsp then stLbl.Text = "ESP • ON"
		else stLbl.Text = string.format("FLY • %d", flySpeed) end

		pill.BackgroundColor3, stLbl.TextColor3 = anyAct and T.btnActive or T.pillBg, anyAct and T.textLight or T.textSub
		toggleBtn.BackgroundColor3, tLbl.TextColor3, dot.BackgroundColor3 = anyAct and T.btnActive or T.panelBg, anyAct and T.textLight or T.textInk, anyAct and T.dotLive or T.dotIdle
		tLbl.Text = anyAct and (flying and (activeMode == "Freecam" and "FCam" or (activeMode or "Fly")) or "Active") or "Uni v7"

		styleMode(cflyBtn, flying and activeMode == "CFly") styleMode(vflyBtn, flying and activeMode == "VFly")
		styleMode(sflyBtn, flying and activeMode == "SFly") styleMode(oflyBtn, flying and activeMode == "Ofly")
		styleMode(fcamBtn, flying and activeMode == "Freecam") styleMode(hflyBtn, flying and activeMode == "Hfly")
		styleMode(flyNoclipBtn, noclip)

		styleTgl(boostToggleBtn, boostSpeedEnabled, "Boost: ON", "Boost: OFF", T.btnSky)
		styleTgl(cfSpeedToggleBtn, cframeSpeedEnabled, "CF Speed: ON", "CF Speed: OFF", T.btnSky)
		styleTgl(airWalkBtn, airWalkEnabled, "Air Walk: ON", "Air Walk: OFF", T.btnIce)
		styleTgl(jumpToggleBtn, jumpBoostEnabled, "Jump Boost: ON", "Jump Boost: OFF", T.btnSky)
		styleTgl(cfJumpBtn, cframeJumpEnabled, "CF Jump: ON", "CF Jump: OFF", T.btnIce)
		styleTgl(infJumpBtn, infJumpEnabled, "Inf Jump: ON", "Inf Jump: OFF", T.btnIce)
		styleTgl(bhopBtn, bunnyHopEnabled, "Bunny Hop: ON", "Bunny Hop: OFF", T.btnIce)

		styleTgl(aimPlrBtn, aimPlayerEnabled, "Aim Player: ON", "Aim Player: OFF", T.btnSky)
		styleTgl(aimNpcBtn, aimNpcEnabled, "Aim NPC: ON", "Aim NPC: OFF", T.btnSky)
		styleTgl(aimLockBtn, aimLockEnabled, "Aim Lock: ON", "Aim Lock: OFF", T.btnSky)
		styleTgl(silentAimBtn, silentAimEnabled, "Silent Aim: ON", "Silent Aim: OFF", T.btnSky)
		styleTgl(wallCheckBtn, wallCheckEnabled, "Wall Check: ON", "Wall Check: OFF", T.btnSky)
		targetDropBtn.Text = "Target: " .. getTargetSummary() .. (dropMenu.Visible and " ▲" or " ▼")
		styleTgl(shiftLockBtn, shiftLockEnabled, "Shift Lock: ON", "Shift Lock: OFF", T.btnIce)
		styleTgl(crosshairBtn, crosshairEnabled, "Crosshair: ON", "Crosshair: OFF", T.btnIce)

		styleTgl(espPlrBtn, espPlayerEnabled, "ESP Player: ON", "ESP Player: OFF", T.btnSky)
		styleTgl(espNpcBtn, espNpcEnabled, "ESP NPC: ON", "ESP NPC: OFF", T.btnSky)
		styleTgl(espHlBtn, espHighlightEnabled, "Highlight: ON", "Highlight: OFF", T.btnSky)
		styleTgl(espNameBtn, espNameEnabled, "Name: ON", "Name: OFF", T.btnSky)
		styleTgl(espHpBtn, espHpEnabled, "HP: ON", "HP: OFF", T.btnIce)
		styleTgl(espDistBtn, espDistEnabled, "Dist: ON", "Dist: OFF", T.btnIce)
		styleTgl(espBoxBtn, espBoxEnabled, "Box: ON", "Box: OFF", T.btnIce)
		styleTgl(espSkelBtn, espSkeletonEnabled, "Skeleton: ON", "Skeleton: OFF", T.btnSky)

		styleTgl(xrayBtn, xrayEnabled, "X-Ray: ON", "X-Ray: OFF", T.btnSky)
		styleTgl(spectateBtn, spectateEnabled, "Spectate: ON", "Spectate: OFF", T.btnSkyDeep)
		targetPickerBtn.Text = "Plr: " .. tostring(selectedTargetName)

		styleTgl(antiAfkBtn, antiAfkEnabled, "Anti AFK: ON", "Anti AFK: OFF", T.btnSky)
		styleTgl(antiFlingBtn, antiFlingEnabled, "Anti Fling: ON", "Anti Fling: OFF", T.btnSky)
		styleTgl(antiVoidBtn, antiVoidEnabled, "Anti Void: ON", "Anti Void: OFF", T.btnIce)
		styleTgl(antiHitBtn, antiHitEnabled, "Anti Hit: ON", "Anti Hit: OFF", T.btnIce)

		styleTgl(plrNoclipBtn, noclip, "Noclip: ON", "Noclip: OFF", T.btnSky)
		styleTgl(plrWallTpBtn, wallTpEnabled, "WallTP: ON", "WallTP: OFF", T.btnSky)
		styleTgl(plrAnchorBtn, anchorPlayerEnabled, "Anchor: ON", "Anchor: OFF", T.btnIce)
		styleTgl(safeFallBtn, safeFallEnabled, "Safe Fall: ON", "Safe Fall: OFF", T.btnIce)
		styleTgl(blackScrBtn, blackScreenEnabled, "Black Screen: ON", "Black Screen: OFF", T.btnSkyDeep)
	end

	local function cyclePlr(step)
		local opts = { "Random" }
		for _, p in ipairs(getOtherPlayers()) do table.insert(opts, p.Name) end
		local idx = 1
		for i, nm in ipairs(opts) do if nm == selectedTargetName then idx = i break end end
		selectedTargetName = opts[((idx - 1 + step) % #opts) + 1]
		if spectateEnabled then startSpectate() end
		refreshUi()
	end

	for k, tb in pairs(tabBtns) do tb.MouseButton1Click:Connect(function() if not isGuiLocked() or k == "Combat" then curTab = k refreshUi() end end) end

	local function tglFly(m) if flying and activeMode == m then stopFly() else startFly(m) end refreshUi() end
	cflyBtn.MouseButton1Click:Connect(function() tglFly("CFly") end)
	vflyBtn.MouseButton1Click:Connect(function() tglFly("VFly") end)
	sflyBtn.MouseButton1Click:Connect(function() tglFly("SFly") end)
	oflyBtn.MouseButton1Click:Connect(function() tglFly("Ofly") end)
	fcamBtn.MouseButton1Click:Connect(function() tglFly("Freecam") end)
	hflyBtn.MouseButton1Click:Connect(function() tglFly("Hfly") end)
	flyNoclipBtn.MouseButton1Click:Connect(function() setNoclip(not noclip, refreshUi) end)

	flyMinusBtn.MouseButton1Click:Connect(function() flySpeed = math.max(CFG.minSpeed, math.floor(flySpeed - CFG.flyStep)) refreshUi() end)
	flyPlusBtn.MouseButton1Click:Connect(function() flySpeed = math.floor(flySpeed + CFG.flyStep) refreshUi() end)
	flySpeedBox.FocusLost:Connect(function() local n = tonumber(flySpeedBox.Text:match("%-?%d+")) if n then flySpeed = math.floor(n) end refreshUi() end)

	local function holdDir(b, d)
		b.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then verticalDir = d end end)
		b.InputEnded:Connect(function(i) if (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) and verticalDir == d then verticalDir = 0 end end)
	end
	holdDir(upBtn, 1) holdDir(downBtn, -1)

	setKeyBtn.MouseButton1Click:Connect(function() waitingForKey = true refreshUi() end)
	keyBtn.MouseButton1Click:Connect(function() if flying then stopFly() else startFly(activeMode or "CFly") end refreshUi() end)

	boostMinusBtn.MouseButton1Click:Connect(function() boostSpeedVal = math.max(0, math.floor(boostSpeedVal - CFG.boostStep)) refreshUi() end)
	boostPlusBtn.MouseButton1Click:Connect(function() boostSpeedVal = math.floor(boostSpeedVal + CFG.boostStep) refreshUi() end)
	boostSpeedBox.FocusLost:Connect(function() local n = tonumber(boostSpeedBox.Text:match("%-?%d+")) if n then boostSpeedVal = math.max(0, math.floor(n)) end refreshUi() end)
	boostToggleBtn.MouseButton1Click:Connect(function() boostSpeedEnabled = not boostSpeedEnabled if not boostSpeedEnabled and not (flying and activeMode == "Hfly") then restoreWalk() end refreshUi() end)
	cfSpeedToggleBtn.MouseButton1Click:Connect(function() cframeSpeedEnabled = not cframeSpeedEnabled refreshUi() end)
	airWalkBtn.MouseButton1Click:Connect(function()
		airWalkEnabled = not airWalkEnabled
		if airWalkEnabled then local _, hrp = getChar() airWalkFloorY = hrp and (hrp.Position.Y - 3.25) or nil else destroyAirStep() end
		refreshUi()
	end)

	local function updJumpUi() local _, _, hum = getChar() if hum then applyJumpBoost(hum) end refreshUi() end
	jumpMinusBtn.MouseButton1Click:Connect(function() jumpBoostVal = math.max(0, math.floor(jumpBoostVal - CFG.jumpStep)) updJumpUi() end)
	jumpPlusBtn.MouseButton1Click:Connect(function() jumpBoostVal = math.floor(jumpBoostVal + CFG.jumpStep) updJumpUi() end)
	jumpBoostBox.FocusLost:Connect(function() local n = tonumber(jumpBoostBox.Text:match("%-?%d+")) if n then jumpBoostVal = math.max(0, math.floor(n)) end updJumpUi() end)
	jumpToggleBtn.MouseButton1Click:Connect(function() jumpBoostEnabled = not jumpBoostEnabled updJumpUi() end)
	cfJumpBtn.MouseButton1Click:Connect(function() cframeJumpEnabled = not cframeJumpEnabled refreshUi() end)
	infJumpBtn.MouseButton1Click:Connect(function() infJumpEnabled = not infJumpEnabled refreshUi() end)
	bhopBtn.MouseButton1Click:Connect(function()
		bunnyHopEnabled = not bunnyHopEnabled
		if bunnyHopEnabled then local _, hrp, hum = getChar() if hum and hrp and isGrounded(hum, hrp) then autoJump(hum, hrp) end end
		refreshUi()
	end)

	aimPlrBtn.MouseButton1Click:Connect(function() aimPlayerEnabled = not aimPlayerEnabled refreshUi() end)
	aimNpcBtn.MouseButton1Click:Connect(function() aimNpcEnabled = not aimNpcEnabled refreshUi() end)
	aimLockBtn.MouseButton1Click:Connect(function() aimLockEnabled = not aimLockEnabled refreshUi() end)
	silentAimBtn.MouseButton1Click:Connect(function() silentAimEnabled = not silentAimEnabled if silentAimEnabled then setupSilentAimHook() else silentAimActive, silentAimPos = false, nil end refreshUi() end)
	wallCheckBtn.MouseButton1Click:Connect(function() wallCheckEnabled = not wallCheckEnabled refreshUi() end)
	targetDropBtn.MouseButton1Click:Connect(function()
		local nextOpen = not dropMenu.Visible
		if nextOpen then rebuildAimTargetMenu() end
		dropMenu.Visible = nextOpen
		setGuiLockState(nextOpen)
		refreshUi()
	end)
	shiftLockBtn.MouseButton1Click:Connect(function() setShiftLock(not shiftLockEnabled) refreshUi() end)
	crosshairBtn.MouseButton1Click:Connect(function() setCrosshair(not crosshairEnabled) refreshUi() end)

	espPlrBtn.MouseButton1Click:Connect(function() espPlayerEnabled = not espPlayerEnabled if not espPlayerEnabled then for _, r in pairs(plrEspRecords) do hideRecordVisuals(r) end end refreshUi() end)
	espNpcBtn.MouseButton1Click:Connect(function() espNpcEnabled = not espNpcEnabled syncNpcEspPool() refreshUi() end)
	espHlBtn.MouseButton1Click:Connect(function() espHighlightEnabled = not espHighlightEnabled refreshUi() end)
	espNameBtn.MouseButton1Click:Connect(function() espNameEnabled = not espNameEnabled refreshUi() end)
	espHpBtn.MouseButton1Click:Connect(function() espHpEnabled = not espHpEnabled refreshUi() end)
	espDistBtn.MouseButton1Click:Connect(function() espDistEnabled = not espDistEnabled refreshUi() end)
	espBoxBtn.MouseButton1Click:Connect(function() espBoxEnabled = not espBoxEnabled refreshUi() end)
	espSkelBtn.MouseButton1Click:Connect(function() espSkeletonEnabled = not espSkeletonEnabled refreshUi() end)
	xrayBtn.MouseButton1Click:Connect(function() setXray(not xrayEnabled) refreshUi() end)
	prevPlrBtn.MouseButton1Click:Connect(function() cyclePlr(-1) end)
	targetPickerBtn.MouseButton1Click:Connect(function() cyclePlr(1) end)
	nextPlrBtn.MouseButton1Click:Connect(function() cyclePlr(1) end)
	spectateBtn.MouseButton1Click:Connect(function() if not spectateEnabled then startSpectate() else stopSpectate() end refreshUi() end)

	antiAfkBtn.MouseButton1Click:Connect(function() setAntiAfk(not antiAfkEnabled) refreshUi() end)
	antiFlingBtn.MouseButton1Click:Connect(function() antiFlingEnabled = not antiFlingEnabled if antiFlingEnabled then applyAntiFling() end refreshUi() end)
	antiVoidBtn.MouseButton1Click:Connect(function() antiVoidEnabled = not antiVoidEnabled if antiVoidEnabled then captureSpawn() scanHazards() end refreshUi() end)
	antiHitBtn.MouseButton1Click:Connect(function() antiHitEnabled = not antiHitEnabled if antiHitEnabled then syncAntiHit() else table.clear(antiHitTargets) end refreshUi() end)

	plrNoclipBtn.MouseButton1Click:Connect(function() setNoclip(not noclip, refreshUi) end)
	plrWallTpBtn.MouseButton1Click:Connect(function() wallTpEnabled = not wallTpEnabled refreshUi() end)
	plrAnchorBtn.MouseButton1Click:Connect(function() setAnchorPlr(not anchorPlayerEnabled) refreshUi() end)
	safeFallBtn.MouseButton1Click:Connect(function() safeFallEnabled = not safeFallEnabled refreshUi() end)

	delTexBtn.MouseButton1Click:Connect(function() gfxDelTex() refreshUi() end)
	delEffBtn.MouseButton1Click:Connect(function() gfxDelEff() refreshUi() end)
	delAnimBtn.MouseButton1Click:Connect(function() gfxDelAnim() refreshUi() end)
	lowChunkBtn.MouseButton1Click:Connect(function() gfxLowChunk() refreshUi() end)
	blackScrBtn.MouseButton1Click:Connect(function() blackScreenEnabled = not blackScreenEnabled refreshUi() end)
	delSkinBtn.MouseButton1Click:Connect(function() gfxDelSkin() refreshUi() end)

	minBtn.MouseButton1Click:Connect(hidePanel)
	drag(toggleBtn, function() if mf.Visible then hidePanel() else showPanel() end refreshUi() end, isGuiLocked)

	UIS.InputBegan:Connect(function(inp, gp)
		if inp.UserInputType == Enum.UserInputType.Keyboard then
			if waitingForKey then
				if inp.KeyCode ~= Enum.KeyCode.Unknown then toggleKey = inp.KeyCode end
				waitingForKey, refreshUi() = false
				refreshUi()
				return
			end
			if not gp and inp.KeyCode == toggleKey then
				if flying then stopFly() else startFly(activeMode or "CFly") end
				refreshUi()
			end
		end
	end)

	bindEsp(function() refreshUi() if dropMenu.Visible then rebuildAimTargetMenu() end end)
	bindUniversal()
	refreshUi()
	showPanel()
end

createGui()

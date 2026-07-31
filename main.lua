--[[

	Yazy Hub
	Script utilizando a biblioteca Rayfield Interface Suite

	Funcionalidades:
	- Tela de loading customizada (barra 0% -> 100% em ~2s, sobe e some, GUI aparece com fade)
	- Aba única "Utilidades" com:
		- Toggle "Lock" -> trava o personagem na posição em que estava quando ativado
		  (Tween contínuo em Heartbeat, velocidade ~100k studs/s)
		- Toggle "Farm Automático" -> monitora dano do personagem; ao tomar dano,
		  foge para a borda do mapa mais distante (entre duas bordas fixas) e trava
		  lá; destrava sozinho após 15s sem tomar dano; sobrevive a morte/respawn
		- Toggle "Anti-AFK" -> movimenta levemente o personagem a cada 3 minutos
	- Tema customizado roxo / azul escuro / preto
	- Keybind K (PC) para abrir/fechar a UI
	- Botão flutuante 60x60 com "Y" (mobile e PC) para reabrir quando minimizado, arrastável
	- Sem duplicar/deixar "vazando" botões da topbar ao minimizar

]]

----------------------------------------------------------------
-- SERVICES
----------------------------------------------------------------
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------
-- LOAD RAYFIELD
-- Tenta o link oficial primeiro; se falhar, tenta um espelho alternativo.
-- Se nenhum funcionar, avisa no console em vez de travar silenciosamente.
----------------------------------------------------------------
local function fetchRayfield()
	local sources = {
		"https://sirius.menu/rayfield",
		"https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source",
	}

	for _, url in ipairs(sources) do
		local httpOk, body = pcall(function()
			return game:HttpGet(url)
		end)

		if httpOk and type(body) == "string" and #body > 0 then
			local loadOk, chunkOrErr = pcall(function()
				return loadstring(body)
			end)

			if loadOk and type(chunkOrErr) == "function" then
				local runOk, result = pcall(chunkOrErr)
				if runOk and result then
					return result
				else
					warn("Yazy Hub | Falha ao executar Rayfield de " .. url .. ": " .. tostring(result))
				end
			else
				warn("Yazy Hub | Falha ao compilar Rayfield de " .. url .. ": " .. tostring(chunkOrErr))
			end
		else
			warn("Yazy Hub | Falha ao baixar Rayfield de " .. url)
		end
	end

	return nil
end

local Rayfield = fetchRayfield()

if not Rayfield then
	error("Yazy Hub | Não foi possível carregar a biblioteca Rayfield. Verifique sua conexão/HTTP requests do executor e tente novamente.", 0)
end

----------------------------------------------------------------
-- TEMA CUSTOMIZADO (Roxo / Azul Escuro / Preto)
----------------------------------------------------------------
local YazyTheme = {
	TextColor = Color3.fromRGB(230, 225, 245),

	Background = Color3.fromRGB(10, 8, 18),
	Topbar = Color3.fromRGB(16, 12, 28),
	Shadow = Color3.fromRGB(5, 4, 10),

	NotificationBackground = Color3.fromRGB(14, 10, 24),
	NotificationActionsBackground = Color3.fromRGB(230, 225, 245),

	TabBackground = Color3.fromRGB(24, 16, 40),
	TabStroke = Color3.fromRGB(60, 30, 110),
	TabBackgroundSelected = Color3.fromRGB(88, 40, 170),
	TabTextColor = Color3.fromRGB(190, 175, 220),
	SelectedTabTextColor = Color3.fromRGB(245, 240, 255),

	ElementBackground = Color3.fromRGB(18, 14, 32),
	ElementBackgroundHover = Color3.fromRGB(26, 18, 46),
	SecondaryElementBackground = Color3.fromRGB(14, 11, 26),
	ElementStroke = Color3.fromRGB(55, 30, 95),
	SecondaryElementStroke = Color3.fromRGB(40, 22, 70),

	SliderBackground = Color3.fromRGB(80, 30, 160),
	SliderProgress = Color3.fromRGB(120, 50, 220),
	SliderStroke = Color3.fromRGB(150, 80, 240),

	ToggleBackground = Color3.fromRGB(18, 14, 32),
	ToggleEnabled = Color3.fromRGB(110, 40, 210),
	ToggleDisabled = Color3.fromRGB(50, 45, 65),
	ToggleEnabledStroke = Color3.fromRGB(150, 80, 240),
	ToggleDisabledStroke = Color3.fromRGB(80, 75, 95),
	ToggleEnabledOuterStroke = Color3.fromRGB(70, 30, 130),
	ToggleDisabledOuterStroke = Color3.fromRGB(45, 40, 55),

	DropdownSelected = Color3.fromRGB(26, 18, 46),
	DropdownUnselected = Color3.fromRGB(16, 12, 28),

	InputBackground = Color3.fromRGB(16, 12, 28),
	InputStroke = Color3.fromRGB(55, 30, 95),
	PlaceholderColor = Color3.fromRGB(140, 125, 165)
}

----------------------------------------------------------------
-- NOME DO JOGO ATUAL
----------------------------------------------------------------
local GameName = "Jogo Desconhecido"
do
	local MarketplaceService = game:GetService("MarketplaceService")
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if ok and info and info.Name then
		GameName = info.Name
	end
end

----------------------------------------------------------------
-- TELA DE LOADING CUSTOMIZADA
-- Sobe da parte de baixo, barra 0% -> 100% em ~2s, some subindo, depois GUI aparece com fade
----------------------------------------------------------------
local function PlayLoadingScreen(onFinished)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "YazyHub_Loading"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 1000
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	if gethui then
		screenGui.Parent = gethui()
	elseif syn and syn.protect_gui then
		syn.protect_gui(screenGui)
		screenGui.Parent = CoreGui
	else
		screenGui.Parent = CoreGui
	end

	-- Frame principal, começa fora da tela (embaixo)
	local container = Instance.new("Frame")
	container.Name = "Container"
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Size = UDim2.new(0, 300, 0, 110)
	container.Position = UDim2.new(0.5, 0, 1.3, 0) -- fora da tela, embaixo
	container.BackgroundColor3 = Color3.fromRGB(10, 8, 18)
	container.BorderSizePixel = 0
	container.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = container

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(110, 40, 210)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.3
	stroke.Parent = container

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 12, 32)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 6, 16)),
	})
	gradient.Rotation = 90
	gradient.Parent = container

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, -30, 0, 26)
	title.Position = UDim2.new(0, 15, 0, 14)
	title.Font = Enum.Font.GothamBold
	title.Text = "Yazy Hub"
	title.TextColor3 = Color3.fromRGB(235, 225, 250)
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = container

	local percentLabel = Instance.new("TextLabel")
	percentLabel.Name = "Percent"
	percentLabel.BackgroundTransparency = 1
	percentLabel.Size = UDim2.new(0, 60, 0, 26)
	percentLabel.Position = UDim2.new(1, -75, 0, 14)
	percentLabel.Font = Enum.Font.GothamBold
	percentLabel.Text = "0%"
	percentLabel.TextColor3 = Color3.fromRGB(170, 110, 240)
	percentLabel.TextSize = 16
	percentLabel.TextXAlignment = Enum.TextXAlignment.Right
	percentLabel.Parent = container

	local barBack = Instance.new("Frame")
	barBack.Name = "BarBack"
	barBack.BackgroundColor3 = Color3.fromRGB(24, 18, 40)
	barBack.BorderSizePixel = 0
	barBack.Size = UDim2.new(1, -30, 0, 10)
	barBack.Position = UDim2.new(0, 15, 0, 60)
	barBack.Parent = container

	local barBackCorner = Instance.new("UICorner")
	barBackCorner.CornerRadius = UDim.new(1, 0)
	barBackCorner.Parent = barBack

	local barFill = Instance.new("Frame")
	barFill.Name = "BarFill"
	barFill.BackgroundColor3 = Color3.fromRGB(120, 50, 220)
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.new(0, 0, 1, 0)
	barFill.Parent = barBack

	local barFillCorner = Instance.new("UICorner")
	barFillCorner.CornerRadius = UDim.new(1, 0)
	barFillCorner.Parent = barFill

	local barGradient = Instance.new("UIGradient")
	barGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 30, 180)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 90, 250)),
	})
	barGradient.Parent = barFill

	local subtitle = Instance.new("TextLabel")
	subtitle.Name = "Subtitle"
	subtitle.BackgroundTransparency = 1
	subtitle.Size = UDim2.new(1, -30, 0, 18)
	subtitle.Position = UDim2.new(0, 15, 0, 78)
	subtitle.Font = Enum.Font.Gotham
	subtitle.Text = "Carregando interface..."
	subtitle.TextColor3 = Color3.fromRGB(150, 140, 175)
	subtitle.TextSize = 12
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.Parent = container

	-- Anima entrada: sobe da parte de baixo até o centro da tela
	local enterTween = TweenService:Create(
		container,
		TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0.5, 0) }
	)
	enterTween:Play()
	enterTween.Completed:Wait()

	-- Anima a barra de 0% a 100% em ~2 segundos
	local duration = 2
	local startTime = os.clock()

	local barTween = TweenService:Create(
		barFill,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ Size = UDim2.new(1, 0, 1, 0) }
	)
	barTween:Play()

	while os.clock() - startTime < duration do
		local progress = math.clamp((os.clock() - startTime) / duration, 0, 1)
		percentLabel.Text = math.floor(progress * 100) .. "%"
		RunService.RenderStepped:Wait()
	end
	percentLabel.Text = "100%"
	subtitle.Text = "Pronto!"

	task.wait(0.25)

	-- Anima saída: sobe e desaparece
	local exitTween = TweenService:Create(
		container,
		TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
		{ Position = UDim2.new(0.5, 0, -0.4, 0) }
	)
	exitTween:Play()
	exitTween.Completed:Wait()

	screenGui:Destroy()

	if onFinished then
		onFinished()
	end
end

----------------------------------------------------------------
-- EXECUTA LOADING E DEPOIS CRIA A JANELA RAYFIELD
----------------------------------------------------------------
PlayLoadingScreen(function()

	local Window = Rayfield:CreateWindow({
		Name = "Yazy Hub  |  " .. GameName,
		LoadingTitle = "Yazy Hub",
		LoadingSubtitle = "by Yazy",
		Theme = YazyTheme,
		DisableRayfieldPrompts = true,
		DisableBuildWarnings = true,
		ToggleUIKeybind = "K", -- K abre/fecha no PC (Rayfield já cuida disso nativamente)
		ConfigurationSaving = {
			Enabled = false,
		},
	})

	----------------------------------------------------------------
	-- FADE-IN SUAVE DA GUI (usa a própria instância Rayfield)
	----------------------------------------------------------------
	task.spawn(function()
		local RayfieldGui = CoreGui:FindFirstChild("Rayfield") or (gethui and gethui():FindFirstChild("Rayfield"))
		if RayfieldGui and RayfieldGui:FindFirstChild("Main") then
			local Main = RayfieldGui.Main
			-- Garante transparência inicial para fade suave (a Rayfield já anima elementos internos,
			-- aqui reforçamos um fade extra na moldura para a transição parecer mais suave)
			local originalTransparency = Main.BackgroundTransparency
			Main.BackgroundTransparency = 1
			TweenService:Create(Main, TweenInfo.new(0.6, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				BackgroundTransparency = originalTransparency
			}):Play()
		end
	end)

	----------------------------------------------------------------
	-- ABA ÚNICA: UTILIDADES
	----------------------------------------------------------------
	local Tab = Window:CreateTab("Utilidades", 4483362458)

	Tab:CreateSection("Automação")

	----------------------------------------------------------------
	-- ESTADO / CONTROLE DE THREADS
	----------------------------------------------------------------
	local FARM_SPEED = 100000 -- studs/segundo (movimento praticamente instantâneo)
	local ANTIAFK_INTERVAL = 180 -- 3 minutos

	local lockEnabled = false
	local antiAfkEnabled = false
	local dodgeFarmEnabled = false

	local lockConnection = nil -- RBXScriptConnection (Heartbeat) do Lock
	local antiAfkThread = nil

	-- Posição travada do Lock: preenchida no exato momento em que o toggle é ativado,
	-- com a posição ATUAL do personagem naquele instante.
	local lockedCFrame = nil

	local function getCharacterParts()
		local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		return character, humanoid, rootPart
	end

	-- Variante não-bloqueante para uso dentro de loops de Heartbeat: nunca espera
	-- (:Wait()) pelo personagem, apenas retorna nil se ele ainda não existir.
	-- Evita travar um frame inteiro durante o instante de respawn.
	local function tryGetCharacterParts()
		local character = LocalPlayer.Character
		if not character then return nil, nil, nil end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		return character, humanoid, rootPart
	end

	-- Empurra rootPart até targetCFrame usando tween de velocidade ~100k studs/s.
	-- Reutilizável tanto pelo Lock quanto pelo Farm Automático (esquiva de dano).
	-- tweenHandle é uma tabela com campo .current, usada para conseguir cancelar
	-- o tween anterior de cada sistema de forma independente.
	local function pushTowards(rootPart, targetCFrame, tweenHandle)
		local distance = (rootPart.Position - targetCFrame.Position).Magnitude

		-- Diferença minúscula: corrige na hora, sem overhead de criar um Tween.
		if distance < 0.05 then
			rootPart.CFrame = targetCFrame
			return
		end

		if tweenHandle.current then
			tweenHandle.current:Cancel()
			tweenHandle.current = nil
		end

		local duration = math.max(distance / FARM_SPEED, 1 / 60) -- nunca menor que 1 frame

		local tween = TweenService:Create(
			rootPart,
			TweenInfo.new(duration, Enum.EasingStyle.Linear),
			{ CFrame = targetCFrame }
		)
		tweenHandle.current = tween
		tween:Play()
	end

	----------------------------------------------------------------
	-- LOCK (antigo "Auto-Farm (Ficar no Lobby)")
	-- Trava o personagem na posição em que estava quando o toggle foi ligado.
	----------------------------------------------------------------
	local lockTweenHandle = { current = nil }

	local function startLock()
		if lockConnection then return end

		local character, humanoid, rootPart = getCharacterParts()
		if not rootPart then
			warn("Yazy Hub | Lock: HumanoidRootPart não encontrado, abortando ativação.")
			lockEnabled = false
			return
		end

		-- Salva a localização exata (posição + orientação) de onde o personagem
		-- estava no momento em que o toggle foi ativado.
		lockedCFrame = rootPart.CFrame

		lockConnection = RunService.Heartbeat:Connect(function()
			local success, err = pcall(function()
				if not rootPart or not rootPart.Parent then
					character, humanoid, rootPart = tryGetCharacterParts()
				end

				if not rootPart or not humanoid or humanoid.Health <= 0 then
					return
				end

				if lockedCFrame then
					pushTowards(rootPart, lockedCFrame, lockTweenHandle)
				end
			end)

			if not success then
				warn("Yazy Hub | Lock erro: " .. tostring(err))
			end
		end)
	end

	local function stopLock()
		lockEnabled = false
		if lockConnection then
			lockConnection:Disconnect()
			lockConnection = nil
		end
		if lockTweenHandle.current then
			lockTweenHandle.current:Cancel()
			lockTweenHandle.current = nil
		end
		lockedCFrame = nil
	end

	----------------------------------------------------------------
	-- FARM AUTOMÁTICO (esquiva de dano entre as duas bordas do mapa)
	--
	-- Regras:
	-- 1) Monitora dano do personagem continuamente (mesmo após morte/respawn).
	-- 2) Ao tomar dano: identifica qual borda está mais PERTO do personagem
	--    agora, e vai (tween 100k) para a OUTRA borda (a mais longe/segura),
	--    travando nela (reforçando a cada frame, igual o Lock).
	-- 3) Se ficar 15s sem tomar dano: destrava (libera o personagem).
	-- 4) Se tomar dano de novo (travado ou não): repete o processo, escolhendo
	--    de novo a borda mais perto para fugir para a outra.
	-- 5) Continua funcionando através de mortes/respawns, só para quando o
	--    toggle é desligado manualmente.
	----------------------------------------------------------------
	local BORDER_A = Vector3.new(0.97, -13.30, 913.15)
	local BORDER_B = Vector3.new(-0.15, 14.66, -798.49)
	local NO_DAMAGE_UNLOCK_TIME = 15 -- segundos sem tomar dano até destravar

	local dodgeCharacterConnections = {} -- conexões ligadas ao personagem atual (HealthChanged etc)
	local dodgeCharacterAddedConnection = nil
	local dodgeHeartbeatConnection = nil
	local dodgeTweenHandle = { current = nil }

	local dodgeLockedCFrame = nil -- posição travada atual do farm automático (nil = destravado)
	local dodgeLastDamageTime = 0
	local dodgeLastHealth = nil

	local function disconnectDodgeCharacterConnections()
		for _, conn in ipairs(dodgeCharacterConnections) do
			conn:Disconnect()
		end
		dodgeCharacterConnections = {}
	end

	-- Escolhe a borda mais próxima do personagem e retorna a OUTRA (a de fuga)
	local function pickEscapeBorder(currentPosition)
		local distA = (currentPosition - BORDER_A).Magnitude
		local distB = (currentPosition - BORDER_B).Magnitude

		if distA <= distB then
			return BORDER_B -- A é a mais perto (perigo) -> foge para B
		else
			return BORDER_A -- B é a mais perto (perigo) -> foge para A
		end
	end

	local function dodgeLockTo(rootPart, targetPosition)
		local lookVector = rootPart.CFrame.LookVector
		if lookVector.Magnitude == 0 then
			lookVector = Vector3.new(0, 0, -1)
		end
		dodgeLockedCFrame = CFrame.new(targetPosition, targetPosition + lookVector)
	end

	local function onCharacterTookDamage(rootPart)
		dodgeLastDamageTime = os.clock()

		if not rootPart then return end

		local escapeBorder = pickEscapeBorder(rootPart.Position)
		dodgeLockTo(rootPart, escapeBorder)
	end

	local function hookDodgeCharacter(character)
		disconnectDodgeCharacterConnections()

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local rootPart = character:FindFirstChild("HumanoidRootPart")

		if not humanoid or not rootPart then
			return
		end

		dodgeLastHealth = humanoid.Health

		local healthConn = humanoid.HealthChanged:Connect(function(newHealth)
			if not dodgeFarmEnabled then return end

			-- Só conta como "dano" se a vida DIMINUIU em relação ao valor anterior
			if dodgeLastHealth and newHealth < dodgeLastHealth then
				local _, _, currentRoot = tryGetCharacterParts()
				onCharacterTookDamage(currentRoot)
			end

			dodgeLastHealth = newHealth
		end)
		table.insert(dodgeCharacterConnections, healthConn)

		-- Quando o personagem morre, apenas soltamos o travamento atual;
		-- o monitoramento continua ativo e volta a funcionar no respawn.
		local diedConn = humanoid.Died:Connect(function()
			dodgeLockedCFrame = nil
		end)
		table.insert(dodgeCharacterConnections, diedConn)
	end

	local function startDodgeFarm()
		if dodgeHeartbeatConnection then return end

		-- Monitora o personagem atual e também troca de "alvo" automaticamente
		-- toda vez que o personagem for recriado (morte/respawn), sem que o
		-- usuário precise reativar o toggle.
		local character = LocalPlayer.Character
		if character then
			hookDodgeCharacter(character)
		end

		dodgeCharacterAddedConnection = LocalPlayer.CharacterAdded:Connect(function(newCharacter)
			if not dodgeFarmEnabled then return end
			dodgeLockedCFrame = nil -- personagem novo: solta o travamento antigo
			task.wait(0.5) -- pequena espera para HumanoidRootPart existir
			hookDodgeCharacter(newCharacter)
		end)

		dodgeHeartbeatConnection = RunService.Heartbeat:Connect(function()
			local success, err = pcall(function()
				local character, humanoid, rootPart = tryGetCharacterParts()
				if not rootPart or not humanoid or humanoid.Health <= 0 then
					return
				end

				-- Destrava automaticamente após 15s sem tomar dano
				if dodgeLockedCFrame and (os.clock() - dodgeLastDamageTime) >= NO_DAMAGE_UNLOCK_TIME then
					dodgeLockedCFrame = nil
					if dodgeTweenHandle.current then
						dodgeTweenHandle.current:Cancel()
						dodgeTweenHandle.current = nil
					end
				end

				-- Enquanto travado, reforça a posição a cada frame (igual o Lock)
				if dodgeLockedCFrame then
					pushTowards(rootPart, dodgeLockedCFrame, dodgeTweenHandle)
				end
			end)

			if not success then
				warn("Yazy Hub | Farm Automático erro: " .. tostring(err))
			end
		end)
	end

	local function stopDodgeFarm()
		dodgeFarmEnabled = false

		if dodgeHeartbeatConnection then
			dodgeHeartbeatConnection:Disconnect()
			dodgeHeartbeatConnection = nil
		end
		if dodgeCharacterAddedConnection then
			dodgeCharacterAddedConnection:Disconnect()
			dodgeCharacterAddedConnection = nil
		end
		disconnectDodgeCharacterConnections()

		if dodgeTweenHandle.current then
			dodgeTweenHandle.current:Cancel()
			dodgeTweenHandle.current = nil
		end

		dodgeLockedCFrame = nil
		dodgeLastHealth = nil
	end

	----------------------------------------------------------------
	-- ANTI-AFK
	----------------------------------------------------------------
	local function startAntiAfk()
		if antiAfkThread then return end

		antiAfkThread = task.spawn(function()
			while antiAfkEnabled do
				task.wait(ANTIAFK_INTERVAL)

				if not antiAfkEnabled then break end

				local success, err = pcall(function()
					local character, humanoid, rootPart = getCharacterParts()
					if not rootPart or not humanoid or humanoid.Health <= 0 then return end

					local originalCFrame = rootPart.CFrame

					-- Pequeno movimento vertical (sobe e desce) para simular atividade
					local upTween = TweenService:Create(
						rootPart,
						TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
						{ CFrame = originalCFrame + Vector3.new(0, 1.5, 0) }
					)
					upTween:Play()
					upTween.Completed:Wait()

					local downTween = TweenService:Create(
						rootPart,
						TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
						{ CFrame = originalCFrame }
					)
					downTween:Play()
					downTween.Completed:Wait()
				end)

				if not success then
					warn("Yazy Hub | Anti-AFK erro: " .. tostring(err))
				end
			end
			antiAfkThread = nil
		end)
	end

	local function stopAntiAfk()
		antiAfkEnabled = false
	end

	----------------------------------------------------------------
	-- TOGGLES
	----------------------------------------------------------------
	local LockToggle = Tab:CreateToggle({
		Name = "Lock",
		CurrentValue = false,
		Flag = "YazyHub_Lock",
		Callback = function(Value)
			lockEnabled = Value
			if Value then
				startLock()
			else
				stopLock()
			end
		end,
	})

	local DodgeFarmToggle = Tab:CreateToggle({
		Name = "Farm Automático",
		CurrentValue = false,
		Flag = "YazyHub_DodgeFarm",
		Callback = function(Value)
			dodgeFarmEnabled = Value
			if Value then
				startDodgeFarm()
			else
				stopDodgeFarm()
			end
		end,
	})

	local AntiAfkToggle = Tab:CreateToggle({
		Name = "Anti-AFK",
		CurrentValue = false,
		Flag = "YazyHub_AntiAfk",
		Callback = function(Value)
			antiAfkEnabled = Value
			if Value then
				startAntiAfk()
			else
				stopAntiAfk()
			end
		end,
	})

	-- Reinicia o Lock automaticamente caso o personagem morra/respawn enquanto ativado
	-- (o Farm Automático já cuida do próprio respawn dentro de startDodgeFarm)
	LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		if lockEnabled and not lockConnection then
			startLock()
		end
	end)

	----------------------------------------------------------------
	-- BOTÃO FLUTUANTE "Y" (60x60) — reabre a UI quando minimizada
	-- Funciona em PC e mobile, é arrastável, e evita o bug de "vazar"
	-- botões da topbar quando a Rayfield é minimizada/escondida.
	----------------------------------------------------------------
	local floatingGui = Instance.new("ScreenGui")
	floatingGui.Name = "YazyHub_FloatingButton"
	floatingGui.ResetOnSpawn = false
	floatingGui.IgnoreGuiInset = true
	floatingGui.DisplayOrder = 999
	floatingGui.Enabled = false -- só aparece quando a UI principal estiver escondida

	if gethui then
		floatingGui.Parent = gethui()
	elseif syn and syn.protect_gui then
		syn.protect_gui(floatingGui)
		floatingGui.Parent = CoreGui
	else
		floatingGui.Parent = CoreGui
	end

	local floatButton = Instance.new("TextButton")
	floatButton.Name = "YazyButton"
	floatButton.Size = UDim2.new(0, 60, 0, 60)
	floatButton.Position = UDim2.new(1, -90, 0.5, -30)
	floatButton.AnchorPoint = Vector2.new(0, 0)
	floatButton.BackgroundColor3 = Color3.fromRGB(20, 14, 36)
	floatButton.AutoButtonColor = false
	floatButton.Text = "Y"
	floatButton.Font = Enum.Font.GothamBold
	floatButton.TextSize = 24
	floatButton.TextColor3 = Color3.fromRGB(235, 225, 250)
	floatButton.ZIndex = 1000
	floatButton.Parent = floatingGui

	local floatCorner = Instance.new("UICorner")
	floatCorner.CornerRadius = UDim.new(1, 0)
	floatCorner.Parent = floatButton

	local floatStroke = Instance.new("UIStroke")
	floatStroke.Color = Color3.fromRGB(140, 70, 230)
	floatStroke.Thickness = 2
	floatStroke.Transparency = 0.2
	floatStroke.Parent = floatButton

	local floatGradient = Instance.new("UIGradient")
	floatGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 30, 180)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 20, 60)),
	})
	floatGradient.Rotation = 45
	floatGradient.Parent = floatButton

	-- Lógica de arraste (funciona com mouse e touch)
	do
		local dragging = false
		local dragStart = nil
		local startPos = nil
		local didDrag = false

		local function beginDrag(input)
			dragging = true
			didDrag = false
			dragStart = input.Position
			startPos = floatButton.Position
		end

		local function updateDrag(input)
			if not dragging then return end
			local delta = input.Position - dragStart
			if delta.Magnitude > 3 then
				didDrag = true
			end
			floatButton.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end

		local function endDrag()
			dragging = false
		end

		floatButton.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				beginDrag(input)
			end
		end)

		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				updateDrag(input)
			end
		end)

		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if dragging then
					endDrag()
					-- Só reabre a UI se não foi um arraste de verdade (clique real)
					if not didDrag then
						floatingGui.Enabled = false
						Rayfield:SetVisibility(true)
					end
				end
			end
		end)
	end

	----------------------------------------------------------------
	-- SINCRONIZAÇÃO: mostra o botão flutuante somente quando a UI está
	-- de fato ESCONDIDA (Hide/K). Isso evita qualquer sobreposição ou
	-- "vazamento" visual entre estados de minimizar/esconder.
	----------------------------------------------------------------
	local lastVisibility = true

	task.spawn(function()
		while floatingGui and floatingGui.Parent do
			local ok, isVisible = pcall(function()
				return Rayfield:IsVisible()
			end)
			if ok and isVisible ~= lastVisibility then
				lastVisibility = isVisible
				floatingGui.Enabled = not isVisible
			end
			task.wait(0.15)
		end
	end)

	----------------------------------------------------------------
	-- NOTIFICAÇÃO DE BOAS-VINDAS
	----------------------------------------------------------------
	Rayfield:Notify({
		Title = "Yazy Hub",
		Content = "Interface carregada com sucesso! Pressione K para abrir/fechar.",
		Duration = 6,
	})

end)

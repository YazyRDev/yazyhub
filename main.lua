--[[

	Yazy Hub
	Script utilizando a biblioteca Rayfield Interface Suite

	Funcionalidades:
	- Tela de loading customizada (barra 0% -> 100% em ~2s, sobe e some, GUI aparece com fade)

	- Aba "Auto-Farm":
		- Toggle "Auto-Farm" -> ciclo 100% automático: fica parado e seguro na
		  zona segura (com anti-afk local); quando o próprio jogo (buraco negro)
		  teleporta o personagem para a zona de perigo (Y < -12), o script trava
		  (lock) no ponto de farm até morrer/ser teleportado, e reinicia o ciclo
		  sozinho, inclusive após respawns — pensado para farmar 100% AFK.

	- Aba "Utilidades":
		- Toggle "Lock" -> trava o personagem na posição em que estava quando
		  ativado (Tween contínuo em Heartbeat, velocidade ~100k studs/s)
		- Toggle "Anti-Buraco Negro" -> Lock dinâmico: trava a posição, mas o
		  ponto travado acompanha o movimento do jogador (WASD/joystick via
		  Humanoid.MoveDirection), permitindo andar livremente dentro do buraco
		  negro sem ser puxado
		- Toggle "Anti-Void / Anti-Dano" -> ao tomar dano ou cair na altura de
		  Y <= -18.21, TP INSTANTÂNEO (sem tween) para Vector3.new(8.82, -18.21,
		  22.64). Reconecta sozinho após resets/respawns via CharacterAdded +
		  watchdog, para nunca "parar de pegar" depois de morrer.
		- Toggle "Anti-AFK" -> movimenta levemente o personagem a cada 3 minutos
		- Toggle "ESP de Players" -> caixa + linha (tracer) + nome + distância
		  para todos os jogadores do servidor, via Drawing API

	- Aba "Webhook":
		- Envia uma mensagem para um webhook do Discord informado pelo usuário.
		  NUNCA envia nada automaticamente — só dispara ao clicar em "Enviar
		  Mensagem". Pode incluir mensagem customizada, nick do jogador e/ou
		  link para entrar no servidor atual.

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
	-- ABA: AUTO-FARM
	----------------------------------------------------------------
	local FarmTab = Window:CreateTab("Auto-Farm", 4483362458)
	FarmTab:CreateSection("Ciclo Automático")

	----------------------------------------------------------------
	-- ABA: UTILIDADES
	----------------------------------------------------------------
	local UtilTab = Window:CreateTab("Utilidades", 4483362458)
	UtilTab:CreateSection("Movimento")

	----------------------------------------------------------------
	-- ABA: WEBHOOK
	----------------------------------------------------------------
	local WebhookTab = Window:CreateTab("Webhook", 4483362458)
	WebhookTab:CreateSection("Enviar para Discord")

	----------------------------------------------------------------
	-- CONSTANTES GERAIS
	----------------------------------------------------------------
	local FARM_SPEED = 100000 -- studs/segundo (movimento praticamente instantâneo)
	local ANTIAFK_INTERVAL = 180 -- 3 minutos

	local SAFE_SPOT = Vector3.new(151.99, 10.53, 67.32)   -- zona segura (lobby)
	local DANGER_SPOT = Vector3.new(-1.06, -12.00, 39.30) -- zona de perigo / ponto de farm
	local DANGER_Y_THRESHOLD = -12 -- Y menor que isso já conta como "zona de perigo"

	----------------------------------------------------------------
	-- HELPERS DE PERSONAGEM
	----------------------------------------------------------------
	local function getCharacterParts()
		local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		return character, humanoid, rootPart
	end

	-- Variante não-bloqueante para uso dentro de loops de Heartbeat: nunca espera
	-- (:Wait()) pelo personagem, apenas retorna nil se ele ainda não existir.
	local function tryGetCharacterParts()
		local character = LocalPlayer.Character
		if not character then return nil, nil, nil end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		return character, humanoid, rootPart
	end

	-- Empurra rootPart até targetCFrame usando tween de velocidade ~100k studs/s.
	-- Reutilizado por todos os sistemas de travamento (Lock, Auto-Farm, Anti-Void, Anti-Buraco).
	-- tweenHandle é uma tabela { current = Tween|nil } usada para cancelar o tween
	-- anterior de cada sistema de forma independente.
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

	local function cframeFacing(rootPart, position)
		local lookVector = rootPart.CFrame.LookVector
		if lookVector.Magnitude == 0 then
			lookVector = Vector3.new(0, 0, -1)
		end
		return CFrame.new(position, position + lookVector)
	end

	----------------------------------------------------------------
	-- LOCK (Utilidades)
	-- Trava o personagem na posição em que estava quando o toggle foi ligado.
	----------------------------------------------------------------
	local lockEnabled = false
	local lockConnection = nil
	local lockedCFrame = nil
	local lockTweenHandle = { current = nil }

	local function startLock()
		if lockConnection then return end

		local character, humanoid, rootPart = getCharacterParts()
		if not rootPart then
			warn("Yazy Hub | Lock: HumanoidRootPart não encontrado, abortando ativação.")
			lockEnabled = false
			return
		end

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
	-- ANTI-VOID / ANTI-DANO (Utilidades)
	--
	-- Enquanto ativado: se o personagem tomar dano OU se a altura (Y) ficar
	-- abaixo de ANTIVOID_Y_THRESHOLD, ele é TELEPORTADO INSTANTANEAMENTE
	-- (sem tween, TP direto) para ANTIVOID_SPOT. Não é travamento permanente:
	-- é um resgate pontual — assim que chega lá, solta o personagem normalmente.
	--
	-- Sobrevive a resets/respawns: reconecta automaticamente no personagem
	-- novo através do CharacterAdded, e também confirma a conexão a cada
	-- segundo (watchdog) para o caso do CharacterAdded disparar antes do
	-- Humanoid existir de fato.
	----------------------------------------------------------------
	local ANTIVOID_SPOT = Vector3.new(8.82, -18.21, 22.64)
	local ANTIVOID_Y_THRESHOLD = -18.21 -- Y menor ou igual a este valor já conta como perigo/queda

	local antiVoidEnabled = false
	local antiVoidHeartbeat = nil
	local antiVoidWatchdog = nil
	local antiVoidCharConn = {}
	local antiVoidCharAddedConn = nil
	local antiVoidLastHealth = nil
	local antiVoidHookedHumanoid = nil -- referência ao Humanoid atualmente monitorado

	local function disconnectAntiVoidCharConnections()
		for _, conn in ipairs(antiVoidCharConn) do
			conn:Disconnect()
		end
		antiVoidCharConn = {}
		antiVoidHookedHumanoid = nil
	end

	-- TP instantâneo (sem tween) para o ponto de resgate, na altura exata dele.
	local function rescueToAntiVoidSpot(rootPart)
		local lookVector = rootPart.CFrame.LookVector
		if lookVector.Magnitude == 0 then
			lookVector = Vector3.new(0, 0, -1)
		end
		rootPart.CFrame = CFrame.new(ANTIVOID_SPOT, ANTIVOID_SPOT + lookVector)
	end

	local function hookAntiVoidCharacter(character)
		disconnectAntiVoidCharConnections()

		local humanoid = character:FindFirstChildOfClass("Humanoid")

		if not humanoid then
			-- Ainda não existe (respawn muito recente): o watchdog em startAntiVoid
			-- tenta de novo a cada 1s até o Humanoid aparecer, sem bloquear nada aqui.
			return
		end

		antiVoidHookedHumanoid = humanoid
		antiVoidLastHealth = humanoid.Health

		local healthConn = humanoid.HealthChanged:Connect(function(newHealth)
			if not antiVoidEnabled then return end

			if antiVoidLastHealth and newHealth < antiVoidLastHealth and newHealth > 0 then
				local _, _, rootPart = tryGetCharacterParts()
				if rootPart then
					rescueToAntiVoidSpot(rootPart)
				end
			end

			antiVoidLastHealth = newHealth
		end)
		table.insert(antiVoidCharConn, healthConn)
	end

	local function startAntiVoid()
		if antiVoidHeartbeat then return end

		local character = LocalPlayer.Character
		if character then
			hookAntiVoidCharacter(character)
		end

		antiVoidCharAddedConn = LocalPlayer.CharacterAdded:Connect(function(newCharacter)
			if not antiVoidEnabled then return end
			hookAntiVoidCharacter(newCharacter)
		end)

		-- Watchdog: garante que o Anti-Void sempre está monitorando o Humanoid
		-- do personagem ATUAL, mesmo se o CharacterAdded disparar cedo demais
		-- ou for perdido por qualquer motivo (é a causa mais comum de "para de
		-- funcionar depois de resetar").
		antiVoidWatchdog = task.spawn(function()
			while antiVoidEnabled do
				task.wait(1)
				local character = LocalPlayer.Character
				if character then
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid ~= antiVoidHookedHumanoid then
						hookAntiVoidCharacter(character)
					end
				end
			end
		end)

		antiVoidHeartbeat = RunService.Heartbeat:Connect(function()
			local success, err = pcall(function()
				local character, humanoid, rootPart = tryGetCharacterParts()
				if not rootPart or not humanoid or humanoid.Health <= 0 then
					return
				end

				-- Também resgata proativamente se a altura já estiver no limite de
				-- perigo, mesmo sem ter tomado dano naquele frame (ex: caiu por
				-- outro motivo, ou o HealthChanged não disparou a tempo).
				if rootPart.Position.Y <= ANTIVOID_Y_THRESHOLD then
					rescueToAntiVoidSpot(rootPart)
				end
			end)

			if not success then
				warn("Yazy Hub | Anti-Void erro: " .. tostring(err))
			end
		end)
	end

	local function stopAntiVoid()
		antiVoidEnabled = false
		if antiVoidHeartbeat then
			antiVoidHeartbeat:Disconnect()
			antiVoidHeartbeat = nil
		end
		if antiVoidCharAddedConn then
			antiVoidCharAddedConn:Disconnect()
			antiVoidCharAddedConn = nil
		end
		disconnectAntiVoidCharConnections()
		antiVoidLastHealth = nil
		antiVoidWatchdog = nil -- a própria condição do while encerra a thread
	end

	----------------------------------------------------------------
	-- ANTI-BURACO NEGRO (Lock dinâmico) (Utilidades)
	--
	-- Funciona como o Lock, mas em vez de travar num ponto FIXO, o ponto
	-- travado se atualiza sempre que o jogador tenta se mover (WASD no PC
	-- ou joystick no mobile via Humanoid.MoveDirection). Assim o "puxão" do
	-- buraco negro é anulado a cada frame, mas o jogador ainda consegue
	-- andar livremente, porque o alvo do travamento acompanha o movimento.
	----------------------------------------------------------------
	local antiBlackHoleEnabled = false
	local antiBlackHoleConnection = nil
	local antiBlackHoleTweenHandle = { current = nil }
	local antiBlackHoleAnchor = nil -- CFrame "base" que é reforçado/deslocado a cada frame

	local ANTIBH_MOVE_SPEED = 45 -- studs/segundo de deslocamento livre do jogador dentro do anti-void

	local function startAntiBlackHole()
		if antiBlackHoleConnection then return end

		local character, humanoid, rootPart = getCharacterParts()
		if not rootPart or not humanoid then
			warn("Yazy Hub | Anti-Buraco Negro: personagem não encontrado, abortando ativação.")
			antiBlackHoleEnabled = false
			return
		end

		antiBlackHoleAnchor = rootPart.CFrame
		local lastStep = os.clock()

		antiBlackHoleConnection = RunService.Heartbeat:Connect(function()
			local success, err = pcall(function()
				if not rootPart or not rootPart.Parent then
					character, humanoid, rootPart = tryGetCharacterParts()
				end

				if not rootPart or not humanoid or humanoid.Health <= 0 then
					lastStep = os.clock()
					return
				end

				local now = os.clock()
				local dt = math.min(now - lastStep, 0.1) -- limita dt para evitar saltos após lag/pausa
				lastStep = now

				-- MoveDirection reflete tanto WASD (PC) quanto o joystick virtual (mobile)
				local moveDirection = humanoid.MoveDirection
				if moveDirection.Magnitude > 0.05 then
					-- Desloca o ponto-âncora na direção do input, para "andar" mesmo travado
					antiBlackHoleAnchor = antiBlackHoleAnchor + (moveDirection * ANTIBH_MOVE_SPEED * dt)
				end

				-- Reforça a posição no ponto-âncora atual, anulando o puxão do buraco negro
				pushTowards(rootPart, antiBlackHoleAnchor, antiBlackHoleTweenHandle)
			end)

			if not success then
				warn("Yazy Hub | Anti-Buraco Negro erro: " .. tostring(err))
			end
		end)
	end

	local function stopAntiBlackHole()
		antiBlackHoleEnabled = false
		if antiBlackHoleConnection then
			antiBlackHoleConnection:Disconnect()
			antiBlackHoleConnection = nil
		end
		if antiBlackHoleTweenHandle.current then
			antiBlackHoleTweenHandle.current:Cancel()
			antiBlackHoleTweenHandle.current = nil
		end
		antiBlackHoleAnchor = nil
	end

	----------------------------------------------------------------
	-- AUTO-FARM (aba Auto-Farm)
	--
	-- Ciclo totalmente automático, pensado para farmar AFK:
	-- 1) Enquanto o personagem está na ZONA SEGURA (perto de SAFE_SPOT em Y),
	--    fica parado ali, sem tomar dano, com um anti-afk leve local.
	-- 2) O PRÓPRIO JOGO teleporta o personagem para a zona de perigo em
	--    algum momento (mecânica do buraco negro). O script apenas monitora
	--    a altura (Y) o tempo todo.
	-- 3) Assim que Y < DANGER_Y_THRESHOLD (entrou na zona de perigo), o
	--    Auto-Farm TRAVA (lock) o personagem em DANGER_SPOT até ele morrer
	--    ou ser teleportado pelo jogo novamente.
	-- 4) Ao detectar morte/respawn ou ao sair da zona de perigo, destrava e
	--    volta a monitorar — reiniciando o ciclo automaticamente, para
	--    sempre, sem qualquer intervenção manual.
	----------------------------------------------------------------
	local autoFarmEnabled = false
	local autoFarmHeartbeat = nil
	local autoFarmTweenHandle = { current = nil }
	local autoFarmCharAddedConn = nil

	-- Estados do ciclo: "safe" (na zona segura) ou "danger" (travado no perigo)
	local autoFarmState = "safe"
	local autoFarmLastAntiAfkTick = 0
	local AUTOFARM_ANTIAFK_INTERVAL = 180 -- 3 minutos, igual ao Anti-AFK manual

	local function autoFarmEnterDanger(rootPart)
		autoFarmState = "danger"
	end

	local function autoFarmEnterSafe()
		autoFarmState = "safe"
		autoFarmLastAntiAfkTick = os.clock()
		if autoFarmTweenHandle.current then
			autoFarmTweenHandle.current:Cancel()
			autoFarmTweenHandle.current = nil
		end
	end

	local function startAutoFarm()
		if autoFarmHeartbeat then return end

		autoFarmState = "safe"
		autoFarmLastAntiAfkTick = os.clock()

		-- Ao respawnar, reinicia o ciclo do zero (assume zona segura de novo)
		autoFarmCharAddedConn = LocalPlayer.CharacterAdded:Connect(function()
			if not autoFarmEnabled then return end
			autoFarmEnterSafe()
		end)

		autoFarmHeartbeat = RunService.Heartbeat:Connect(function()
			local success, err = pcall(function()
				local character, humanoid, rootPart = tryGetCharacterParts()
				if not rootPart or not humanoid or humanoid.Health <= 0 then
					return
				end

				local currentY = rootPart.Position.Y

				if autoFarmState == "safe" then
					-- Fica parado na zona segura (o próprio Heartbeat + pequeno
					-- reforço de posição evita drift, mas sem travar tween pesado)
					if currentY < DANGER_Y_THRESHOLD then
						-- O jogo já teleportou para a zona de perigo: inicia o farm
						autoFarmEnterDanger(rootPart)
					else
						-- Anti-AFK leve local, para não tomar kick por inatividade
						if os.clock() - autoFarmLastAntiAfkTick >= AUTOFARM_ANTIAFK_INTERVAL then
							autoFarmLastAntiAfkTick = os.clock()
							task.spawn(function()
								local okAfk, errAfk = pcall(function()
									local _, _, afkRoot = tryGetCharacterParts()
									if not afkRoot then return end
									local base = afkRoot.CFrame
									local up = TweenService:Create(afkRoot, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = base + Vector3.new(0, 1.5, 0) })
									up:Play()
									up.Completed:Wait()
									local down = TweenService:Create(afkRoot, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { CFrame = base })
									down:Play()
									down.Completed:Wait()
								end)
								if not okAfk then
									warn("Yazy Hub | Auto-Farm Anti-AFK erro: " .. tostring(errAfk))
								end
							end)
						end
					end
				elseif autoFarmState == "danger" then
					-- Travado em DANGER_SPOT até morrer ou ser teleportado pelo jogo.
					local target = cframeFacing(rootPart, DANGER_SPOT)
					pushTowards(rootPart, target, autoFarmTweenHandle)

					-- Se o Y voltou a subir acima do limite (o jogo teleportou de
					-- volta/TP de recompensa), considera o ciclo de perigo encerrado.
					if currentY >= DANGER_Y_THRESHOLD then
						autoFarmEnterSafe()
					end
				end
			end)

			if not success then
				warn("Yazy Hub | Auto-Farm erro: " .. tostring(err))
			end
		end)
	end

	local function stopAutoFarm()
		autoFarmEnabled = false
		if autoFarmHeartbeat then
			autoFarmHeartbeat:Disconnect()
			autoFarmHeartbeat = nil
		end
		if autoFarmCharAddedConn then
			autoFarmCharAddedConn:Disconnect()
			autoFarmCharAddedConn = nil
		end
		if autoFarmTweenHandle.current then
			autoFarmTweenHandle.current:Cancel()
			autoFarmTweenHandle.current = nil
		end
		autoFarmState = "safe"
	end

	----------------------------------------------------------------
	-- ANTI-AFK (Utilidades) — manual/geral, independente do Auto-Farm
	----------------------------------------------------------------
	local antiAfkEnabled = false
	local antiAfkThread = nil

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
	-- ESP DE PLAYERS (Utilidades)
	-- Caixa (box) + linha (tracer) + nome + distância, desenhados com
	-- Roblox Drawing API (leve, não cria Parts/BillboardGui no mundo).
	----------------------------------------------------------------
	local espEnabled = false
	local espRenderConnection = nil
	local espObjects = {} -- [player] = { box = Drawing, name = Drawing, tracer = Drawing, dist = Drawing }

	local ESP_BOX_COLOR = Color3.fromRGB(150, 80, 240)
	local ESP_TRACER_COLOR = Color3.fromRGB(120, 50, 220)
	local ESP_TEXT_COLOR = Color3.fromRGB(235, 225, 250)

	local function createEspDrawingsFor(player)
		if espObjects[player] then return end
		if player == LocalPlayer then return end

		local ok, box = pcall(Drawing.new, "Square")
		if not ok then return end -- executor sem suporte a Drawing: aborta ESP silenciosamente

		box.Thickness = 1.5
		box.Color = ESP_BOX_COLOR
		box.Filled = false
		box.Visible = false

		local tracer = Drawing.new("Line")
		tracer.Thickness = 1.5
		tracer.Color = ESP_TRACER_COLOR
		tracer.Visible = false

		local nameText = Drawing.new("Text")
		nameText.Size = 14
		nameText.Center = true
		nameText.Outline = true
		nameText.Color = ESP_TEXT_COLOR
		nameText.Visible = false

		local distText = Drawing.new("Text")
		distText.Size = 12
		distText.Center = true
		distText.Outline = true
		distText.Color = ESP_TEXT_COLOR
		distText.Visible = false

		espObjects[player] = {
			box = box,
			tracer = tracer,
			name = nameText,
			dist = distText,
		}
	end

	local function destroyEspDrawingsFor(player)
		local objs = espObjects[player]
		if not objs then return end
		for _, drawing in pairs(objs) do
			pcall(function() drawing:Remove() end)
		end
		espObjects[player] = nil
	end

	local function destroyAllEspDrawings()
		for player, _ in pairs(espObjects) do
			destroyEspDrawingsFor(player)
		end
		espObjects = {}
	end

	local function updateEsp()
		local camera = workspace.CurrentCamera
		if not camera then return end

		local _, _, myRoot = tryGetCharacterParts()

		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then
				local character = player.Character
				local targetRoot = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")

				if not espObjects[player] then
					createEspDrawingsFor(player)
				end

				local objs = espObjects[player]
				if objs then
					if targetRoot and humanoid and humanoid.Health > 0 then
						local screenPos, onScreen = camera:WorldToViewportPoint(targetRoot.Position)

						if onScreen and screenPos.Z > 0 then
							-- Estima o tamanho da caixa com base na distância (perspectiva simples)
							local scale = math.clamp(1200 / screenPos.Z, 20, 220)
							local halfW, halfH = scale * 0.45, scale * 0.9

							objs.box.Size = Vector2.new(halfW * 2, halfH * 2)
							objs.box.Position = Vector2.new(screenPos.X - halfW, screenPos.Y - halfH)
							objs.box.Visible = true

							objs.tracer.From = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y)
							objs.tracer.To = Vector2.new(screenPos.X, screenPos.Y + halfH)
							objs.tracer.Visible = true

							objs.name.Position = Vector2.new(screenPos.X, screenPos.Y - halfH - 16)
							objs.name.Text = player.Name
							objs.name.Visible = true

							local distance = myRoot and (myRoot.Position - targetRoot.Position).Magnitude or nil
							objs.dist.Position = Vector2.new(screenPos.X, screenPos.Y + halfH + 4)
							objs.dist.Text = distance and (math.floor(distance) .. " studs") or ""
							objs.dist.Visible = distance ~= nil
						else
							objs.box.Visible = false
							objs.tracer.Visible = false
							objs.name.Visible = false
							objs.dist.Visible = false
						end
					else
						objs.box.Visible = false
						objs.tracer.Visible = false
						objs.name.Visible = false
						objs.dist.Visible = false
					end
				end
			end
		end

		-- Remove Drawings de jogadores que saíram do servidor
		for player, _ in pairs(espObjects) do
			if not player.Parent then
				destroyEspDrawingsFor(player)
			end
		end
	end

	local function startEsp()
		if espRenderConnection then return end

		if not Drawing then
			warn("Yazy Hub | ESP: seu executor não suporta a Drawing API, ESP indisponível.")
			espEnabled = false
			return
		end

		espRenderConnection = RunService.RenderStepped:Connect(function()
			local success, err = pcall(updateEsp)
			if not success then
				warn("Yazy Hub | ESP erro: " .. tostring(err))
			end
		end)
	end

	local function stopEsp()
		espEnabled = false
		if espRenderConnection then
			espRenderConnection:Disconnect()
			espRenderConnection = nil
		end
		destroyAllEspDrawings()
	end

	----------------------------------------------------------------
	-- WEBHOOK (aba Webhook)
	--
	-- Envia uma mensagem para um webhook do Discord informado pelo próprio
	-- usuário. NUNCA é enviado automaticamente — só dispara quando o usuário
	-- clica no botão "Enviar". A mensagem pode incluir o nick do jogador e/ou
	-- um link de convite para o servidor atual, além de um texto customizado.
	----------------------------------------------------------------
	local webhookUrl = ""
	local webhookMessage = ""
	local webhookIncludeNick = true
	local webhookIncludeInviteLink = false

	-- Função de request compatível com a maioria dos executores modernos
	local httpRequestFunc = (syn and syn.request) or (fluxus and fluxus.request) or (http and http.request) or http_request or request

	-- Gera um link de convite para o servidor/jogo ATUAL (não é um convite de
	-- Discord — é um link do próprio Roblox que leva outras pessoas direto
	-- para este servidor específico, via JobId).
	local function getServerInviteLink()
		local placeId = game.PlaceId
		local jobId = game.JobId

		if not jobId or jobId == "" then
			return "https://www.roblox.com/games/" .. tostring(placeId)
		end

		return "https://www.roblox.com/games/start?placeId=" .. tostring(placeId) .. "&gameInstanceId=" .. tostring(jobId)
	end

	local function sendWebhook()
		if webhookUrl == "" then
			Rayfield:Notify({
				Title = "Webhook",
				Content = "Cole a URL do webhook antes de enviar.",
				Duration = 5,
			})
			return
		end

		if not httpRequestFunc then
			Rayfield:Notify({
				Title = "Webhook",
				Content = "Seu executor não suporta requests HTTP (request/http_request).",
				Duration = 6,
			})
			return
		end

		local descriptionParts = {}

		if webhookMessage ~= "" then
			table.insert(descriptionParts, webhookMessage)
		end

		if webhookIncludeNick then
			table.insert(descriptionParts, "**Player:** " .. LocalPlayer.Name .. " (@" .. LocalPlayer.DisplayName .. ")")
		end

		if webhookIncludeInviteLink then
			table.insert(descriptionParts, "**Entrar no servidor:** " .. getServerInviteLink())
		end

		if #descriptionParts == 0 then
			Rayfield:Notify({
				Title = "Webhook",
				Content = "Escreva uma mensagem ou ative pelo menos uma opção (nick/link) antes de enviar.",
				Duration = 6,
			})
			return
		end

		local payload = {
			username = "Yazy Hub",
			embeds = {
				{
					title = "Yazy Hub — Notificação",
					description = table.concat(descriptionParts, "\n\n"),
					color = 9109759, -- roxo, combinando com o tema
				}
			}
		}

		local ok, encoded = pcall(function()
			return game:GetService("HttpService"):JSONEncode(payload)
		end)

		if not ok then
			Rayfield:Notify({
				Title = "Webhook",
				Content = "Falha ao montar a mensagem. Tente novamente.",
				Duration = 5,
			})
			return
		end

		task.spawn(function()
			local success, result = pcall(function()
				return httpRequestFunc({
					Url = webhookUrl,
					Method = "POST",
					Headers = {
						["Content-Type"] = "application/json",
					},
					Body = encoded,
				})
			end)

			if success then
				Rayfield:Notify({
					Title = "Webhook",
					Content = "Mensagem enviada com sucesso!",
					Duration = 5,
				})
			else
				warn("Yazy Hub | Webhook erro: " .. tostring(result))
				Rayfield:Notify({
					Title = "Webhook",
					Content = "Falha ao enviar. Verifique a URL e tente novamente.",
					Duration = 6,
				})
			end
		end)
	end

	----------------------------------------------------------------
	-- TOGGLES — ABA AUTO-FARM
	----------------------------------------------------------------
	FarmTab:CreateToggle({
		Name = "Auto-Farm",
		CurrentValue = false,
		Flag = "YazyHub_AutoFarm",
		Callback = function(Value)
			autoFarmEnabled = Value
			if Value then
				startAutoFarm()
			else
				stopAutoFarm()
			end
		end,
	})

	FarmTab:CreateParagraph({
		Title = "Como funciona",
		Content = "Fica parado na zona segura (com anti-afk automático) até o jogo te puxar para o buraco negro. Quando isso acontece, trava no ponto de farm até você morrer ou ser teleportado, e reinicia o ciclo sozinho — inclusive após a morte."
	})

	----------------------------------------------------------------
	-- TOGGLES — ABA UTILIDADES
	----------------------------------------------------------------
	local LockToggle = UtilTab:CreateToggle({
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

	local AntiBlackHoleToggle = UtilTab:CreateToggle({
		Name = "Anti-Buraco Negro (andar livre)",
		CurrentValue = false,
		Flag = "YazyHub_AntiBlackHole",
		Callback = function(Value)
			antiBlackHoleEnabled = Value
			if Value then
				startAntiBlackHole()
			else
				stopAntiBlackHole()
			end
		end,
	})

	local AntiVoidToggle = UtilTab:CreateToggle({
		Name = "Anti-Void / Anti-Dano",
		CurrentValue = false,
		Flag = "YazyHub_AntiVoid",
		Callback = function(Value)
			antiVoidEnabled = Value
			if Value then
				startAntiVoid()
			else
				stopAntiVoid()
			end
		end,
	})

	UtilTab:CreateSection("Geral")

	local AntiAfkToggle = UtilTab:CreateToggle({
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

	local EspToggle = UtilTab:CreateToggle({
		Name = "ESP de Players",
		CurrentValue = false,
		Flag = "YazyHub_Esp",
		Callback = function(Value)
			espEnabled = Value
			if Value then
				startEsp()
			else
				stopEsp()
			end
		end,
	})

	-- Reinicia o Lock automaticamente caso o personagem morra/respawn enquanto ativado
	-- (Auto-Farm e Anti-Void já cuidam do próprio respawn em suas respectivas funções)
	LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		if lockEnabled and not lockConnection then
			startLock()
		end
	end)

	----------------------------------------------------------------
	-- ELEMENTOS — ABA WEBHOOK
	-- Nada aqui é enviado automaticamente: só quando o usuário clica em
	-- "Enviar Mensagem".
	----------------------------------------------------------------
	WebhookTab:CreateInput({
		Name = "URL do Webhook",
		CurrentValue = "",
		PlaceholderText = "https://discord.com/api/webhooks/...",
		Ext = true,
		RemoveTextAfterFocusLost = false,
		Callback = function(Value)
			webhookUrl = Value
		end,
	})

	WebhookTab:CreateInput({
		Name = "Mensagem personalizada",
		CurrentValue = "",
		PlaceholderText = "Escreva sua mensagem (opcional)",
		Ext = true,
		RemoveTextAfterFocusLost = false,
		Callback = function(Value)
			webhookMessage = Value
		end,
	})

	WebhookTab:CreateSection("O que incluir")

	WebhookTab:CreateToggle({
		Name = "Incluir meu nick",
		CurrentValue = true,
		Flag = "YazyHub_WebhookIncludeNick",
		Callback = function(Value)
			webhookIncludeNick = Value
		end,
	})

	WebhookTab:CreateToggle({
		Name = "Incluir link para entrar no servidor",
		CurrentValue = false,
		Flag = "YazyHub_WebhookIncludeInvite",
		Callback = function(Value)
			webhookIncludeInviteLink = Value
		end,
	})

	WebhookTab:CreateSection("Enviar")

	WebhookTab:CreateButton({
		Name = "Enviar Mensagem",
		Callback = function()
			sendWebhook()
		end,
	})

	WebhookTab:CreateParagraph({
		Title = "Aviso",
		Content = "Nada é enviado automaticamente. A mensagem só é disparada quando você clica no botão acima."
	})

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

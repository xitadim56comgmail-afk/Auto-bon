-- Roube um Ovo (Steal an Egg): painel, ovos em tempo real, ESP e roubo.
-- Nomes internos tirados do raw.txt (script de terceiros), sem versao do jogo
-- informada. Nada aqui foi testado dentro do jogo.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local Pathfinding = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")
local Replicated = game:GetService("ReplicatedStorage")

local CONFIG = {
    PromptPart = "SmartPromptPart",   -- raw.txt
    PromptName = "CarryAreaEgg",      -- raw.txt
    PromptMatch = 12,   -- distancia maxima prompt <-> ovo (studs), suposicao
    Refresh = 0.5,
    MaxEsp = 25,
    GlideFactor = 1.0,
    MoveTimeout = 60,
    RetryDelay = 10,
}

local LocalPlayer = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.RoubeOvoStop then env.RoubeOvoStop() end

local alive, job, auto, espOn, glide = true, 0, false, true, false
local byRarity = true
local manualBase, selected
local filterText = ""
local carrying, carryUid, deliveredAt = false, nil, 0
local eggs, markers, failed, connections = {}, {}, {}, {}

local function character()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return char, hum, root end
end

local function child(...)
    local node = Replicated
    for _, name in ipairs({ ... }) do
        node = node and node:FindFirstChild(name)
    end
    return node
end

local function load(...)
    local module = child(...)
    if not module then return nil end
    local ok, value = pcall(require, module)
    return ok and type(value) == "table" and value or nil
end

local EggState = load("Client", "EggState")
local PlotState = load("Client", "PlotState")
local Assets = load("Data", "Assets")

if EggState and EggState.CarryChanged then
    local ok, c = pcall(function()
        return EggState.CarryChanged:Connect(function(info)
            carrying = type(info) == "table" and info.IsCarrying == true
            carryUid = carrying and info.Uid or nil
        end)
    end)
    if ok and c then table.insert(connections, c) end
end

local verdict = child("Packages", "Networking", "RE/EggWorld/FieldEggRedeemVerdict")
if verdict and verdict:IsA("RemoteEvent") then
    table.insert(connections, verdict.OnClientEvent:Connect(function() deliveredAt = os.clock() end))
end

local function eggModel(uid)
    local slots = Workspace:FindFirstChild("AreaEggSlotsClient")
    return Workspace:FindFirstChild(uid) or (slots and slots:FindFirstChild(uid))
end

local function eggPosition(record, model)
    if model and model:IsA("Model") then return model:GetPivot().Position end
    if typeof(record.CFrame) == "CFrame" then return record.CFrame.Position end
end

local function describe(category)
    local info = Assets and type(Assets.Directory) == "table" and Assets.Directory[tostring(category)]
    if type(info) ~= "table" then return tostring(category or "Ovo"), "", 0 end
    local rarity = type(info.Rarity) == "table" and info.Rarity or {}
    return tostring(info.DisplayName or category),
        tostring(rarity.DisplayName or rarity._id or ""),
        tonumber(rarity.RarityNumber or rarity.Rank) or 0
end

local function carryPrompts()
    local list = {}
    for _, part in ipairs(Workspace:GetChildren()) do
        if part.Name == CONFIG.PromptPart and part:IsA("BasePart") then
            local prompt = part:FindFirstChild(CONFIG.PromptName)
            if prompt and prompt:IsA("ProximityPrompt") then
                table.insert(list, { prompt = prompt, position = part.Position, part = part })
            end
        end
    end
    return list
end

local function promptNear(position)
    local best, bestDistance = nil, CONFIG.PromptMatch
    for _, item in ipairs(carryPrompts()) do
        local d = (item.position - position).Magnitude
        if d <= bestDistance then best, bestDistance = item.prompt, d end
    end
    return best
end

local function readRecords()
    if not (EggState and type(EggState.ReadFieldEggs) == "function") then return nil end
    local ok, data = pcall(EggState.ReadFieldEggs)
    if ok and type(data) == "table" and type(data.Records) == "table" then return data.Records end
end

local function scan()
    local _, _, root = character()
    local list = {}
    local function add(egg)
        if filterText ~= "" and not string.find(string.lower(egg.name .. " " .. egg.rarity), filterText, 1, true) then
            return
        end
        egg.distance = root and (egg.position - root.Position).Magnitude or 0
        table.insert(list, egg)
    end

    local records = readRecords()
    if records then
        local own = "FirstAreaEgg_" .. LocalPlayer.UserId
        for _, r in pairs(records) do
            if type(r) == "table" and type(r.Uid) == "string" and (r.State == "Slot" or r.State == "Dropped")
                -- o primeiro ovo de outro jogador nao e seu para pegar
                and (string.sub(r.Uid, 1, 13) ~= "FirstAreaEgg_" or string.sub(r.Uid, 1, #own) == own) then
                local model = eggModel(r.Uid)
                local position = eggPosition(r, model)
                if position then
                    local name, rarity, rank = describe(r.AssetCategory)
                    add({ key = r.Uid, uid = r.Uid, name = name, rarity = rarity, rank = rank,
                        position = position, model = model })
                end
            end
        end
    else
        -- sem o modulo do jogo: so enxerga os prompts que ja existem no mapa
        for _, item in ipairs(carryPrompts()) do
            add({ key = item.prompt, name = "Ovo", rarity = "", rank = 0,
                position = item.position, model = item.part })
        end
    end

    table.sort(list, function(a, b)
        if byRarity and a.rank ~= b.rank then return a.rank > b.rank end
        return a.distance < b.distance
    end)
    eggs = list
end

local function basePosition()
    if manualBase then return manualBase end
    if PlotState and type(PlotState.ResolvePlot) == "function" then
        local ok, plot = pcall(PlotState.ResolvePlot)
        local center = ok and plot and plot.CenterPoint
        if center and center:IsA("BasePart") then return center.Position + Vector3.new(0, 3, 0) end
    end
end

-- ================= painel =================
local host = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")

local function make(class, props, parent)
    local obj = Instance.new(class)
    for key, value in pairs(props) do obj[key] = value end
    obj.Parent = parent
    return obj
end

local root = make("Folder", { Name = "RoubeOvo" }, host)
local gui = make("ScreenGui", { ResetOnSpawn = false, DisplayOrder = 50 }, root)
local espFolder = make("Folder", { Name = "ESP" }, root)

local frame = make("Frame", { Size = UDim2.fromOffset(270, 340), Position = UDim2.fromOffset(20, 80),
    BackgroundColor3 = Color3.fromRGB(22, 22, 28), BorderSizePixel = 0, Active = true }, gui)
local title = make("TextButton", { Size = UDim2.new(1, 0, 0, 28), Text = "Roube um Ovo  [-]", AutoButtonColor = false,
    BackgroundColor3 = Color3.fromRGB(255, 176, 32), TextColor3 = Color3.new(0, 0, 0),
    Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0 }, frame)
local body = make("Frame", { Size = UDim2.new(1, 0, 1, -28), Position = UDim2.fromOffset(0, 28),
    BackgroundTransparency = 1 }, frame)

local function button(text, x, y, w, parent)
    return make("TextButton", { Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 28),
        BackgroundColor3 = Color3.fromRGB(45, 45, 56), TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.Gotham, TextSize = 12, BorderSizePixel = 0 }, parent or body)
end

local baseBtn = button("Marcar base", 6, 6, 126)
local stealBtn = button("Roubar", 138, 6, 126)
local autoBtn = button("Auto: OFF", 6, 38, 126)
local stopBtn = button("PARAR", 138, 38, 126)
local espBtn = button("ESP: ON", 6, 70, 82)
local modeBtn = button("Andar", 94, 70, 82)
local diagBtn = button("Diagnostico", 182, 70, 82)

local search = make("TextBox", { PlaceholderText = "filtrar por nome", Text = "", ClearTextOnFocus = false,
    Position = UDim2.fromOffset(6, 102), Size = UDim2.fromOffset(170, 24),
    BackgroundColor3 = Color3.fromRGB(34, 34, 42), TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.Gotham, TextSize = 12, BorderSizePixel = 0 }, body)
local sortBtn = button("Raros", 182, 100, 82)
local status = make("TextLabel", { Position = UDim2.fromOffset(6, 130), Size = UDim2.fromOffset(258, 30),
    BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(255, 210, 120), TextWrapped = true,
    Font = Enum.Font.Gotham, TextSize = 11, Text = EggState and "Jogo reconhecido." or "Modulo EggState nao carregou; usando so os prompts." }, body)
local listFrame = make("ScrollingFrame", { Position = UDim2.fromOffset(6, 164), Size = UDim2.fromOffset(258, 142),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, body)
make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)

local rows = {}
local function refreshList()
    for i = 1, math.max(#eggs, #rows) do
        local egg, row = eggs[i], rows[i]
        if egg and not row then
            row = { button = button("", 0, 0, 250, listFrame) }
            row.button.LayoutOrder = i
            row.button.Activated:Connect(function()
                selected = row.key
                status.Text = "Selecionado: " .. row.name
            end)
            rows[i] = row
        end
        if row then
            row.button.Visible = egg ~= nil
            if egg then
                row.key, row.name = egg.key, egg.name
                row.button.Text = string.format("%s %s - %d studs", egg.name, egg.rarity, egg.distance)
                row.button.BackgroundColor3 = egg.key == selected
                    and Color3.fromRGB(150, 100, 20) or Color3.fromRGB(45, 45, 56)
            end
        end
    end
end

local function removeMarker(key)
    local m = markers[key]
    if m then
        m.highlight:Destroy()
        m.board:Destroy()
        markers[key] = nil
    end
end

local function refreshEsp()
    local wanted, count = {}, 0
    for _, egg in ipairs(espOn and eggs or {}) do
        if egg.model then -- ovo longe demais pode nao estar carregado no cliente
            wanted[egg.key] = true
            count = count + 1
            local m = markers[egg.key]
            if not m then
                local highlight = make("Highlight", { FillColor = Color3.fromRGB(255, 176, 32), FillTransparency = 0.6 }, espFolder)
                local board = make("BillboardGui", { AlwaysOnTop = true, Size = UDim2.fromOffset(200, 30),
                    StudsOffset = Vector3.new(0, 3, 0) }, espFolder)
                local label = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                    TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0,
                    Font = Enum.Font.GothamBold, TextSize = 13 }, board)
                m = { highlight = highlight, board = board, label = label }
                markers[egg.key] = m
            end
            m.highlight.Adornee = egg.model
            m.board.Adornee = egg.model
            m.label.Text = string.format("%s %s [%d]", egg.name, egg.rarity, egg.distance)
            if count >= CONFIG.MaxEsp then break end
        end
    end
    for key in pairs(markers) do
        if not wanted[key] then removeMarker(key) end
    end
end

-- ================= movimento e roubo =================
local function cancelled(id)
    return not alive or id ~= job
end

local function glideTo(target, id)
    local started = os.clock()
    while not cancelled(id) and os.clock() - started < CONFIG.MoveTimeout do
        local _, hum, hrp = character()
        if not hum then return false end
        local offset = target - hrp.Position
        if offset.Magnitude < 4 then return true end
        local dt = RunService.Heartbeat:Wait()
        local step = math.min(offset.Magnitude, hum.WalkSpeed * CONFIG.GlideFactor * dt)
        hrp.CFrame = hrp.CFrame + offset.Unit * step
        hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
    end
    return false
end

local function walkTo(target, id)
    local started = os.clock()
    while not cancelled(id) and os.clock() - started < CONFIG.MoveTimeout do
        local _, hum, hrp = character()
        if not hum then return false end
        local d = target - hrp.Position
        if Vector3.new(d.X, 0, d.Z).Magnitude < 6 and math.abs(d.Y) < 15 then return true end

        local path = Pathfinding:CreatePath({ AgentCanJump = true })
        local ok = pcall(path.ComputeAsync, path, hrp.Position, target)
        local points = {}
        if ok and path.Status == Enum.PathStatus.Success then points = path:GetWaypoints() end
        if #points < 2 then points = { { Position = hrp.Position }, { Position = target } } end

        for i = 2, #points do
            if cancelled(id) or hum.Health <= 0 then return false end
            local point = points[i]
            if point.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
            hum:MoveTo(point.Position)
            local t = os.clock()
            while (Vector3.new(point.Position.X, hrp.Position.Y, point.Position.Z) - hrp.Position).Magnitude > 4 do
                if cancelled(id) or os.clock() - t > 2 then break end
                RunService.Heartbeat:Wait()
            end
            if os.clock() - t > 2 then
                hum.Jump = true
                break -- travou: recalcula o caminho
            end
        end
    end
    return false
end

local function moveTo(target, id)
    if glide then return glideTo(target, id) end
    return walkTo(target, id)
end

local function fire(prompt)
    if fireproximityprompt then
        fireproximityprompt(prompt)
    else
        prompt:InputHoldBegin()
        task.wait(prompt.HoldDuration + 0.15)
        prompt:InputHoldEnd()
    end
end

local function deliver(id)
    local base = basePosition()
    if not base then
        status.Text = "Base nao encontrada: fique nela e toque em 'Marcar base'."
        return
    end
    status.Text = "Levando o ovo pra base"
    local started = os.clock()
    if not moveTo(base, id) then
        if not cancelled(id) then status.Text = "Nao consegui voltar pra base." end
        return
    end
    local t = os.clock()
    while carrying and os.clock() - t < 5 and not cancelled(id) do task.wait(0.1) end
    if deliveredAt >= started then
        status.Text = "Servidor respondeu a entrega."
    elseif carrying then
        status.Text = "Na base, mas ainda carregando. Ande ate o cercado."
    else
        status.Text = "Cheguei na base. Confira se o ovo entrou."
    end
end

local function steal(egg, id)
    status.Text = "Indo ate " .. egg.name
    if not moveTo(egg.position, id) then
        failed[egg.key] = os.clock()
        if not cancelled(id) then status.Text = "Nao consegui chegar no ovo." end
        return
    end

    local taken, t = false, os.clock()
    while not taken and os.clock() - t < 3 and not cancelled(id) do
        local prompt = promptNear(egg.position)
        if prompt then
            pcall(fire, prompt)
        elseif egg.uid and EggState and type(EggState.CarryFieldEgg) == "function" then
            pcall(EggState.CarryFieldEgg, egg.uid)
        end
        task.wait(0.3)
        -- sem o sinal CarryChanged, o sumico do prompt e so um indicio
        taken = carrying or (not EggState and prompt ~= nil and not prompt:IsDescendantOf(Workspace))
    end
    if cancelled(id) then return end
    if not taken then
        failed[egg.key] = os.clock()
        status.Text = "Pegada nao confirmada. Toque em Diagnostico."
        return
    end
    deliver(id)
end

local busy = false
local function pickTarget()
    scan()
    for _, egg in ipairs(eggs) do
        if egg.key == selected then return egg end
    end
    for _, egg in ipairs(eggs) do
        if not failed[egg.key] or os.clock() - failed[egg.key] > CONFIG.RetryDelay then return egg end
    end
end

local function runSteal()
    if busy then return end
    busy = true
    local id = job
    local ok, err = pcall(function()
        if carrying then return deliver(id) end
        local egg = pickTarget()
        if egg then steal(egg, id) else status.Text = "Nenhum ovo disponivel." end
    end)
    if not ok then status.Text = "Erro: " .. tostring(err) end
    busy = false
end

local function stop()
    job = job + 1
    auto = false
    autoBtn.Text = "Auto: OFF"
    local _, hum, hrp = character()
    if hum then hum:MoveTo(hrp.Position) end
    status.Text = "Parado."
end

-- ================= botoes =================
baseBtn.Activated:Connect(function()
    local _, _, hrp = character()
    if hrp then
        manualBase = hrp.Position
        status.Text = "Base marcada."
    end
end)
stealBtn.Activated:Connect(runSteal)
stopBtn.Activated:Connect(stop)
autoBtn.Activated:Connect(function()
    if auto then return stop() end
    if not basePosition() then status.Text = "Marque a base primeiro." return end
    auto = true
    autoBtn.Text = "Auto: ON"
end)
espBtn.Activated:Connect(function()
    espOn = not espOn
    espBtn.Text = espOn and "ESP: ON" or "ESP: OFF"
end)
modeBtn.Activated:Connect(function()
    glide = not glide
    modeBtn.Text = glide and "Deslizar" or "Andar"
end)
sortBtn.Activated:Connect(function()
    byRarity = not byRarity
    sortBtn.Text = byRarity and "Raros" or "Perto"
end)
search:GetPropertyChangedSignal("Text"):Connect(function()
    filterText = string.lower(search.Text)
    selected = nil
end)
diagBtn.Activated:Connect(function()
    local records = readRecords()
    local lines = { string.format("PlaceId=%d Version=%d EggState=%s PlotState=%s Assets=%s verdict=%s base=%s",
        game.PlaceId, game.PlaceVersion, tostring(EggState ~= nil), tostring(PlotState ~= nil),
        tostring(Assets ~= nil), tostring(verdict ~= nil), tostring(basePosition())),
        "prompts " .. CONFIG.PromptName .. " = " .. #carryPrompts() }
    local shown = 0
    for _, r in pairs(records or {}) do
        local fields = {}
        for k, v in pairs(r) do table.insert(fields, tostring(k) .. "=" .. tostring(v)) end
        table.insert(lines, table.concat(fields, "; "))
        shown = shown + 1
        if shown >= 8 then break end
    end
    local report = table.concat(lines, "\n")
    print(report)
    if setclipboard then setclipboard(report) end
    status.Text = setclipboard and "Diagnostico copiado." or "Diagnostico no console."
end)

-- arrastar pelo titulo; toque curto minimiza
local dragInput, dragStart, startPos, moved
title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragInput, dragStart, startPos, moved = input, input.Position, frame.Position, false
    end
end)
table.insert(connections, UserInput.InputChanged:Connect(function(input)
    if not dragInput then return end
    if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        if delta.Magnitude > 6 then moved = true end
        frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end))
table.insert(connections, UserInput.InputEnded:Connect(function(input)
    if input ~= dragInput then return end
    dragInput = nil
    if not moved then
        body.Visible = not body.Visible
        frame.Size = UDim2.fromOffset(270, body.Visible and 340 or 28)
        title.Text = body.Visible and "Roube um Ovo  [-]" or "Roube um Ovo  [+]"
    end
end))
table.insert(connections, UserInput.InputBegan:Connect(function(input, processed)
    if not processed and input.KeyCode == Enum.KeyCode.RightShift then gui.Enabled = not gui.Enabled end
end))

env.RoubeOvoStop = function()
    alive = false
    job = job + 1
    for _, c in ipairs(connections) do c:Disconnect() end
    root:Destroy()
end

task.spawn(function()
    while alive do
        local ok, err = pcall(function()
            scan()
            refreshList()
            refreshEsp()
        end)
        if not ok then warn("[RoubeOvo] " .. tostring(err)) end
        if auto and not busy then task.spawn(runSteal) end
        task.wait(CONFIG.Refresh)
    end
end)

--[[
	QueenBee H  v2.0.0   (QBH)
	----------------------------------------------------------------------
	Hub de modulos con identidad propia: paleta negro y dorado (abejas, miel y colmenas), navegacion inferior,
	almacenamiento en PointSaveData/QueenBeeH con migracion automatica desde la carpeta heredada y administracion
	centralizada de conexiones.
	Incluye: capa de compatibilidad ODH (shared.CreateTab / tab:AddSection / section:AddXxx),
	administrador de modulos (Local + GitHub) y el modulo Murder Mystery 2.
	Motor visual: derivado del motor de YARHM 1.21 (Aetherion) y reescrito para QueenBee H.

	ENTREGA POR PARTES: este archivo se arma concatenando las partes en orden.
	PARTE 1 (v2.0.0) = cabecera, version, paleta de marca, deteccion de capacidades, instancias y plantillas visuales
	                   (hasta el dialogo "Add module"; el boton flotante _QBHToggle desaparece).
]]

if not game:IsLoaded() then
	game:GetService("StarterGui"):SetCore("SendNotification", {
		Title = "QueenBee H",
		Text = "Esperando a que el juego termine de cargar...",
		Duration = 5
	})
	game.Loaded:Wait()
end

-- ============================================================
-- [QBH] Espacio de nombres global, capacidades y reinicio limpio
-- ============================================================
local QBH = {
	Name = "QueenBee H",
	Version = "2.0.0",
	Root = "QueenBeeH",              -- carpeta base nueva: PointSaveData/QueenBeeH (la crea el Storage Manager)
	LegacyRoot = "YARHM_Custom",     -- carpeta heredada: solo se LEE durante la migracion automatica, nunca se borra
	Capabilities = {},
	Missing = {},
	LogBuffer = {},
}

-- Paleta de marca: negro grafito + oro metalico (abejas, miel, colmenas). Todas las partes la leen de QBH.Palette
-- (asi no se gastan locals del chunk).
QBH.Palette = {
	Black = Color3.fromRGB(8, 8, 10),
	Graphite = Color3.fromRGB(20, 20, 24),
	Graphite2 = Color3.fromRGB(32, 32, 38),
	Graphite3 = Color3.fromRGB(46, 46, 54),
	Gold = Color3.fromRGB(255, 196, 48),
	GoldDeep = Color3.fromRGB(176, 124, 12),
	GoldPale = Color3.fromRGB(255, 236, 168),
	Text = Color3.fromRGB(246, 241, 226),
	TextDim = Color3.fromRGB(170, 164, 148),
	Danger = Color3.fromRGB(235, 70, 70),
	Ok = Color3.fromRGB(120, 220, 130),
}
-- Degradado dorado metalico (bordes y acentos) y degradado oscuro (fondos)
QBH.Palette.GoldMetal = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 78, 18)),
	ColorSequenceKeypoint.new(0.18, Color3.fromRGB(184, 134, 11)),
	ColorSequenceKeypoint.new(0.34, Color3.fromRGB(232, 190, 70)),
	ColorSequenceKeypoint.new(0.46, Color3.fromRGB(255, 243, 176)),
	ColorSequenceKeypoint.new(0.52, Color3.fromRGB(255, 252, 225)),
	ColorSequenceKeypoint.new(0.60, Color3.fromRGB(226, 178, 56)),
	ColorSequenceKeypoint.new(0.78, Color3.fromRGB(150, 105, 20)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 78, 18)),
})
QBH.Palette.DarkSeq = ColorSequence.new(Color3.fromRGB(14, 14, 17), Color3.fromRGB(34, 34, 40))

QBH.Env = (getgenv and getgenv()) or _G

-- Si ya habia una instancia ejecutandose, se destruye antes de crear la nueva.
if QBH.Env.QueenBeeH and type(QBH.Env.QueenBeeH.Destroy) == "function" then
	pcall(QBH.Env.QueenBeeH.Destroy)
end
QBH.Env.QueenBeeH = QBH

-- Deteccion de funciones del executor. Si falta alguna se informa; NUNCA se simula el guardado.
do
	local fileApi = {
		isfolder = isfolder, makefolder = makefolder, isfile = isfile, writefile = writefile,
		readfile = readfile, delfile = delfile, listfiles = listfiles,
	}
	local caps = QBH.Capabilities
	caps.FileApi = fileApi
	caps.Persistent = true
	for _, name in ipairs({"isfolder", "makefolder", "isfile", "writefile", "readfile", "delfile", "listfiles"}) do
		if type(fileApi[name]) ~= "function" then -- (los nil no existen como clave, por eso se recorre una lista fija)
			caps.Persistent = false
			table.insert(QBH.Missing, name)
		end
	end
	caps.Http = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
		or (syn and type(syn.request) == "function" and syn.request) or nil
	caps.Loadstring = type(loadstring) == "function"
	caps.GetHui = type(gethui) == "function"
	caps.ProtectGui = (syn and type(syn.protect_gui) == "function" and syn.protect_gui)
		or (type(protect_gui) == "function" and protect_gui) or nil
	if not caps.Http then table.insert(QBH.Missing, "request/http_request") end
	if not caps.Loadstring then table.insert(QBH.Missing, "loadstring") end
end

-- Aviso temprano (antes de que exista la UI) usando el sistema nativo de Roblox.
function QBH.EarlyNotify(title, text, duration)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {Title = title, Text = text, Duration = duration or 6})
	end)
end

if not QBH.Capabilities.Persistent then
	QBH.EarlyNotify("QueenBee H", "Guardado persistente NO disponible (faltan: " .. table.concat(QBH.Missing, ", ") .. "). Los cambios no se guardaran.", 10)
end

-- Padre seguro para la ScreenGui: gethui > CoreGui > PlayerGui.
local function QBH_ResolveGuiParent()
	if QBH.Capabilities.GetHui then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then return hui end
	end
	local okCore = pcall(function() return game:GetService("CoreGui"):GetChildren() end)
	if okCore then return game:GetService("CoreGui") end
	return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

-- ============================================================
-- [QBH ENGINE] Instancias (plantillas visuales en negro y dorado)
-- Eliminados: LocalScript/ModuleScript embebidos (Flee the Facility, Universal, Forsaken, Init, FlyUtility...).
-- La logica de esos scripts se reescribe en las siguientes partes como modulos internos.
-- ============================================================

local Converted = {
	["_QBH"] = Instance.new("ScreenGui");
	["_DropdownFrameSample"] = Instance.new("Frame");
	["_UICorner1"] = Instance.new("UICorner");
	["_UIGradient"] = Instance.new("UIGradient");
	["_UIStroke"] = Instance.new("UIStroke");
	["_UIGradient1"] = Instance.new("UIGradient");
	["_ScrollingFrame"] = Instance.new("ScrollingFrame");
	["_UIListLayout"] = Instance.new("UIListLayout");
	["_Sample"] = Instance.new("TextButton");
	["_UIPadding1"] = Instance.new("UIPadding");
	["_UICorner2"] = Instance.new("UICorner");
	["_UIPadding2"] = Instance.new("UIPadding");
	["_themedColor"] = Instance.new("StringValue");
	["_ListButton"] = Instance.new("TextButton");
	["_UICorner3"] = Instance.new("UICorner");
	["_Notifications"] = Instance.new("Frame");
	["_UIListLayout1"] = Instance.new("UIListLayout");
	["_UIPadding3"] = Instance.new("UIPadding");
	["_Placeholder"] = Instance.new("Frame");
	["_UICorner4"] = Instance.new("UICorner");
	["_TextLabel"] = Instance.new("TextLabel");
	["_TextBoxPlaceholder"] = Instance.new("Frame");
	["_UIListLayout2"] = Instance.new("UIListLayout");
	["_TextButton"] = Instance.new("TextButton");
	["_UICorner5"] = Instance.new("UICorner");
	["_UIPadding4"] = Instance.new("UIPadding");
	["_TextBox"] = Instance.new("TextBox");
	["_UICorner6"] = Instance.new("UICorner");
	["_FloatingButton"] = Instance.new("TextButton");
	["_UIPadding5"] = Instance.new("UIPadding");
	["_UICorner7"] = Instance.new("UICorner");
	["_UIStroke1"] = Instance.new("UIStroke");
	["_Lock"] = Instance.new("TextLabel");
	["_UIScale"] = Instance.new("UIScale");
	["_Ripple"] = Instance.new("Frame");
	["_UICorner8"] = Instance.new("UICorner");
	["_UIScale1"] = Instance.new("UIScale");
	["_Dropdown"] = Instance.new("Frame");
	["_TextLabel1"] = Instance.new("TextLabel");
	["_UIListLayout3"] = Instance.new("UIListLayout");
	["_UIPadding6"] = Instance.new("UIPadding");
	["_Frame"] = Instance.new("TextButton");
	["_UIPadding7"] = Instance.new("UIPadding");
	["_UICorner9"] = Instance.new("UICorner");
	["_AddCustomModule"] = Instance.new("Frame");
	["_UICorner10"] = Instance.new("UICorner");
	["_UIStroke2"] = Instance.new("UIStroke");
	["_UIGradient2"] = Instance.new("UIGradient");
	["_UIGradient3"] = Instance.new("UIGradient");
	["_UIScale2"] = Instance.new("UIScale");
	["_TextLabel2"] = Instance.new("TextLabel");
	["_TextBox1"] = Instance.new("TextBox");
	["_UICorner11"] = Instance.new("UICorner");
	["_UIPadding8"] = Instance.new("UIPadding");
	["_TextLabel3"] = Instance.new("TextLabel");
	["_Add"] = Instance.new("TextButton");
	["_UICorner12"] = Instance.new("UICorner");
	["_UIPadding9"] = Instance.new("UIPadding");
	["_UIStroke3"] = Instance.new("UIStroke");
	["_Cancel"] = Instance.new("TextButton");
	["_UICorner13"] = Instance.new("UICorner");
	["_UIPadding10"] = Instance.new("UIPadding");
	["_UIStroke4"] = Instance.new("UIStroke");
	["_themedColor1"] = Instance.new("StringValue");
	["_Menu"] = Instance.new("Frame");
	["_UICorner14"] = Instance.new("UICorner");
	["_UIStroke5"] = Instance.new("UIStroke");
	["_UIGradient4"] = Instance.new("UIGradient");
	["_HubCredits"] = Instance.new("TextLabel");
	["_HubDesc"] = Instance.new("TextLabel");
	["_HubName"] = Instance.new("TextLabel");
	["_CanvasGroup"] = Instance.new("CanvasGroup");
	["_UICorner15"] = Instance.new("UICorner");
	["_ImageLabel"] = Instance.new("ImageLabel");
	["_Opener"] = Instance.new("TextButton");
	["_TextLabel4"] = Instance.new("TextLabel");
	["_CloseArea"] = Instance.new("TextButton");
	["_Frame1"] = Instance.new("Frame");
	["_UICorner16"] = Instance.new("UICorner");
	["_themedColor2"] = Instance.new("StringValue");
	["_TextLabel5"] = Instance.new("TextLabel");
	["_UICorner17"] = Instance.new("UICorner");
	["_AllowForSpring"] = Instance.new("BindableEvent");
	["_themedColor3"] = Instance.new("StringValue");
	["_UIGradient5"] = Instance.new("UIGradient");
	["_Area"] = Instance.new("CanvasGroup");
	["_Area1"] = Instance.new("ScrollingFrame");
	["_TextLabel6"] = Instance.new("TextLabel");
	["_TextLabel7"] = Instance.new("TextLabel");
	["_UICorner18"] = Instance.new("UICorner");
	["_List"] = Instance.new("CanvasGroup");
	["_UICorner19"] = Instance.new("UICorner");
	["_ScrollingFrame1"] = Instance.new("ScrollingFrame");
	["_UIListLayout4"] = Instance.new("UIListLayout");
	["_UIPadding11"] = Instance.new("UIPadding");
	["_UIPadding12"] = Instance.new("UIPadding");
	["_UIStroke6"] = Instance.new("UIStroke");
	["_UIGradient6"] = Instance.new("UIGradient");
	["_AddCustomModule1"] = Instance.new("TextButton");
	["_UICorner20"] = Instance.new("UICorner");
	["_UIPadding13"] = Instance.new("UIPadding");
	["_UIStroke7"] = Instance.new("UIStroke");
	["_themedColor4"] = Instance.new("StringValue");
	["_themedColor5"] = Instance.new("StringValue");
	["_themedColor6"] = Instance.new("StringValue");
	["_UIScale3"] = Instance.new("UIScale");
	["_Stub"] = Instance.new("Frame");
	["_themedColor7"] = Instance.new("StringValue");
	["_Stub1"] = Instance.new("Frame");
	["_themedColor8"] = Instance.new("StringValue");
	["_Toggle"] = Instance.new("Frame");
	["_TextLabel8"] = Instance.new("TextLabel");
	["_UIListLayout5"] = Instance.new("UIListLayout");
	["_Frame2"] = Instance.new("Frame");
	["_Frame3"] = Instance.new("Frame");
	["_UICorner21"] = Instance.new("UICorner");
	["_Toggler"] = Instance.new("TextButton");
	["_UICorner22"] = Instance.new("UICorner");
	["_ImageLabel1"] = Instance.new("ImageLabel");
	["_UIPadding14"] = Instance.new("UIPadding");
	["_Modules"] = Instance.new("Folder");
	["_NotificationSample"] = Instance.new("Frame");
	["_UICorner23"] = Instance.new("UICorner");
	["_UIStroke8"] = Instance.new("UIStroke");
	["_UIGradient7"] = Instance.new("UIGradient");
	["_ImageLabel2"] = Instance.new("ImageLabel");
	["_TextLabel9"] = Instance.new("TextLabel");
	["_UITextSizeConstraint"] = Instance.new("UITextSizeConstraint");
	["_Close"] = Instance.new("ImageButton");
	["_UICorner24"] = Instance.new("UICorner");
	["_UIStroke9"] = Instance.new("UIStroke");
	["_UIScale4"] = Instance.new("UIScale");
	["_themedColor9"] = Instance.new("StringValue");
	["_Dialog"] = Instance.new("Frame");
	["_UICorner25"] = Instance.new("UICorner");
	["_UIGradient8"] = Instance.new("UIGradient");
	["_UIPadding15"] = Instance.new("UIPadding");
	["_UIStroke10"] = Instance.new("UIStroke");
	["_UIGradient9"] = Instance.new("UIGradient");
	["_DialogTitle"] = Instance.new("TextLabel");
	["_UIListLayout6"] = Instance.new("UIListLayout");
	["_DialogDesc"] = Instance.new("TextLabel");
	["_UITextSizeConstraint1"] = Instance.new("UITextSizeConstraint");
	["_Options"] = Instance.new("Frame");
	["_UIListLayout7"] = Instance.new("UIListLayout");
	["_OptionPlaceholder"] = Instance.new("TextButton");
	["_UIPadding16"] = Instance.new("UIPadding");
	["_UICorner26"] = Instance.new("UICorner");
	["_UIStroke11"] = Instance.new("UIStroke");
	["_UIGradient10"] = Instance.new("UIGradient");
	["_themedColor10"] = Instance.new("StringValue");
	["_OnSelect"] = Instance.new("BindableEvent");
	["_UIScale5"] = Instance.new("UIScale");
	["_themedColor11"] = Instance.new("StringValue");
	["_Range"] = Instance.new("Frame");
	["_TextLabel10"] = Instance.new("TextLabel");
	["_UIListLayout8"] = Instance.new("UIListLayout");
	["_UIPadding17"] = Instance.new("UIPadding");
	["_Frame4"] = Instance.new("Frame");
	["_UIPadding18"] = Instance.new("UIPadding");
	["_UICorner27"] = Instance.new("UICorner");
	["_Track"] = Instance.new("Frame");
	["_UICorner28"] = Instance.new("UICorner");
	["_Ball"] = Instance.new("TextButton");
	["_BallProgress"] = Instance.new("TextLabel");
	["_UIPadding19"] = Instance.new("UIPadding");
	["_themedColor12"] = Instance.new("StringValue");
	["_UICorner29"] = Instance.new("UICorner");
	["_UIPadding20"] = Instance.new("UIPadding");
	["_TrackProgress"] = Instance.new("TextLabel");
	["_themedColor13"] = Instance.new("StringValue");
	["_UISizeConstraint"] = Instance.new("UISizeConstraint");
	["_FloatingButtonSetting"] = Instance.new("Frame");
	["_ControlBarContainer"] = Instance.new("Frame");
	["_ControlBar"] = Instance.new("Frame");
	["_UIListLayout9"] = Instance.new("UIListLayout");
	["_Visibility"] = Instance.new("TextButton");
	["_UICorner30"] = Instance.new("UICorner");
	["_UIPadding21"] = Instance.new("UIPadding");
	["_Event"] = Instance.new("BindableEvent");
	["_themedColor14"] = Instance.new("StringValue");
	["_Lock1"] = Instance.new("TextButton");
	["_UICorner31"] = Instance.new("UICorner");
	["_UIPadding22"] = Instance.new("UIPadding");
	["_Event1"] = Instance.new("BindableEvent");
	["_themedColor15"] = Instance.new("StringValue");
	["_Exit"] = Instance.new("TextButton");
	["_UICorner32"] = Instance.new("UICorner");
	["_UIPadding23"] = Instance.new("UIPadding");
	["_UIAspectRatioConstraint"] = Instance.new("UIAspectRatioConstraint");
	["_themedColor16"] = Instance.new("StringValue");
	["_UIListLayout10"] = Instance.new("UIListLayout");
	["_Tip"] = Instance.new("TextLabel");
	["_UIStroke12"] = Instance.new("UIStroke");
	["_UIScale6"] = Instance.new("UIScale");
	["_FloatingButtons"] = Instance.new("Frame");
	["_FloatingButtons1"] = Instance.new("Frame");
	-- [QBH v2] Indicador dorado de la navegacion inferior y emblema de la cabecera.
	-- (la barra inferior reutiliza _List; sus propiedades se asignan en la Parte 2)
	["_NavIndicator"] = Instance.new("Frame");
	["_NavIndicatorCorner"] = Instance.new("UICorner");
	["_HubEmblem"] = Instance.new("ImageLabel");
}

-- Properties:


Converted["_QBH"].DisplayOrder = 3
Converted["_QBH"].IgnoreGuiInset = true
Converted["_QBH"].ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
Converted["_QBH"].ResetOnSpawn = false
Converted["_QBH"].ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Converted["_QBH"].Name = "QueenBeeH"
if QBH.Capabilities.ProtectGui then pcall(QBH.Capabilities.ProtectGui, Converted["_QBH"]) end
Converted["_QBH"].Parent = QBH_ResolveGuiParent()

Converted["_DropdownFrameSample"].AnchorPoint = Vector2.new(0.5, 0)
Converted["_DropdownFrameSample"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_DropdownFrameSample"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_DropdownFrameSample"].BorderSizePixel = 0
Converted["_DropdownFrameSample"].Size = UDim2.new(0, 108, 0, 239)
Converted["_DropdownFrameSample"].Visible = false
Converted["_DropdownFrameSample"].Name = "DropdownFrameSample"
Converted["_DropdownFrameSample"].Parent = Converted["_QBH"]

Converted["_UICorner1"].Parent = Converted["_DropdownFrameSample"]

Converted["_UIGradient"].Color = QBH.Palette.DarkSeq
Converted["_UIGradient"].Rotation = 68
Converted["_UIGradient"].Parent = Converted["_DropdownFrameSample"]

Converted["_UIStroke"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke"].Thickness = 1.5
Converted["_UIStroke"].Parent = Converted["_DropdownFrameSample"]

Converted["_UIGradient1"].Color = QBH.Palette.GoldMetal
Converted["_UIGradient1"].Rotation = -107
Converted["_UIGradient1"].Parent = Converted["_UIStroke"]

Converted["_ScrollingFrame"].AutomaticCanvasSize = Enum.AutomaticSize.XY
Converted["_ScrollingFrame"].CanvasSize = UDim2.new(0, 0, 0, 0)
Converted["_ScrollingFrame"].ScrollBarImageColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ScrollingFrame"].ScrollBarThickness = 0
Converted["_ScrollingFrame"].Active = true
Converted["_ScrollingFrame"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_ScrollingFrame"].BackgroundTransparency = 1
Converted["_ScrollingFrame"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ScrollingFrame"].BorderSizePixel = 0
Converted["_ScrollingFrame"].Size = UDim2.new(1, 0, 1, 0)
Converted["_ScrollingFrame"].Parent = Converted["_DropdownFrameSample"]

Converted["_UIListLayout"].Padding = UDim.new(0, 5)
Converted["_UIListLayout"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout"].Parent = Converted["_ScrollingFrame"]

Converted["_Sample"].Font = Enum.Font.Unknown
Converted["_Sample"].Text = "This can fit a lot of text, probably."
Converted["_Sample"].TextColor3 = QBH.Palette.Text
Converted["_Sample"].TextScaled = true
Converted["_Sample"].TextSize = 14
Converted["_Sample"].TextWrapped = true
Converted["_Sample"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_Sample"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Sample"].BorderSizePixel = 0
Converted["_Sample"].Size = UDim2.new(1, 0, 0, 35)
Converted["_Sample"].Visible = false
Converted["_Sample"].Name = "Sample"
Converted["_Sample"].Parent = Converted["_ScrollingFrame"]

Converted["_UIPadding1"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding1"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding1"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding1"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding1"].Parent = Converted["_Sample"]

Converted["_UICorner2"].Parent = Converted["_Sample"]

Converted["_UIPadding2"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding2"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding2"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding2"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding2"].Parent = Converted["_DropdownFrameSample"]

Converted["_themedColor"].Value = "backgroundColorCSQ"
Converted["_themedColor"].Name = "themedColor"
Converted["_themedColor"].Parent = Converted["_DropdownFrameSample"]

Converted["_ListButton"].Font = Enum.Font.Gotham
Converted["_ListButton"].Text = "Placeholder"
Converted["_ListButton"].TextColor3 = QBH.Palette.Text
Converted["_ListButton"].TextSize = 14
Converted["_ListButton"].TextWrapped = true
Converted["_ListButton"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_ListButton"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_ListButton"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ListButton"].BorderSizePixel = 0
Converted["_ListButton"].Position = UDim2.new(0.0450000018, 0, 0.112000003, 0)
Converted["_ListButton"].Size = UDim2.new(1, 0, 0, 50)
Converted["_ListButton"].Visible = false
Converted["_ListButton"].Name = "ListButton"
Converted["_ListButton"].Parent = Converted["_QBH"]

Converted["_UICorner3"].Parent = Converted["_ListButton"]

Converted["_Notifications"].AnchorPoint = Vector2.new(1, 0.5)
Converted["_Notifications"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Notifications"].BackgroundTransparency = 1
Converted["_Notifications"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Notifications"].BorderSizePixel = 0
Converted["_Notifications"].Position = UDim2.new(0.99000001, 0, 0.5, 0)
Converted["_Notifications"].Size = UDim2.new(0, 242, 1, 0)
Converted["_Notifications"].Name = "Notifications"
Converted["_Notifications"].Parent = Converted["_QBH"]

Converted["_UIListLayout1"].Padding = UDim.new(0, 10)
Converted["_UIListLayout1"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout1"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout1"].VerticalAlignment = Enum.VerticalAlignment.Bottom
Converted["_UIListLayout1"].Parent = Converted["_Notifications"]

Converted["_UIPadding3"].PaddingBottom = UDim.new(0, 10)
Converted["_UIPadding3"].PaddingLeft = UDim.new(0, 10)
Converted["_UIPadding3"].Parent = Converted["_Notifications"]

Converted["_Placeholder"].AnchorPoint = Vector2.new(0.5, 0)
Converted["_Placeholder"].BackgroundColor3 = QBH.Palette.Graphite2
Converted["_Placeholder"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Placeholder"].BorderSizePixel = 0
Converted["_Placeholder"].Position = UDim2.new(0.0450000018, 0, 0.112000003, 0)
Converted["_Placeholder"].Visible = false
Converted["_Placeholder"].Name = "Placeholder"
Converted["_Placeholder"].Parent = Converted["_Notifications"]

Converted["_UICorner4"].Parent = Converted["_Placeholder"]

Converted["_TextLabel"].Font = Enum.Font.Gotham
Converted["_TextLabel"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel"].TextScaled = true
Converted["_TextLabel"].TextSize = 14
Converted["_TextLabel"].TextWrapped = true
Converted["_TextLabel"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_TextLabel"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel"].BackgroundTransparency = 1
Converted["_TextLabel"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel"].BorderSizePixel = 0
Converted["_TextLabel"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_TextLabel"].Size = UDim2.new(0.899999976, 0, 0.800000012, 0)
Converted["_TextLabel"].Parent = Converted["_Placeholder"]

Converted["_TextBoxPlaceholder"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextBoxPlaceholder"].BackgroundTransparency = 1
Converted["_TextBoxPlaceholder"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextBoxPlaceholder"].BorderSizePixel = 0
Converted["_TextBoxPlaceholder"].Size = UDim2.new(1, 0, 0, 50)
Converted["_TextBoxPlaceholder"].Visible = false
Converted["_TextBoxPlaceholder"].Name = "TextBoxPlaceholder"
Converted["_TextBoxPlaceholder"].Parent = Converted["_QBH"]

Converted["_UIListLayout2"].Padding = UDim.new(0, 5)
Converted["_UIListLayout2"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout2"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout2"].Parent = Converted["_TextBoxPlaceholder"]

Converted["_TextButton"].Font = Enum.Font.Gotham
Converted["_TextButton"].TextColor3 = QBH.Palette.Text
Converted["_TextButton"].TextScaled = true
Converted["_TextButton"].TextSize = 14
Converted["_TextButton"].TextWrapped = true
Converted["_TextButton"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_TextButton"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextButton"].BorderSizePixel = 0
Converted["_TextButton"].Position = UDim2.new(0.292333364, 0, 1.67999995, 0)
Converted["_TextButton"].Size = UDim2.new(0, 50, 0, 50)
Converted["_TextButton"].Parent = Converted["_TextBoxPlaceholder"]

Converted["_UICorner5"].Parent = Converted["_TextButton"]

Converted["_UIPadding4"].PaddingBottom = UDim.new(0, 5)
Converted["_UIPadding4"].PaddingLeft = UDim.new(0, 5)
Converted["_UIPadding4"].PaddingRight = UDim.new(0, 5)
Converted["_UIPadding4"].PaddingTop = UDim.new(0, 5)
Converted["_UIPadding4"].Parent = Converted["_TextButton"]

Converted["_TextBox"].Font = Enum.Font.Gotham
Converted["_TextBox"].PlaceholderText = "Placeholder"
Converted["_TextBox"].Text = ""
Converted["_TextBox"].TextColor3 = QBH.Palette.Text
Converted["_TextBox"].TextSize = 14
Converted["_TextBox"].TextWrapped = true
Converted["_TextBox"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_TextBox"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextBox"].BorderSizePixel = 0
Converted["_TextBox"].Size = UDim2.new(0.800000012, 0, 0, 50)
Converted["_TextBox"].Parent = Converted["_TextBoxPlaceholder"]

Converted["_UICorner6"].Parent = Converted["_TextBox"]

Converted["_FloatingButton"].Font = Enum.Font.Unknown
Converted["_FloatingButton"].Text = "Floating action"
Converted["_FloatingButton"].TextColor3 = QBH.Palette.Text
Converted["_FloatingButton"].TextScaled = true
Converted["_FloatingButton"].TextSize = 14
Converted["_FloatingButton"].TextWrapped = true
Converted["_FloatingButton"].AutoButtonColor = false
Converted["_FloatingButton"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_FloatingButton"].BackgroundColor3 = QBH.Palette.Graphite2
Converted["_FloatingButton"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_FloatingButton"].BorderSizePixel = 0
Converted["_FloatingButton"].ClipsDescendants = true
Converted["_FloatingButton"].Position = UDim2.new(0, 125, 0, 40)
Converted["_FloatingButton"].Size = UDim2.new(0, 50, 0, 100)
Converted["_FloatingButton"].Visible = false
Converted["_FloatingButton"].Name = "FloatingButton"
Converted["_FloatingButton"].Parent = Converted["_QBH"]

Converted["_UIPadding5"].PaddingBottom = UDim.new(0, 5)
Converted["_UIPadding5"].PaddingLeft = UDim.new(0, 5)
Converted["_UIPadding5"].PaddingRight = UDim.new(0, 5)
Converted["_UIPadding5"].PaddingTop = UDim.new(0, 5)
Converted["_UIPadding5"].Parent = Converted["_FloatingButton"]

Converted["_UICorner7"].Parent = Converted["_FloatingButton"]

Converted["_UIStroke1"].ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Converted["_UIStroke1"].Color = QBH.Palette.Gold
Converted["_UIStroke1"].Parent = Converted["_FloatingButton"]

Converted["_Lock"].Font = Enum.Font.Gotham
Converted["_Lock"].Text = "\u{1F512}"
Converted["_Lock"].TextColor3 = QBH.Palette.Text
Converted["_Lock"].TextScaled = true
Converted["_Lock"].TextSize = 14
Converted["_Lock"].TextWrapped = true
Converted["_Lock"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Lock"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Lock"].BackgroundTransparency = 1
Converted["_Lock"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Lock"].BorderSizePixel = 0
Converted["_Lock"].Position = UDim2.new(1, -10, 1, -10)
Converted["_Lock"].Size = UDim2.new(0, 20, 0, 20)
Converted["_Lock"].ZIndex = 999999999
Converted["_Lock"].Name = "Lock"
Converted["_Lock"].Parent = Converted["_FloatingButton"]

Converted["_UIScale"].Scale = 1.0000000116860974e-07
Converted["_UIScale"].Parent = Converted["_Lock"]

Converted["_Ripple"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Ripple"].BackgroundColor3 = QBH.Palette.GoldPale
Converted["_Ripple"].BackgroundTransparency = 1
Converted["_Ripple"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Ripple"].BorderSizePixel = 0
Converted["_Ripple"].Size = UDim2.new(0, 100, 0, 100)
Converted["_Ripple"].Name = "Ripple"
Converted["_Ripple"].Parent = Converted["_FloatingButton"]

Converted["_UICorner8"].CornerRadius = UDim.new(1, 0)
Converted["_UICorner8"].Parent = Converted["_Ripple"]

Converted["_UIScale1"].Parent = Converted["_FloatingButton"]

Converted["_Dropdown"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Dropdown"].BackgroundTransparency = 1
Converted["_Dropdown"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Dropdown"].BorderSizePixel = 0
Converted["_Dropdown"].Size = UDim2.new(1, 0, 0, 35)
Converted["_Dropdown"].Visible = false
Converted["_Dropdown"].Name = "Dropdown"
Converted["_Dropdown"].Parent = Converted["_QBH"]

Converted["_TextLabel1"].Font = Enum.Font.Unknown
Converted["_TextLabel1"].Text = "Dropdown"
Converted["_TextLabel1"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel1"].TextScaled = true
Converted["_TextLabel1"].TextSize = 14
Converted["_TextLabel1"].TextWrapped = true
Converted["_TextLabel1"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_TextLabel1"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel1"].BackgroundTransparency = 1
Converted["_TextLabel1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel1"].BorderSizePixel = 0
Converted["_TextLabel1"].Size = UDim2.new(0.699999988, 0, 1, 0)
Converted["_TextLabel1"].Parent = Converted["_Dropdown"]

Converted["_UIListLayout3"].Padding = UDim.new(0, 15)
Converted["_UIListLayout3"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout3"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout3"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout3"].Parent = Converted["_Dropdown"]

Converted["_UIPadding6"].PaddingLeft = UDim.new(0.0700000003, 0)
Converted["_UIPadding6"].PaddingRight = UDim.new(0.0700000003, 0)
Converted["_UIPadding6"].Parent = Converted["_Dropdown"]

Converted["_Frame"].Font = Enum.Font.Gotham
Converted["_Frame"].Text = "Select..."
Converted["_Frame"].TextColor3 = QBH.Palette.Text
Converted["_Frame"].TextScaled = true
Converted["_Frame"].TextWrapped = true
Converted["_Frame"].Active = false
Converted["_Frame"].BackgroundColor3 = QBH.Palette.Graphite2
Converted["_Frame"].BackgroundTransparency = -0.03999999910593033
Converted["_Frame"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Frame"].BorderSizePixel = 0
Converted["_Frame"].Selectable = false
Converted["_Frame"].Size = UDim2.new(0.400000006, 0, 1, 0)
Converted["_Frame"].Name = "Frame"
Converted["_Frame"].Parent = Converted["_Dropdown"]

Converted["_UIPadding7"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding7"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding7"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding7"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding7"].Parent = Converted["_Frame"]

Converted["_UICorner9"].Parent = Converted["_Frame"]

Converted["_AddCustomModule"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_AddCustomModule"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_AddCustomModule"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_AddCustomModule"].BorderSizePixel = 0
Converted["_AddCustomModule"].ClipsDescendants = true
Converted["_AddCustomModule"].Position = UDim2.new(0.5, 0, -0.5, 0)
Converted["_AddCustomModule"].Size = UDim2.new(0, 440, 0, 268)
Converted["_AddCustomModule"].ZIndex = 3
Converted["_AddCustomModule"].Name = "AddCustomModule"
Converted["_AddCustomModule"].Parent = Converted["_QBH"]

Converted["_UICorner10"].CornerRadius = UDim.new(0, 14)
Converted["_UICorner10"].Parent = Converted["_AddCustomModule"]

Converted["_UIStroke2"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke2"].Thickness = 1.5
Converted["_UIStroke2"].Parent = Converted["_AddCustomModule"]

Converted["_UIGradient2"].Color = QBH.Palette.GoldMetal
Converted["_UIGradient2"].Rotation = 62
Converted["_UIGradient2"].Parent = Converted["_UIStroke2"]

Converted["_UIGradient3"].Color = QBH.Palette.DarkSeq
Converted["_UIGradient3"].Rotation = 68
Converted["_UIGradient3"].Parent = Converted["_AddCustomModule"]

Converted["_UIScale2"].Parent = Converted["_AddCustomModule"]

Converted["_TextLabel2"].Font = Enum.Font.Gotham
Converted["_TextLabel2"].Text = "Add GitHub module"
Converted["_TextLabel2"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel2"].TextScaled = true
Converted["_TextLabel2"].TextSize = 14
Converted["_TextLabel2"].TextWrapped = true
Converted["_TextLabel2"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel2"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel2"].BackgroundTransparency = 1
Converted["_TextLabel2"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel2"].BorderSizePixel = 0
Converted["_TextLabel2"].Position = UDim2.new(0.352256238, 0, 0.133915231, 0)
Converted["_TextLabel2"].Size = UDim2.new(0.619047642, 0, 0.125920027, 0)
Converted["_TextLabel2"].Parent = Converted["_AddCustomModule"]

Converted["_TextBox1"].ClearTextOnFocus = false
Converted["_TextBox1"].Font = Enum.Font.Gotham
Converted["_TextBox1"].PlaceholderText = "github.com/user/repo  |  raw URL  |  .lua file  |  ...@commit"
Converted["_TextBox1"].Text = ""
Converted["_TextBox1"].TextColor3 = QBH.Palette.Text
Converted["_TextBox1"].TextScaled = true
Converted["_TextBox1"].TextSize = 14
Converted["_TextBox1"].TextWrapped = true
Converted["_TextBox1"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextBox1"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_TextBox1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextBox1"].BorderSizePixel = 0
Converted["_TextBox1"].Position = UDim2.new(0.499648541, 0, 0.500059664, 0)
Converted["_TextBox1"].Size = UDim2.new(0.804988742, 0, 0.544776142, 0)
Converted["_TextBox1"].Parent = Converted["_AddCustomModule"]

Converted["_UICorner11"].Parent = Converted["_TextBox1"]

Converted["_UIPadding8"].PaddingBottom = UDim.new(0, 10)
Converted["_UIPadding8"].PaddingLeft = UDim.new(0, 10)
Converted["_UIPadding8"].PaddingRight = UDim.new(0, 10)
Converted["_UIPadding8"].PaddingTop = UDim.new(0, 10)
Converted["_UIPadding8"].Parent = Converted["_TextBox1"]

Converted["_TextLabel3"].Font = Enum.Font.GothamBold
Converted["_TextLabel3"].Text = "INSPECT THE CODE. ONLY AUTHORIZE WHAT YOU TRUST!"
Converted["_TextLabel3"].TextColor3 = QBH.Palette.Danger
Converted["_TextLabel3"].TextScaled = true
Converted["_TextLabel3"].TextSize = 14
Converted["_TextLabel3"].TextWrapped = true
Converted["_TextLabel3"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel3"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel3"].BackgroundTransparency = 1
Converted["_TextLabel3"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel3"].BorderSizePixel = 0
Converted["_TextLabel3"].Position = UDim2.new(0.499648541, 0, 0.833542168, 0)
Converted["_TextLabel3"].Size = UDim2.new(0.619047642, 0, 0.0550245307, 0)
Converted["_TextLabel3"].Parent = Converted["_AddCustomModule"]

Converted["_Add"].Font = Enum.Font.Gotham
Converted["_Add"].Text = "Add"
Converted["_Add"].TextColor3 = QBH.Palette.Text
Converted["_Add"].TextScaled = true
Converted["_Add"].TextSize = 14
Converted["_Add"].TextWrapped = true
Converted["_Add"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Add"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_Add"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Add"].BorderSizePixel = 0
Converted["_Add"].Position = UDim2.new(0.108492024, 0, 0.927298486, 0)
Converted["_Add"].Size = UDim2.new(0.163265288, 0, 0.0858208984, 0)
Converted["_Add"].Name = "Add"
Converted["_Add"].Parent = Converted["_AddCustomModule"]

Converted["_UICorner12"].Parent = Converted["_Add"]

Converted["_UIPadding9"].PaddingBottom = UDim.new(0, 5)
Converted["_UIPadding9"].PaddingLeft = UDim.new(0, 5)
Converted["_UIPadding9"].PaddingRight = UDim.new(0, 5)
Converted["_UIPadding9"].PaddingTop = UDim.new(0, 5)
Converted["_UIPadding9"].Parent = Converted["_Add"]

Converted["_UIStroke3"].ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Converted["_UIStroke3"].Color = QBH.Palette.Gold
Converted["_UIStroke3"].Parent = Converted["_Add"]

Converted["_Cancel"].Font = Enum.Font.Gotham
Converted["_Cancel"].Text = "Cancel"
Converted["_Cancel"].TextColor3 = QBH.Palette.Danger
Converted["_Cancel"].TextScaled = true
Converted["_Cancel"].TextSize = 14
Converted["_Cancel"].TextWrapped = true
Converted["_Cancel"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Cancel"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_Cancel"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Cancel"].BorderSizePixel = 0
Converted["_Cancel"].Position = UDim2.new(0.899875283, 0, 0.931029797, 0)
Converted["_Cancel"].Size = UDim2.new(0.163265288, 0, 0.0858208984, 0)
Converted["_Cancel"].Name = "Cancel"
Converted["_Cancel"].Parent = Converted["_AddCustomModule"]

Converted["_UICorner13"].Parent = Converted["_Cancel"]

Converted["_UIPadding10"].PaddingBottom = UDim.new(0, 5)
Converted["_UIPadding10"].PaddingLeft = UDim.new(0, 5)
Converted["_UIPadding10"].PaddingRight = UDim.new(0, 5)
Converted["_UIPadding10"].PaddingTop = UDim.new(0, 5)
Converted["_UIPadding10"].Parent = Converted["_Cancel"]

Converted["_UIStroke4"].ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Converted["_UIStroke4"].Color = QBH.Palette.Danger
Converted["_UIStroke4"].Parent = Converted["_Cancel"]

Converted["_themedColor1"].Value = "backgroundColorCSQ"
Converted["_themedColor1"].Name = "themedColor"
Converted["_themedColor1"].Parent = Converted["_AddCustomModule"]

Converted["_Menu"].AnchorPoint = Vector2.new(0.5, 0)
Converted["_Menu"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Menu"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Menu"].BorderSizePixel = 0
Converted["_Menu"].Position = UDim2.new(0.5, 0, 0.0500000007, 0)
Converted["_Menu"].Size = UDim2.new(0, 441, 0, 268)
Converted["_Menu"].Name = "Menu"
Converted["_Menu"].Parent = Converted["_QBH"]

Converted["_UICorner14"].CornerRadius = UDim.new(0, 16)
Converted["_UICorner14"].Parent = Converted["_Menu"]

Converted["_UIStroke5"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke5"].Thickness = 1.5
Converted["_UIStroke5"].Parent = Converted["_Menu"]

Converted["_UIGradient4"].Color = QBH.Palette.GoldMetal
Converted["_UIGradient4"].Rotation = 180
Converted["_UIGradient4"].Parent = Converted["_UIStroke5"]

Converted["_HubCredits"].Font = Enum.Font.GothamBold
Converted["_HubCredits"].Text = "QueenBee H " .. QBH.Version
Converted["_HubCredits"].TextColor3 = QBH.Palette.Text
Converted["_HubCredits"].TextScaled = true
Converted["_HubCredits"].TextSize = 14
Converted["_HubCredits"].TextTransparency = 0.699999988079071
Converted["_HubCredits"].TextWrapped = true
Converted["_HubCredits"].TextXAlignment = Enum.TextXAlignment.Right
Converted["_HubCredits"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_HubCredits"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_HubCredits"].BackgroundTransparency = 1
Converted["_HubCredits"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_HubCredits"].BorderSizePixel = 0
Converted["_HubCredits"].Position = UDim2.new(0.785926819, 0, 0.160157606, 0)
Converted["_HubCredits"].Size = UDim2.new(0.316320807, 0, 0.0585099049, 0)
Converted["_HubCredits"].Visible = false
Converted["_HubCredits"].Name = "HubCredits"
Converted["_HubCredits"].Parent = Converted["_Menu"]

Converted["_HubDesc"].Font = Enum.Font.GothamBold
Converted["_HubDesc"].Text = "hive of modules"
Converted["_HubDesc"].TextColor3 = QBH.Palette.TextDim
Converted["_HubDesc"].TextSize = 14
Converted["_HubDesc"].TextWrapped = true
Converted["_HubDesc"].TextXAlignment = Enum.TextXAlignment.Right
Converted["_HubDesc"].AnchorPoint = Vector2.new(1, 0.5)
Converted["_HubDesc"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_HubDesc"].BackgroundTransparency = 1
Converted["_HubDesc"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_HubDesc"].BorderSizePixel = 0
Converted["_HubDesc"].Position = UDim2.new(1, -16, 0, 26)
Converted["_HubDesc"].Size = UDim2.new(0, 150, 0, 18)
Converted["_HubDesc"].Name = "HubDesc"
Converted["_HubDesc"].Parent = Converted["_Menu"]

Converted["_HubName"].Font = Enum.Font.GothamBold
Converted["_HubName"].RichText = true
Converted["_HubName"].Text = "QueenBee H"
Converted["_HubName"].TextColor3 = QBH.Palette.Gold
Converted["_HubName"].TextScaled = true
Converted["_HubName"].TextSize = 14
Converted["_HubName"].TextWrapped = true
Converted["_HubName"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_HubName"].AnchorPoint = Vector2.new(0, 0.5)
Converted["_HubName"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_HubName"].BackgroundTransparency = 1
Converted["_HubName"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_HubName"].BorderSizePixel = 0
Converted["_HubName"].Position = UDim2.new(0, 52, 0, 26)
Converted["_HubName"].Size = UDim2.new(0, 170, 0, 24)
Converted["_HubName"].Name = "HubName"
Converted["_HubName"].Parent = Converted["_Menu"]

-- [QBH v2] Emblema propio de QueenBee H junto al nombre
Converted["_HubEmblem"].Image = "rbxassetid://120289177919979"
Converted["_HubEmblem"].BackgroundTransparency = 1
Converted["_HubEmblem"].BorderSizePixel = 0
Converted["_HubEmblem"].AnchorPoint = Vector2.new(0, 0.5)
Converted["_HubEmblem"].Position = UDim2.new(0, 14, 0, 26)
Converted["_HubEmblem"].Size = UDim2.new(0, 30, 0, 30)
Converted["_HubEmblem"].ScaleType = Enum.ScaleType.Fit
Converted["_HubEmblem"].Name = "HubEmblem"
Converted["_HubEmblem"].Parent = Converted["_Menu"]

Converted["_CanvasGroup"].GroupTransparency = 1
Converted["_CanvasGroup"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_CanvasGroup"].BackgroundColor3 = QBH.Palette.Black
Converted["_CanvasGroup"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_CanvasGroup"].BorderSizePixel = 0
Converted["_CanvasGroup"].Interactable = false
Converted["_CanvasGroup"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_CanvasGroup"].Size = UDim2.new(1, 0, 1, 0)
Converted["_CanvasGroup"].Visible = false
Converted["_CanvasGroup"].ZIndex = 999999998
Converted["_CanvasGroup"].Parent = Converted["_Menu"]

Converted["_UICorner15"].CornerRadius = UDim.new(0, 16)
Converted["_UICorner15"].Parent = Converted["_CanvasGroup"]

Converted["_ImageLabel"].Image = "rbxassetid://120289177919979"
Converted["_ImageLabel"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_ImageLabel"].BackgroundTransparency = 1
Converted["_ImageLabel"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ImageLabel"].BorderSizePixel = 0
Converted["_ImageLabel"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_ImageLabel"].ScaleType = Enum.ScaleType.Fit
Converted["_ImageLabel"].Size = UDim2.fromScale(1, 1)
Converted["_ImageLabel"].Visible = false
Converted["_ImageLabel"].ZIndex = 3
Converted["_ImageLabel"].Parent = Converted["_CanvasGroup"]

Converted["_Opener"].Font = Enum.Font.SourceSans
Converted["_Opener"].Text = ""
Converted["_Opener"].TextColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Opener"].TextSize = 14
Converted["_Opener"].AutoButtonColor = false
Converted["_Opener"].BackgroundColor3 = QBH.Palette.Black
Converted["_Opener"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Opener"].BorderSizePixel = 0
Converted["_Opener"].Size = UDim2.new(1, 0, 1, 0)
Converted["_Opener"].Name = "Opener"
Converted["_Opener"].Parent = Converted["_CanvasGroup"]

Converted["_TextLabel4"].Font = Enum.Font.GothamBold
Converted["_TextLabel4"].Text = "QueenBee H"
Converted["_TextLabel4"].TextColor3 = QBH.Palette.Gold
Converted["_TextLabel4"].TextScaled = true
Converted["_TextLabel4"].TextSize = 14
Converted["_TextLabel4"].TextWrapped = true
Converted["_TextLabel4"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel4"].BackgroundTransparency = 1
Converted["_TextLabel4"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel4"].BorderSizePixel = 0
Converted["_TextLabel4"].Position = UDim2.new(0.204081595, 0, 0.447761208, 0)
Converted["_TextLabel4"].Size = UDim2.new(0, 260, 0, 27)
Converted["_TextLabel4"].ZIndex = 3
Converted["_TextLabel4"].Parent = Converted["_CanvasGroup"]

Converted["_CloseArea"].Text = ""
Converted["_CloseArea"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_CloseArea"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_CloseArea"].BackgroundTransparency = 1
Converted["_CloseArea"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_CloseArea"].BorderSizePixel = 0
Converted["_CloseArea"].Position = UDim2.new(0.5, 0, 0.00295135868, 0)
Converted["_CloseArea"].Size = UDim2.new(0.326999992, 0, 0.184, 0)
Converted["_CloseArea"].Name = "CloseArea"
Converted["_CloseArea"].Parent = Converted["_Menu"]

Converted["_Frame1"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Frame1"].BackgroundColor3 = QBH.Palette.Gold
Converted["_Frame1"].BackgroundTransparency = 0.6499999761581421
Converted["_Frame1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Frame1"].BorderSizePixel = 0
Converted["_Frame1"].Position = UDim2.new(0.5, 0, 0.699999988, 0)
Converted["_Frame1"].Size = UDim2.new(0.699999988, 0, 0.100000001, 0)
Converted["_Frame1"].Parent = Converted["_CloseArea"]

Converted["_UICorner16"].CornerRadius = UDim.new(0, 9999)
Converted["_UICorner16"].Parent = Converted["_Frame1"]

Converted["_themedColor2"].Value = "accentColor"
Converted["_themedColor2"].Name = "themedColor"
Converted["_themedColor2"].Parent = Converted["_Frame1"]

Converted["_TextLabel5"].Font = Enum.Font.Gotham
Converted["_TextLabel5"].Text = "Tap here to minimize."
Converted["_TextLabel5"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel5"].TextSize = 15
Converted["_TextLabel5"].TextWrapped = true
Converted["_TextLabel5"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel5"].BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel5"].BackgroundTransparency = 0.4000000059604645
Converted["_TextLabel5"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel5"].BorderSizePixel = 0
Converted["_TextLabel5"].Position = UDim2.new(0.5, 0, 0.680000007, 0)
Converted["_TextLabel5"].Size = UDim2.new(1.39999998, 0, 0.740999997, 0)
Converted["_TextLabel5"].Parent = Converted["_CloseArea"]

Converted["_UICorner17"].Parent = Converted["_TextLabel5"]

Converted["_AllowForSpring"].Name = "AllowForSpring"
Converted["_AllowForSpring"].Parent = Converted["_CloseArea"]

Converted["_themedColor3"].Value = "backgroundColorCSQ"
Converted["_themedColor3"].Name = "themedColor"
Converted["_themedColor3"].Parent = Converted["_Menu"]

Converted["_UIGradient5"].Color = QBH.Palette.DarkSeq
Converted["_UIGradient5"].Offset = Vector2.new(0, 0.5)
Converted["_UIGradient5"].Rotation = 68
Converted["_UIGradient5"].Parent = Converted["_Menu"]

Converted["_Area"].AnchorPoint = Vector2.new(0.5, 0)
Converted["_Area"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Area"].BackgroundTransparency = 1
Converted["_Area"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Area"].BorderSizePixel = 0
Converted["_Area"].Position = UDim2.new(0.5, 0, 0, 52)
Converted["_Area"].Size = UDim2.new(1, -16, 1, -112)
Converted["_Area"].Name = "Area"
Converted["_Area"].Parent = Converted["_Menu"]

Converted["_Area1"].AutomaticCanvasSize = Enum.AutomaticSize.Y
Converted["_Area1"].CanvasSize = UDim2.new(0, 0, 0, 0)
Converted["_Area1"].ScrollBarThickness = 0
Converted["_Area1"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Area1"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Area1"].BackgroundTransparency = 1
Converted["_Area1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Area1"].BorderSizePixel = 0
Converted["_Area1"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_Area1"].Selectable = false
Converted["_Area1"].Size = UDim2.new(1, 0, 1, 0)
Converted["_Area1"].Name = "Area"
Converted["_Area1"].Parent = Converted["_Area"]

Converted["_TextLabel6"].Font = Enum.Font.GothamBold
Converted["_TextLabel6"].Text = "Select a module below"
Converted["_TextLabel6"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel6"].TextSize = 14
Converted["_TextLabel6"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel6"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel6"].BackgroundTransparency = 1
Converted["_TextLabel6"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel6"].BorderSizePixel = 0
Converted["_TextLabel6"].Position = UDim2.new(0.4923051, 0, 0.46438089, 0)
Converted["_TextLabel6"].Size = UDim2.new(0, 200, 0, 50)
Converted["_TextLabel6"].Parent = Converted["_Area1"]

Converted["_TextLabel7"].Font = Enum.Font.GothamBold
Converted["_TextLabel7"].Text = "QueenBee H"
Converted["_TextLabel7"].TextColor3 = QBH.Palette.Gold
Converted["_TextLabel7"].TextScaled = true
Converted["_TextLabel7"].TextSize = 14
Converted["_TextLabel7"].TextWrapped = true
Converted["_TextLabel7"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel7"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel7"].BackgroundTransparency = 1
Converted["_TextLabel7"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel7"].BorderSizePixel = 0
Converted["_TextLabel7"].Position = UDim2.new(0.491272807, 0, 0.363785654, 0)
Converted["_TextLabel7"].Size = UDim2.new(0, 135, 0, 33)
Converted["_TextLabel7"].Parent = Converted["_Area1"]

Converted["_UICorner18"].Parent = Converted["_Area"]

Converted["_List"].AnchorPoint = Vector2.new(0.5, 1)
Converted["_List"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_List"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_List"].BorderSizePixel = 0
Converted["_List"].Position = UDim2.new(0.5, 0, 1, -8)
Converted["_List"].Size = UDim2.new(1, -16, 0, 46)
Converted["_List"].Name = "List"
Converted["_List"].Parent = Converted["_Menu"]

Converted["_UICorner19"].CornerRadius = UDim.new(0, 12)
Converted["_UICorner19"].Parent = Converted["_List"]

Converted["_ScrollingFrame1"].AutomaticCanvasSize = Enum.AutomaticSize.X
Converted["_ScrollingFrame1"].CanvasSize = UDim2.new(0, 0, 0, 0)
Converted["_ScrollingFrame1"].ScrollingDirection = Enum.ScrollingDirection.X
Converted["_ScrollingFrame1"].ScrollBarThickness = 0
Converted["_ScrollingFrame1"].ScrollBarImageColor3 = QBH.Palette.Gold
Converted["_ScrollingFrame1"].Active = true
Converted["_ScrollingFrame1"].AnchorPoint = Vector2.new(0, 0.5)
Converted["_ScrollingFrame1"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_ScrollingFrame1"].BackgroundTransparency = 1
Converted["_ScrollingFrame1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ScrollingFrame1"].BorderSizePixel = 0
Converted["_ScrollingFrame1"].Position = UDim2.new(0, 0, 0.5, 0)
Converted["_ScrollingFrame1"].Size = UDim2.new(1, -44, 1, 0)
Converted["_ScrollingFrame1"].Parent = Converted["_List"]

Converted["_UIListLayout4"].Padding = UDim.new(0, 6)
Converted["_UIListLayout4"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout4"].HorizontalAlignment = Enum.HorizontalAlignment.Left
Converted["_UIListLayout4"].VerticalAlignment = Enum.VerticalAlignment.Center
Converted["_UIListLayout4"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout4"].Parent = Converted["_ScrollingFrame1"]

Converted["_UIPadding11"].PaddingLeft = UDim.new(0, 4)
Converted["_UIPadding11"].Parent = Converted["_ScrollingFrame1"]

Converted["_UIPadding12"].PaddingBottom = UDim.new(0, 4)
Converted["_UIPadding12"].PaddingLeft = UDim.new(0, 6)
Converted["_UIPadding12"].PaddingRight = UDim.new(0, 6)
Converted["_UIPadding12"].PaddingTop = UDim.new(0, 4)
Converted["_UIPadding12"].Parent = Converted["_List"]

Converted["_UIStroke6"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke6"].Thickness = 1
Converted["_UIStroke6"].Parent = Converted["_List"]

Converted["_UIGradient6"].Color = QBH.Palette.GoldMetal
Converted["_UIGradient6"].Rotation = -44
Converted["_UIGradient6"].Parent = Converted["_UIStroke6"]

Converted["_AddCustomModule1"].Font = Enum.Font.Gotham
Converted["_AddCustomModule1"].Text = "+"
Converted["_AddCustomModule1"].TextColor3 = QBH.Palette.Gold
Converted["_AddCustomModule1"].TextScaled = true
Converted["_AddCustomModule1"].TextSize = 14
Converted["_AddCustomModule1"].TextWrapped = true
Converted["_AddCustomModule1"].AnchorPoint = Vector2.new(1, 0.5)
Converted["_AddCustomModule1"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_AddCustomModule1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_AddCustomModule1"].BorderSizePixel = 0
Converted["_AddCustomModule1"].Position = UDim2.new(1, -4, 0.5, 0)
Converted["_AddCustomModule1"].Size = UDim2.new(0, 36, 0, 36)
Converted["_AddCustomModule1"].Visible = false
Converted["_AddCustomModule1"].Name = "AddCustomModule"
Converted["_AddCustomModule1"].Parent = Converted["_List"]

Converted["_UICorner20"].Parent = Converted["_AddCustomModule1"]

Converted["_UIPadding13"].PaddingLeft = UDim.new(0, 1)
Converted["_UIPadding13"].Parent = Converted["_AddCustomModule1"]

Converted["_UIStroke7"].ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Converted["_UIStroke7"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke7"].Parent = Converted["_AddCustomModule1"]

Converted["_themedColor4"].Value = "secondaryColor"
Converted["_themedColor4"].Name = "themedColor"
Converted["_themedColor4"].Parent = Converted["_UIStroke7"]

Converted["_themedColor5"].Value = "primaryColor"
Converted["_themedColor5"].Name = "themedColor"
Converted["_themedColor5"].Parent = Converted["_AddCustomModule1"]

Converted["_themedColor6"].Value = "primaryColor"
Converted["_themedColor6"].Name = "themedColor"
Converted["_themedColor6"].Parent = Converted["_List"]

-- [QBH v2] Indicador dorado de la pestana activa (la Parte 7 lo mueve bajo la pestana seleccionada)
Converted["_NavIndicator"].BackgroundColor3 = QBH.Palette.Gold
Converted["_NavIndicator"].BorderSizePixel = 0
Converted["_NavIndicator"].AnchorPoint = Vector2.new(0, 1)
Converted["_NavIndicator"].Position = UDim2.new(0, 6, 1, -2)
Converted["_NavIndicator"].Size = UDim2.new(0, 0, 0, 2)
Converted["_NavIndicator"].ZIndex = 5
Converted["_NavIndicator"].Visible = false
Converted["_NavIndicator"].Name = "NavIndicator"
Converted["_NavIndicator"].Parent = Converted["_List"]

Converted["_NavIndicatorCorner"].CornerRadius = UDim.new(1, 0)
Converted["_NavIndicatorCorner"].Parent = Converted["_NavIndicator"]

Converted["_UIScale3"].Parent = Converted["_Menu"]

Converted["_Stub"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_Stub"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Stub"].BorderSizePixel = 0
Converted["_Stub"].Position = UDim2.new(0, 0, 0.214000002, 0)
Converted["_Stub"].Size = UDim2.new(0.0340136066, 0, 0.055970151, 0)
Converted["_Stub"].ZIndex = -9999
Converted["_Stub"].Visible = false
Converted["_Stub"].Name = "Stub"
Converted["_Stub"].Parent = Converted["_Menu"]

Converted["_themedColor7"].Value = "primaryColor"
Converted["_themedColor7"].Name = "themedColor"
Converted["_themedColor7"].Parent = Converted["_Stub"]

Converted["_Stub1"].AnchorPoint = Vector2.new(1, 1)
Converted["_Stub1"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_Stub1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Stub1"].BorderSizePixel = 0
Converted["_Stub1"].Position = UDim2.new(0.315192729, 0, 1, 0)
Converted["_Stub1"].Size = UDim2.new(0.0453514755, 0, 0.074626863, 0)
Converted["_Stub1"].ZIndex = -9999
Converted["_Stub1"].Visible = false
Converted["_Stub1"].Name = "Stub"
Converted["_Stub1"].Parent = Converted["_Menu"]

Converted["_themedColor8"].Value = "primaryColor"
Converted["_themedColor8"].Name = "themedColor"
Converted["_themedColor8"].Parent = Converted["_Stub1"]

Converted["_Toggle"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Toggle"].BackgroundTransparency = 1
Converted["_Toggle"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Toggle"].BorderSizePixel = 0
Converted["_Toggle"].Size = UDim2.new(1, 0, 0, 35)
Converted["_Toggle"].Visible = false
Converted["_Toggle"].Name = "Toggle"
Converted["_Toggle"].Parent = Converted["_QBH"]

Converted["_TextLabel8"].Font = Enum.Font.Unknown
Converted["_TextLabel8"].Text = "Toggle"
Converted["_TextLabel8"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel8"].TextScaled = true
Converted["_TextLabel8"].TextSize = 14
Converted["_TextLabel8"].TextWrapped = true
Converted["_TextLabel8"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_TextLabel8"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel8"].BackgroundTransparency = 1
Converted["_TextLabel8"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel8"].BorderSizePixel = 0
Converted["_TextLabel8"].Size = UDim2.new(0.699999988, 0, 0, 25)
Converted["_TextLabel8"].Parent = Converted["_Toggle"]

Converted["_UIListLayout5"].Padding = UDim.new(0, 25)
Converted["_UIListLayout5"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout5"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout5"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout5"].VerticalAlignment = Enum.VerticalAlignment.Center
Converted["_UIListLayout5"].Parent = Converted["_Toggle"]

Converted["_Frame2"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Frame2"].BackgroundTransparency = 1
Converted["_Frame2"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Frame2"].BorderSizePixel = 0
Converted["_Frame2"].Size = UDim2.new(0.200000003, 0, 1, 0)
Converted["_Frame2"].Parent = Converted["_Toggle"]

Converted["_Frame3"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Frame3"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_Frame3"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Frame3"].BorderSizePixel = 0
Converted["_Frame3"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_Frame3"].Size = UDim2.new(0, 89, 1, 0)
Converted["_Frame3"].Parent = Converted["_Frame2"]

Converted["_UICorner21"].CornerRadius = UDim.new(1, 0)
Converted["_UICorner21"].Parent = Converted["_Frame3"]

Converted["_Toggler"].Font = Enum.Font.SourceSans
Converted["_Toggler"].Text = ""
Converted["_Toggler"].TextColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Toggler"].TextSize = 14
Converted["_Toggler"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Toggler"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Toggler"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Toggler"].BorderSizePixel = 0
Converted["_Toggler"].Position = UDim2.new(0.300000012, 0, 0.5, 0)
Converted["_Toggler"].Size = UDim2.new(0.449438214, 0, 0.800000012, 0)
Converted["_Toggler"].Name = "Toggler"
Converted["_Toggler"].Parent = Converted["_Frame3"]

Converted["_UICorner22"].CornerRadius = UDim.new(1, 0)
Converted["_UICorner22"].Parent = Converted["_Toggler"]

Converted["_ImageLabel1"].Image = "rbxassetid://10002373478"
Converted["_ImageLabel1"].ImageColor3 = Color3.fromRGB(255, 0, 4.000000236555934)
-- Converted["_ImageLabel1"].ImageContent = Content{SourceType=Uri, Uri=rbxassetid://10002373478}
Converted["_ImageLabel1"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_ImageLabel1"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_ImageLabel1"].BackgroundTransparency = 1
Converted["_ImageLabel1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ImageLabel1"].BorderSizePixel = 0
Converted["_ImageLabel1"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_ImageLabel1"].Size = UDim2.new(0, 20, 0, 20)
Converted["_ImageLabel1"].Parent = Converted["_Toggler"]

Converted["_UIPadding14"].PaddingRight = UDim.new(0.0700000003, 0)
Converted["_UIPadding14"].Parent = Converted["_Toggle"]

Converted["_Modules"].Name = "Modules"
Converted["_Modules"].Parent = Converted["_QBH"]

Converted["_NotificationSample"].AnchorPoint = Vector2.new(0.5, 0)
Converted["_NotificationSample"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_NotificationSample"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_NotificationSample"].BorderSizePixel = 0
Converted["_NotificationSample"].ClipsDescendants = true
Converted["_NotificationSample"].Position = UDim2.new(0.5, 0, 0, 10)
Converted["_NotificationSample"].Size = UDim2.new(0, 400, 0, 50)
Converted["_NotificationSample"].Visible = false
Converted["_NotificationSample"].ZIndex = 5
Converted["_NotificationSample"].Name = "NotificationSample"
Converted["_NotificationSample"].Parent = Converted["_QBH"]

Converted["_UICorner23"].CornerRadius = UDim.new(0, 10)
Converted["_UICorner23"].Parent = Converted["_NotificationSample"]

Converted["_UIStroke8"].Color = QBH.Palette.Gold
Converted["_UIStroke8"].Thickness = 1.5
Converted["_UIStroke8"].Parent = Converted["_NotificationSample"]

Converted["_UIGradient7"].Color = QBH.Palette.DarkSeq
Converted["_UIGradient7"].Parent = Converted["_NotificationSample"]

Converted["_ImageLabel2"].Image = "rbxassetid://11780939099"
-- Converted["_ImageLabel2"].ImageContent = Content{SourceType=Uri, Uri=rbxassetid://11780939099}
Converted["_ImageLabel2"].ScaleType = Enum.ScaleType.Fit
Converted["_ImageLabel2"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_ImageLabel2"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_ImageLabel2"].BackgroundTransparency = 1
Converted["_ImageLabel2"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ImageLabel2"].BorderSizePixel = 0
Converted["_ImageLabel2"].Position = UDim2.new(0.100000001, 0, 0.5, 0)
Converted["_ImageLabel2"].Size = UDim2.new(0.0799999982, 0, 0.639999986, 0)
Converted["_ImageLabel2"].Parent = Converted["_NotificationSample"]

Converted["_TextLabel9"].Font = Enum.Font.Gotham
Converted["_TextLabel9"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel9"].TextScaled = true
Converted["_TextLabel9"].TextSize = 14
Converted["_TextLabel9"].TextWrapped = true
Converted["_TextLabel9"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_TextLabel9"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_TextLabel9"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel9"].BackgroundTransparency = 1
Converted["_TextLabel9"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel9"].BorderSizePixel = 0
Converted["_TextLabel9"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_TextLabel9"].Size = UDim2.new(0.600000024, 0, 0.600000024, 0)
Converted["_TextLabel9"].Parent = Converted["_NotificationSample"]

Converted["_UITextSizeConstraint"].MaxTextSize = 30
Converted["_UITextSizeConstraint"].Parent = Converted["_TextLabel9"]

Converted["_Close"].Image = "rbxassetid://10002373478"
-- Converted["_Close"].ImageContent = Content{SourceType=Uri, Uri=rbxassetid://10002373478}
Converted["_Close"].ScaleType = Enum.ScaleType.Fit
Converted["_Close"].Active = false
Converted["_Close"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Close"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Close"].BackgroundTransparency = 1
Converted["_Close"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Close"].BorderSizePixel = 0
Converted["_Close"].Position = UDim2.new(0.899999976, 0, 0.5, 0)
Converted["_Close"].Selectable = false
Converted["_Close"].Size = UDim2.new(0.0799999982, 0, 0.639999986, 0)
Converted["_Close"].Name = "Close"
Converted["_Close"].Parent = Converted["_NotificationSample"]

Converted["_UICorner24"].Parent = Converted["_Close"]

Converted["_UIStroke9"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke9"].Parent = Converted["_Close"]

Converted["_UIScale4"].Scale = 0.800000011920929
Converted["_UIScale4"].Parent = Converted["_NotificationSample"]

Converted["_themedColor9"].Value = "backgroundColorCSQ"
Converted["_themedColor9"].Name = "themedColor"
Converted["_themedColor9"].Parent = Converted["_NotificationSample"]

Converted["_Dialog"].AnchorPoint = Vector2.new(0.5, 1)
Converted["_Dialog"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Dialog"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Dialog"].BorderSizePixel = 0
Converted["_Dialog"].Position = UDim2.new(0.499000013, 0, 0.984000027, 0)
Converted["_Dialog"].Size = UDim2.new(0, 313, 0, 147)
Converted["_Dialog"].Visible = false
Converted["_Dialog"].ZIndex = 5
Converted["_Dialog"].Name = "Dialog"
Converted["_Dialog"].Parent = Converted["_QBH"]

Converted["_UICorner25"].Parent = Converted["_Dialog"]

Converted["_UIGradient8"].Color = QBH.Palette.DarkSeq
Converted["_UIGradient8"].Rotation = -133
Converted["_UIGradient8"].Parent = Converted["_Dialog"]

Converted["_UIPadding15"].PaddingBottom = UDim.new(0, 15)
Converted["_UIPadding15"].PaddingLeft = UDim.new(0, 15)
Converted["_UIPadding15"].PaddingRight = UDim.new(0, 15)
Converted["_UIPadding15"].PaddingTop = UDim.new(0, 15)
Converted["_UIPadding15"].Parent = Converted["_Dialog"]

Converted["_UIStroke10"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke10"].Thickness = 1.5
Converted["_UIStroke10"].Parent = Converted["_Dialog"]

Converted["_UIGradient9"].Color = QBH.Palette.GoldMetal
Converted["_UIGradient9"].Rotation = -107
Converted["_UIGradient9"].Parent = Converted["_UIStroke10"]

Converted["_DialogTitle"].Font = Enum.Font.Unknown
Converted["_DialogTitle"].TextColor3 = QBH.Palette.Text
Converted["_DialogTitle"].TextScaled = true
Converted["_DialogTitle"].TextSize = 14
Converted["_DialogTitle"].TextWrapped = true
Converted["_DialogTitle"].TextXAlignment = Enum.TextXAlignment.Right
Converted["_DialogTitle"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_DialogTitle"].BackgroundTransparency = 1
Converted["_DialogTitle"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_DialogTitle"].BorderSizePixel = 0
Converted["_DialogTitle"].Size = UDim2.new(0.997416437, 0, 0.16459392, 0)
Converted["_DialogTitle"].Name = "DialogTitle"
Converted["_DialogTitle"].Parent = Converted["_Dialog"]

Converted["_UIListLayout6"].Padding = UDim.new(0, 3)
Converted["_UIListLayout6"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout6"].Parent = Converted["_Dialog"]

Converted["_DialogDesc"].Font = Enum.Font.Unknown
Converted["_DialogDesc"].TextColor3 = QBH.Palette.Text
Converted["_DialogDesc"].TextScaled = true
Converted["_DialogDesc"].TextSize = 14
Converted["_DialogDesc"].TextWrapped = true
Converted["_DialogDesc"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_DialogDesc"].TextYAlignment = Enum.TextYAlignment.Top
Converted["_DialogDesc"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_DialogDesc"].BackgroundTransparency = 1
Converted["_DialogDesc"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_DialogDesc"].BorderSizePixel = 0
Converted["_DialogDesc"].Position = UDim2.new(0, 0, 0.187079012, 0)
Converted["_DialogDesc"].Size = UDim2.new(0.997416437, 0, 0.604575336, 0)
Converted["_DialogDesc"].Name = "DialogDesc"
Converted["_DialogDesc"].Parent = Converted["_Dialog"]

Converted["_UITextSizeConstraint1"].MaxTextSize = 20
Converted["_UITextSizeConstraint1"].MinTextSize = 5
Converted["_UITextSizeConstraint1"].Parent = Converted["_DialogDesc"]

Converted["_Options"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Options"].BackgroundTransparency = 1
Converted["_Options"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Options"].BorderSizePixel = 0
Converted["_Options"].Position = UDim2.new(0, 0, 0.82045126, 0)
Converted["_Options"].Size = UDim2.new(0.997436285, 0, 0.241758227, 0)
Converted["_Options"].Name = "Options"
Converted["_Options"].Parent = Converted["_Dialog"]

Converted["_UIListLayout7"].Padding = UDim.new(0, 10)
Converted["_UIListLayout7"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout7"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout7"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout7"].Parent = Converted["_Options"]

Converted["_OptionPlaceholder"].Font = Enum.Font.GothamBold
Converted["_OptionPlaceholder"].RichText = true
Converted["_OptionPlaceholder"].Text = "aaaaaaaaaaa"
Converted["_OptionPlaceholder"].TextColor3 = QBH.Palette.Text
Converted["_OptionPlaceholder"].TextScaled = true
Converted["_OptionPlaceholder"].TextSize = 100
Converted["_OptionPlaceholder"].TextWrapped = true
Converted["_OptionPlaceholder"].BackgroundColor3 = QBH.Palette.Graphite2
Converted["_OptionPlaceholder"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_OptionPlaceholder"].BorderSizePixel = 0
Converted["_OptionPlaceholder"].Size = UDim2.new(0.532000005, -5, 1.00899994, 0)
Converted["_OptionPlaceholder"].Visible = false
Converted["_OptionPlaceholder"].Name = "OptionPlaceholder"
Converted["_OptionPlaceholder"].Parent = Converted["_Options"]

Converted["_UIPadding16"].PaddingBottom = UDim.new(0, 1)
Converted["_UIPadding16"].PaddingLeft = UDim.new(0, 15)
Converted["_UIPadding16"].PaddingRight = UDim.new(0, 15)
Converted["_UIPadding16"].PaddingTop = UDim.new(0, 1)
Converted["_UIPadding16"].Parent = Converted["_OptionPlaceholder"]

Converted["_UICorner26"].Parent = Converted["_OptionPlaceholder"]

Converted["_UIStroke11"].ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Converted["_UIStroke11"].Color = Color3.fromRGB(255, 255, 255)
Converted["_UIStroke11"].Thickness = 1.5
Converted["_UIStroke11"].Parent = Converted["_OptionPlaceholder"]

Converted["_UIGradient10"].Color = QBH.Palette.GoldMetal
Converted["_UIGradient10"].Rotation = -107
Converted["_UIGradient10"].Parent = Converted["_UIStroke11"]

Converted["_themedColor10"].Value = "primaryColor"
Converted["_themedColor10"].Name = "themedColor"
Converted["_themedColor10"].Parent = Converted["_OptionPlaceholder"]

Converted["_OnSelect"].Name = "OnSelect"
Converted["_OnSelect"].Parent = Converted["_Dialog"]

Converted["_UIScale5"].Parent = Converted["_Dialog"]

Converted["_themedColor11"].Value = "backgroundColorCSQ"
Converted["_themedColor11"].Name = "themedColor"
Converted["_themedColor11"].Parent = Converted["_Dialog"]

Converted["_Range"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Range"].BackgroundTransparency = 1
Converted["_Range"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Range"].BorderSizePixel = 0
Converted["_Range"].Size = UDim2.new(1, 0, 0, 35)
Converted["_Range"].Visible = false
Converted["_Range"].Name = "Range"
Converted["_Range"].Parent = Converted["_QBH"]

Converted["_TextLabel10"].Font = Enum.Font.Unknown
Converted["_TextLabel10"].Text = "something something idk lol"
Converted["_TextLabel10"].TextColor3 = QBH.Palette.Text
Converted["_TextLabel10"].TextScaled = true
Converted["_TextLabel10"].TextSize = 58
Converted["_TextLabel10"].TextWrapped = true
Converted["_TextLabel10"].TextXAlignment = Enum.TextXAlignment.Left
Converted["_TextLabel10"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TextLabel10"].BackgroundTransparency = 1
Converted["_TextLabel10"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TextLabel10"].BorderSizePixel = 0
Converted["_TextLabel10"].Position = UDim2.new(-0.0633024424, 0, 0.685714304, 0)
Converted["_TextLabel10"].Size = UDim2.new(0, 125, 0, 25)
Converted["_TextLabel10"].Parent = Converted["_Range"]

Converted["_UIListLayout8"].HorizontalFlex = Enum.UIFlexAlignment.Fill
Converted["_UIListLayout8"].Padding = UDim.new(0, 15)
Converted["_UIListLayout8"].VerticalFlex = Enum.UIFlexAlignment.SpaceAround
Converted["_UIListLayout8"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout8"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout8"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout8"].VerticalAlignment = Enum.VerticalAlignment.Center
Converted["_UIListLayout8"].Parent = Converted["_Range"]

Converted["_UIPadding17"].Parent = Converted["_Range"]

Converted["_Frame4"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Frame4"].BackgroundTransparency = 1
Converted["_Frame4"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Frame4"].BorderSizePixel = 0
Converted["_Frame4"].Size = UDim2.new(0.400000006, 0, 1, 0)
Converted["_Frame4"].Parent = Converted["_Range"]

Converted["_UIPadding18"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding18"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding18"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding18"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding18"].Parent = Converted["_Frame4"]

Converted["_UICorner27"].Parent = Converted["_Frame4"]

Converted["_Track"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_Track"].BackgroundColor3 = QBH.Palette.Graphite
Converted["_Track"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Track"].BorderSizePixel = 0
Converted["_Track"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_Track"].Size = UDim2.new(1, 0, 1.20000005, 0)
Converted["_Track"].Name = "Track"
Converted["_Track"].Parent = Converted["_Frame4"]

Converted["_UICorner28"].CornerRadius = UDim.new(0, 6)
Converted["_UICorner28"].Parent = Converted["_Track"]

Converted["_Ball"].Font = Enum.Font.SourceSans
Converted["_Ball"].Text = ""
Converted["_Ball"].TextColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Ball"].TextSize = 14
Converted["_Ball"].AnchorPoint = Vector2.new(0, 0.5)
Converted["_Ball"].BackgroundColor3 = QBH.Palette.Gold
Converted["_Ball"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Ball"].BorderSizePixel = 0
Converted["_Ball"].Interactable = false
Converted["_Ball"].Position = UDim2.new(1.32920917e-07, 0, 0.5, 0)
Converted["_Ball"].Size = UDim2.new(0.0599999987, 0, 1, 0)
Converted["_Ball"].Name = "Ball"
Converted["_Ball"].Parent = Converted["_Track"]

Converted["_BallProgress"].Font = Enum.Font.GothamBold
Converted["_BallProgress"].Text = "0"
Converted["_BallProgress"].TextColor3 = QBH.Palette.Black
Converted["_BallProgress"].TextScaled = true
Converted["_BallProgress"].TextSize = 14
Converted["_BallProgress"].TextTransparency = 1
Converted["_BallProgress"].TextWrapped = true
Converted["_BallProgress"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_BallProgress"].BackgroundTransparency = 1
Converted["_BallProgress"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_BallProgress"].BorderSizePixel = 0
Converted["_BallProgress"].Size = UDim2.new(1, 0, 1, 0)
Converted["_BallProgress"].Name = "BallProgress"
Converted["_BallProgress"].Parent = Converted["_Ball"]

Converted["_UIPadding19"].PaddingBottom = UDim.new(0, 2)
Converted["_UIPadding19"].PaddingTop = UDim.new(0, 1)
Converted["_UIPadding19"].Parent = Converted["_Ball"]

Converted["_themedColor12"].Value = "accentColor"
Converted["_themedColor12"].Name = "themedColor"
Converted["_themedColor12"].Parent = Converted["_Ball"]

Converted["_UICorner29"].CornerRadius = UDim.new(1, 0)
Converted["_UICorner29"].Parent = Converted["_Ball"]

Converted["_UIPadding20"].PaddingBottom = UDim.new(0, 6)
Converted["_UIPadding20"].PaddingLeft = UDim.new(0, 6)
Converted["_UIPadding20"].PaddingRight = UDim.new(0, 6)
Converted["_UIPadding20"].PaddingTop = UDim.new(0, 6)
Converted["_UIPadding20"].Parent = Converted["_Track"]

Converted["_TrackProgress"].Font = Enum.Font.GothamBold
Converted["_TrackProgress"].Text = "0"
Converted["_TrackProgress"].TextColor3 = QBH.Palette.Text
Converted["_TrackProgress"].TextScaled = true
Converted["_TrackProgress"].TextSize = 14
Converted["_TrackProgress"].TextTransparency = 1
Converted["_TrackProgress"].TextWrapped = true
Converted["_TrackProgress"].TextXAlignment = Enum.TextXAlignment.Right
Converted["_TrackProgress"].AnchorPoint = Vector2.new(1, 0.5)
Converted["_TrackProgress"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_TrackProgress"].BackgroundTransparency = 1
Converted["_TrackProgress"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_TrackProgress"].BorderSizePixel = 0
Converted["_TrackProgress"].Position = UDim2.new(1, 0, 0.5, 0)
Converted["_TrackProgress"].Size = UDim2.new(0, 35, 1, 0)
Converted["_TrackProgress"].Name = "TrackProgress"
Converted["_TrackProgress"].Parent = Converted["_Track"]

Converted["_themedColor13"].Value = "primaryColor"
Converted["_themedColor13"].Name = "themedColor"
Converted["_themedColor13"].Parent = Converted["_Track"]

Converted["_UISizeConstraint"].Parent = Converted["_Frame4"]

Converted["_FloatingButtonSetting"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_FloatingButtonSetting"].BackgroundColor3 = QBH.Palette.Black
Converted["_FloatingButtonSetting"].BackgroundTransparency = 0.5
Converted["_FloatingButtonSetting"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_FloatingButtonSetting"].BorderSizePixel = 0
Converted["_FloatingButtonSetting"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_FloatingButtonSetting"].Size = UDim2.new(1, 0, 1, 0)
Converted["_FloatingButtonSetting"].Visible = false
Converted["_FloatingButtonSetting"].ZIndex = 10
Converted["_FloatingButtonSetting"].Name = "FloatingButtonSetting"
Converted["_FloatingButtonSetting"].Parent = Converted["_QBH"]

Converted["_ControlBarContainer"].AnchorPoint = Vector2.new(0.5, 1)
Converted["_ControlBarContainer"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_ControlBarContainer"].BackgroundTransparency = 1
Converted["_ControlBarContainer"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ControlBarContainer"].BorderSizePixel = 0
Converted["_ControlBarContainer"].Position = UDim2.new(0.5, 0, 1, -50)
Converted["_ControlBarContainer"].Size = UDim2.new(1, 0, 0, 40)
Converted["_ControlBarContainer"].Name = "ControlBarContainer"
Converted["_ControlBarContainer"].Parent = Converted["_FloatingButtonSetting"]

Converted["_ControlBar"].AnchorPoint = Vector2.new(0.5, 1)
Converted["_ControlBar"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_ControlBar"].BackgroundTransparency = 1
Converted["_ControlBar"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_ControlBar"].BorderSizePixel = 0
Converted["_ControlBar"].Position = UDim2.new(0.5, 0, 1, -30)
Converted["_ControlBar"].Size = UDim2.new(1, 0, 0, 40)
Converted["_ControlBar"].Name = "ControlBar"
Converted["_ControlBar"].Parent = Converted["_ControlBarContainer"]

Converted["_UIListLayout9"].Padding = UDim.new(0, 5)
Converted["_UIListLayout9"].FillDirection = Enum.FillDirection.Horizontal
Converted["_UIListLayout9"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout9"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout9"].Parent = Converted["_ControlBar"]

Converted["_Visibility"].Font = Enum.Font.Gotham
Converted["_Visibility"].Text = "Toggle visibility"
Converted["_Visibility"].TextColor3 = QBH.Palette.Text
Converted["_Visibility"].TextScaled = true
Converted["_Visibility"].TextSize = 14
Converted["_Visibility"].TextWrapped = true
Converted["_Visibility"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_Visibility"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Visibility"].BorderSizePixel = 0
Converted["_Visibility"].Size = UDim2.new(0, 200, 1, 0)
Converted["_Visibility"].Name = "Visibility"
Converted["_Visibility"].Parent = Converted["_ControlBar"]

Converted["_UICorner30"].CornerRadius = UDim.new(0, 16)
Converted["_UICorner30"].Parent = Converted["_Visibility"]

Converted["_UIPadding21"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding21"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding21"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding21"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding21"].Parent = Converted["_Visibility"]

Converted["_Event"].Parent = Converted["_Visibility"]

Converted["_themedColor14"].Value = "primaryColor"
Converted["_themedColor14"].Name = "themedColor"
Converted["_themedColor14"].Parent = Converted["_Visibility"]

Converted["_Lock1"].Font = Enum.Font.Gotham
Converted["_Lock1"].Text = "Toggle lock"
Converted["_Lock1"].TextColor3 = QBH.Palette.Text
Converted["_Lock1"].TextScaled = true
Converted["_Lock1"].TextSize = 14
Converted["_Lock1"].TextWrapped = true
Converted["_Lock1"].BackgroundColor3 = QBH.Palette.Graphite3
Converted["_Lock1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Lock1"].BorderSizePixel = 0
Converted["_Lock1"].Size = UDim2.new(0, 200, 1, 0)
Converted["_Lock1"].Name = "Lock"
Converted["_Lock1"].Parent = Converted["_ControlBar"]

Converted["_UICorner31"].CornerRadius = UDim.new(0, 16)
Converted["_UICorner31"].Parent = Converted["_Lock1"]

Converted["_UIPadding22"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding22"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding22"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding22"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding22"].Parent = Converted["_Lock1"]

Converted["_Event1"].Parent = Converted["_Lock1"]

Converted["_themedColor15"].Value = "primaryColor"
Converted["_themedColor15"].Name = "themedColor"
Converted["_themedColor15"].Parent = Converted["_Lock1"]

Converted["_Exit"].Font = Enum.Font.GothamBold
Converted["_Exit"].Text = "X"
Converted["_Exit"].TextColor3 = QBH.Palette.Text
Converted["_Exit"].TextScaled = true
Converted["_Exit"].TextSize = 14
Converted["_Exit"].TextWrapped = true
Converted["_Exit"].BackgroundColor3 = Color3.fromRGB(46.000001057982445, 0, 0)
Converted["_Exit"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Exit"].BorderSizePixel = 0
Converted["_Exit"].Size = UDim2.new(1, 0, 1, 0)
Converted["_Exit"].Name = "Exit"
Converted["_Exit"].Parent = Converted["_ControlBar"]

Converted["_UICorner32"].CornerRadius = UDim.new(0, 16)
Converted["_UICorner32"].Parent = Converted["_Exit"]

Converted["_UIPadding23"].PaddingBottom = UDim.new(0, 7)
Converted["_UIPadding23"].PaddingLeft = UDim.new(0, 7)
Converted["_UIPadding23"].PaddingRight = UDim.new(0, 7)
Converted["_UIPadding23"].PaddingTop = UDim.new(0, 7)
Converted["_UIPadding23"].Parent = Converted["_Exit"]

Converted["_UIAspectRatioConstraint"].Parent = Converted["_Exit"]

Converted["_themedColor16"].Value = "secondaryColor"
Converted["_themedColor16"].Name = "themedColor"
Converted["_themedColor16"].Parent = Converted["_Exit"]

Converted["_UIListLayout10"].Padding = UDim.new(0, 5)
Converted["_UIListLayout10"].HorizontalAlignment = Enum.HorizontalAlignment.Center
Converted["_UIListLayout10"].SortOrder = Enum.SortOrder.LayoutOrder
Converted["_UIListLayout10"].Parent = Converted["_ControlBarContainer"]

Converted["_Tip"].Font = Enum.Font.GothamBold
Converted["_Tip"].Text = "Drag the button around to resize!"
Converted["_Tip"].TextColor3 = QBH.Palette.Text
Converted["_Tip"].TextScaled = true
Converted["_Tip"].TextSize = 14
Converted["_Tip"].TextWrapped = true
Converted["_Tip"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_Tip"].BackgroundTransparency = 1
Converted["_Tip"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_Tip"].BorderSizePixel = 0
Converted["_Tip"].Size = UDim2.new(1, 0, 0, 10)
Converted["_Tip"].Name = "Tip"
Converted["_Tip"].Parent = Converted["_ControlBarContainer"]

Converted["_UIStroke12"].Parent = Converted["_Tip"]

Converted["_UIScale6"].Parent = Converted["_ControlBarContainer"]

Converted["_FloatingButtons"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_FloatingButtons"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_FloatingButtons"].BackgroundTransparency = 1
Converted["_FloatingButtons"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_FloatingButtons"].BorderSizePixel = 0
Converted["_FloatingButtons"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_FloatingButtons"].Size = UDim2.new(1, 0, 1, 0)
Converted["_FloatingButtons"].ZIndex = 3
Converted["_FloatingButtons"].Name = "FloatingButtons"
Converted["_FloatingButtons"].Parent = Converted["_FloatingButtonSetting"]

Converted["_FloatingButtons1"].AnchorPoint = Vector2.new(0.5, 0.5)
Converted["_FloatingButtons1"].BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Converted["_FloatingButtons1"].BackgroundTransparency = 1
Converted["_FloatingButtons1"].BorderColor3 = Color3.fromRGB(0, 0, 0)
Converted["_FloatingButtons1"].BorderSizePixel = 0
Converted["_FloatingButtons1"].Position = UDim2.new(0.5, 0, 0.5, 0)
Converted["_FloatingButtons1"].Size = UDim2.new(1, 0, 1, 0)
Converted["_FloatingButtons1"].ZIndex = 3
Converted["_FloatingButtons1"].Name = "FloatingButtons"
Converted["_FloatingButtons1"].Parent = Converted["_QBH"]

-- ============================================================
-- [QBH ENGINE] Modulos internos conservados del original (ya no son ModuleScripts; son funciones locales)
--   DraggableObject  : arrastre con mouse/tactil (lo usan los botones flotantes de modulos, el menu y la esfera)
--   ClickAndHold     : deteccion de pulsacion larga (ajustes de botones flotantes)
--   (El modulo SBT/Spring original se elimino: era codigo muerto; la ventana usa su propio resorte en la Parte 9)
-- ============================================================

local DraggableObject = (function()
			local function a(b,c)local d=c.AbsoluteSize;local e=c.AbsolutePosition;local f=b.X.Scale*d.X+b.X.Offset;local g=b.Y.Scale*d.Y+b.Y.Offset;local h=math.clamp(f,0,d.X)local i=math.clamp(g,0,d.Y)local j=UDim2.new(b.X.Scale,h-b.X.Scale*d.X,b.Y.Scale,i-b.Y.Scale*d.Y)return j end;local k=UDim2.new;local l=game:GetService("UserInputService")local m=game:GetService("TweenService")local n={}n.__index=n;function n.new(o,p,q,r)local self={}self.Object=o;self.ToMove=p;self.Smooth=q;self.CallbackOnly=r;self.CanBeDragged=false;self.DragStarted=nil;self.DragEnded=nil;self.Dragged=nil;self.Dragging=false;self.LastPosition=nil;self.Velocity=Vector2.new(0,0)setmetatable(self,n)return self end;function n:Enable()self.CanBeDragged=true;local s=self.Object;local t=self.ToMove;local u=nil;local v=nil;local w=nil;local x=false;local function y(z)local A=z.Position-v;local B=UDim2.new(w.X.Scale,w.X.Offset+A.X,w.Y.Scale,w.Y.Offset+A.Y)if self.CallbackOnly then else B=a(B,self.Object:FindFirstAncestorWhichIsA("ScreenGui"))if(self.Smooth==nil or self.Smooth==true)and self.Smooth~=false then m:Create(t and t or s,TweenInfo.new(0.5,Enum.EasingStyle.Cubic,Enum.EasingDirection.Out),{Position=B}):Play()else local C=t and t or s;C.Position=B end end;return B end;self.InputBegan=s.InputBegan:Connect(function(z)if z.UserInputType==Enum.UserInputType.MouseButton1 or z.UserInputType==Enum.UserInputType.Touch then x=true;local D;D=z.Changed:Connect(function()if z.UserInputState==Enum.UserInputState.End and(self.Dragging or x)then self.Dragging=false;D:Disconnect()if self.DragEnded and not x then self.DragEnded(self.Velocity)end;x=false end end)end end)self.InputChanged=s.InputChanged:Connect(function(z)if z.UserInputType==Enum.UserInputType.MouseMovement or z.UserInputType==Enum.UserInputType.Touch then u=z end end)self.InputChanged2=l.InputChanged:Connect(function(z)if s.Parent==nil then self:Disable()return end;if x then x=false;if self.DragStarted then self.DragStarted()end;self.Dragging=true;v=z.Position;if t then w=t.Position else w=s.Position end;self.LastPosition=z.Position end;if z==u and self.Dragging then local B=y(z)self.Velocity=z.Position-self.LastPosition;self.LastPosition=z.Position;if self.Dragged then self.Dragged(B)end end end)end;function n:Disable()self.CanBeDragged=false;self.InputBegan:Disconnect()self.InputChanged:Disconnect()self.InputChanged2:Disconnect()if self.Dragging then self.Dragging=false;if self.DragEnded then self.DragEnded(self.Velocity)end end end;return n	
end)()

local ClickAndHold = (function()
			local a={}a.__index=a;local b=game:GetService("UserInputService")function a.new(c,d)local self=setmetatable({},a)self.textButton=c;self.holdTime=d or 0.5;self.holdTask=nil;self.initialPosition=nil;self.Holded=Instance.new("BindableEvent")local function e(f,g)return math.sqrt((g.X-f.X)^2+(g.Y-f.Y)^2)end;self.textButton.MouseButton1Down:Connect(function(h,i)self.initialPosition=Vector2.new(h,i)self.holdTask=task.spawn(function()task.wait(self.holdTime)if self.holdTask then self.Holded:Fire()end end)end)b.InputChanged:Connect(function(j)if j.UserInputType==Enum.UserInputType.MouseMovement or j.UserInputType==Enum.UserInputType.Touch then if self.holdTask and self.initialPosition then local k=j.Position;local l=e(self.initialPosition,k)if l>10 then coroutine.close(self.holdTask)self.holdTask=nil end end end end)b.InputEnded:Connect(function(j)if j.UserInputType==Enum.UserInputType.MouseButton1 or j.UserInputType==Enum.UserInputType.Touch then if self.holdTask then coroutine.close(self.holdTask)self.holdTask=nil end;self.initialPosition=nil end end)return self end;return a
end)()

-- ============================================================================
-- [QBH v2] PARTE 4: Servicios, Util, Logger, Performance Manager, Storage Manager (QueenBeeH + migracion), Config y Theme
-- Almacenamiento: PointSaveData/QueenBeeH/{Config, Modules/{Local,Imported,BuiltIn,Data}, Settings, Themes, Cache, Logs}
-- Migracion automatica y NO destructiva desde PointSaveData/YARHM_Custom (la carpeta vieja solo se lee).
-- ============================================================================

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local ts, https = TweenService, HttpService -- alias cortos usados por las partes siguientes

-- Conexiones y limpieza (Connection Manager) ----------------------------------
-- Toda conexion de larga vida se registra aqui: QBH.Destroy las desconecta todas. Con "group" se pueden soltar por grupo
-- (por ejemplo las de un modulo) sin esperar al cierre del hub.
QBH.Connections = {}
QBH.ConnGroups = {}
QBH.FlushHooks = {}

function QBH.Track(conn, group)
	if not conn then return conn end
	table.insert(QBH.Connections, conn)
	if group then
		local g = QBH.ConnGroups[group]
		if not g then
			g = {}
			QBH.ConnGroups[group] = g
		end
		table.insert(g, conn)
	end
	return conn
end

-- Desconecta una conexion registrada y la retira de las listas.
function QBH.Untrack(conn)
	if not conn then return end
	pcall(function() conn:Disconnect() end)
	for i = #QBH.Connections, 1, -1 do
		if QBH.Connections[i] == conn then
			table.remove(QBH.Connections, i)
			break
		end
	end
end

-- Desconecta todas las conexiones de un grupo.
function QBH.DisconnectGroup(group)
	local g = QBH.ConnGroups[group]
	if not g then return end
	QBH.ConnGroups[group] = nil
	for _, conn in ipairs(g) do QBH.Untrack(conn) end
end

local function debounce(delay, fn)
	local pending = false
	return function()
		if pending then return end
		pending = true
		task.delay(delay, function()
			pending = false
			fn()
		end)
	end
end

-- Util -----------------------------------------------------------------------
local Util = {}
QBH.Util = Util

function Util.round(num, decimals)
	return tonumber(string.format("%." .. (decimals or 0) .. "f", num))
end
local roundNumber = Util.round

function Util.lerp(a, b, t)
	return a + (b - a) * t
end
local lrp = Util.lerp

function Util.calculateWidth(n)
	if n <= 3 then
		return 30
	end
	return 30 + math.floor((n - 3) / 3) * 30
end
local calculateWidth = Util.calculateWidth

function Util.udim2Serializer(value)
	if typeof(value) == "UDim2" then
		return string.format("%g,%g,%g,%g", value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
	elseif typeof(value) == "string" then
		local xScale, xOffset, yScale, yOffset = string.match(value, "([^,]+),([^,]+),([^,]+),([^,]+)")
		assert(xScale and xOffset and yScale and yOffset, "Invalid UDim2 string format")
		return UDim2.new(tonumber(xScale), tonumber(xOffset), tonumber(yScale), tonumber(yOffset))
	end
end
local udim2Serializer = Util.udim2Serializer

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function Util.to_base64(data)
	local b = B64
	return ((data:gsub(".", function(x)
		local r, v = "", x:byte()
		for i = 8, 1, -1 do r = r .. (v % 2 ^ i - v % 2 ^ (i - 1) > 0 and "1" or "0") end
		return r
	end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
		if #x < 6 then return "" end
		local c = 0
		for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
		return b:sub(c + 1, c + 1)
	end) .. ({ "", "==", "=" })[#data % 3 + 1])
end

function Util.from_base64(data)
	local b = B64
	data = string.gsub(data, "[^" .. b .. "=]", "")
	return (data:gsub(".", function(x)
		if x == "=" then return "" end
		local r, f = "", (b:find(x, 1, true) - 1)
		for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
		return r
	end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
		if #x ~= 8 then return "" end
		local c = 0
		for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
		return string.char(c)
	end))
end

-- Serializacion JSON-segura (Color3, UDim2, Vector2, EnumItem, ColorSequence, tablas).
local function c255(n)
	return math.floor(n * 255 + 0.5)
end

function Util.encode(v, skip)
	local t = typeof(v)
	if t == "number" or t == "string" or t == "boolean" then
		return v
	elseif t == "Color3" then
		return {__type = "Color3", r = c255(v.R), g = c255(v.G), b = c255(v.B)}
	elseif t == "UDim2" then
		return {__type = "UDim2", xs = v.X.Scale, xo = v.X.Offset, ys = v.Y.Scale, yo = v.Y.Offset}
	elseif t == "Vector2" then
		return {__type = "Vector2", x = v.X, y = v.Y}
	elseif t == "EnumItem" then
		return {__type = "EnumItem", enumType = tostring(v.EnumType), name = v.Name}
	elseif t == "ColorSequence" then
		local kp = {}
		for _, k in ipairs(v.Keypoints) do
			table.insert(kp, {t = k.Time, v = {r = c255(k.Value.R), g = c255(k.Value.G), b = c255(k.Value.B)}})
		end
		return {__type = "ColorSequence", keypoints = kp}
	elseif t == "table" then
		local n, count = #v, 0
		for _ in pairs(v) do count = count + 1 end
		local out = {}
		if n > 0 and n == count then -- arreglo
			for i, val in ipairs(v) do out[i] = Util.encode(val, skip) end
		else
			for k, val in pairs(v) do
				if not (skip and skip[k]) then out[tostring(k)] = Util.encode(val, skip) end
			end
		end
		return out
	end
	error("Unsupported type: " .. t)
end

function Util.decode(v)
	if type(v) ~= "table" then return v end
	local ty = v.__type
	if ty == "Color3" then
		return Color3.fromRGB(v.r, v.g, v.b)
	elseif ty == "UDim2" then
		return UDim2.new(v.xs, v.xo, v.ys, v.yo)
	elseif ty == "Vector2" then
		return Vector2.new(v.x, v.y)
	elseif ty == "EnumItem" then
		local ok, e = pcall(function() return Enum[v.enumType][v.name] end)
		return ok and e or nil
	elseif ty == "ColorSequence" then
		local kps = {}
		for _, k in ipairs(v.keypoints) do
			table.insert(kps, ColorSequenceKeypoint.new(k.t, Color3.fromRGB(k.v.r, k.v.g, k.v.b)))
		end
		return ColorSequence.new(kps)
	end
	local out = {}
	for k, val in pairs(v) do out[k] = Util.decode(val) end
	return out
end

-- Logger ---------------------------------------------------------------------
local Log = {Entries = QBH.LogBuffer, Pending = {}, Max = 200}
QBH.Log = Log

local function pushLog(level, msg)
	local line = string.format("[%s][%s] %s", os.date("%Y-%m-%d %H:%M:%S"), level, tostring(msg))
	table.insert(Log.Entries, line)
	if #Log.Entries > Log.Max then table.remove(Log.Entries, 1) end
	if level ~= "INFO" then table.insert(Log.Pending, line) end
end

function Log.info(msg) pushLog("INFO", msg) end
function Log.warn(msg) pushLog("WARN", msg) warn("[QBH] " .. tostring(msg)) end
function Log.error(msg) pushLog("ERROR", msg) warn("[QBH][ERROR] " .. tostring(msg)) end

-- Ejecuta fn protegido: los errores van al log y NUNCA tumban la UI.
function QBH.Safe(label, fn, ...)
	local ok, res = pcall(fn, ...)
	if not ok then Log.error(tostring(label) .. ": " .. tostring(res)) end
	return ok, res
end

-- Performance Manager ----------------------------------------------------------
-- (1) Tareas por frame: como maximo UNA conexion por evento (Heartbeat / RenderStepped) y solo mientras haya tareas activas.
-- (2) Efectos de UI (ui = true) se suspenden solos cuando el panel esta cerrado: Perf.SetUiActive(false).
-- (3) Perf.Tween limita los tweens simultaneos y reemplaza el anterior sobre las mismas propiedades del mismo objeto.
-- (4) Cache de iconos en memoria y Perf.Clear() para liberar todo al destruir el hub.
do
	local Perf = {Tasks = {}, Dispatch = {}, UiActive = true, UiListeners = {}, ActiveTweens = 0, MaxTweens = 8, Icons = {}}
	QBH.Perf = Perf
	local tweenOf = setmetatable({}, {__mode = "k"})

	local function compact(d)
		for i = #d.list, 1, -1 do
			if d.list[i].dead then table.remove(d.list, i) end
		end
	end

	local function refresh(eventName)
		local d = Perf.Dispatch[eventName]
		if not d then return end
		if not d.running then compact(d) end
		local active = 0
		for _, t in ipairs(d.list) do
			if not t.dead and not t.suspended then active = active + 1 end
		end
		if active > 0 and not d.conn then
			d.conn = RunService[eventName]:Connect(function(dt)
				d.running = true
				local list = d.list
				for i = 1, #list do
					local t = list[i]
					if not t.dead and not t.suspended then
						t.acc = t.acc + dt
						if t.acc >= t.interval then
							local elapsed = t.acc
							t.acc = 0
							local ok, err = pcall(t.fn, elapsed)
							if not ok then
								t.errors = t.errors + 1
								Log.error("Perf task '" .. t.name .. "': " .. tostring(err))
								if t.errors >= 3 then
									t.dead = true
									Log.warn("Perf task '" .. t.name .. "' disabled after repeated errors")
								end
							end
						end
					end
				end
				d.running = false
				refresh(eventName)
			end)
		elseif active == 0 and d.conn then
			d.conn:Disconnect()
			d.conn = nil
		end
	end

	-- opts: event = "Heartbeat" (por defecto) | "RenderStepped", interval = segundos entre ejecuciones (0 = cada frame),
	--       ui = true si es un efecto visual del panel (se suspende con el panel cerrado), suspended = empezar en pausa.
	function Perf.Add(name, fn, opts)
		opts = opts or {}
		Perf.Remove(name)
		local eventName = opts.event == "RenderStepped" and "RenderStepped" or "Heartbeat"
		local d = Perf.Dispatch[eventName]
		if not d then
			d = {list = {}, conn = nil, running = false}
			Perf.Dispatch[eventName] = d
		end
		local rec = {name = name, fn = fn, event = eventName, interval = opts.interval or 0, ui = opts.ui == true,
			acc = 0, errors = 0, dead = false}
		rec.suspended = opts.suspended == true or (rec.ui and not Perf.UiActive)
		table.insert(d.list, rec)
		Perf.Tasks[name] = rec
		refresh(eventName)
		return rec
	end

	function Perf.Remove(name)
		local rec = Perf.Tasks[name]
		if not rec then return false end
		rec.dead = true
		Perf.Tasks[name] = nil
		refresh(rec.event)
		return true
	end

	function Perf.Has(name) return Perf.Tasks[name] ~= nil end

	function Perf.Suspend(name)
		local rec = Perf.Tasks[name]
		if rec then
			rec.suspended = true
			refresh(rec.event)
		end
	end

	function Perf.Resume(name)
		local rec = Perf.Tasks[name]
		if rec then
			rec.suspended = rec.ui and not Perf.UiActive
			rec.acc = 0
			refresh(rec.event)
		end
	end

	-- La Parte 9 llama a Perf.SetUiActive(true/false) al abrir/cerrar el panel (la esfera minimizada no cuenta como panel).
	function Perf.SetUiActive(active)
		active = active and true or false
		if Perf.UiActive == active then return end
		Perf.UiActive = active
		for _, rec in pairs(Perf.Tasks) do
			if rec.ui then
				rec.suspended = not active
				rec.acc = 0
			end
		end
		for eventName in pairs(Perf.Dispatch) do refresh(eventName) end
		for _, fn in ipairs(Perf.UiListeners) do QBH.Safe("Perf ui listener", fn, active) end
	end

	function Perf.OnUiState(fn)
		table.insert(Perf.UiListeners, fn)
		return fn
	end

	-- Devuelve el Tween, o nil si la propiedad se aplico al instante (panel cerrado o demasiados tweens a la vez).
	function Perf.Tween(obj, info, goal)
		local keys = {}
		for k in pairs(goal) do table.insert(keys, k) end
		table.sort(keys)
		local key = table.concat(keys, ",")
		local slots = tweenOf[obj]
		if not slots then
			slots = {}
			tweenOf[obj] = slots
		end
		local prev = slots[key]
		if prev then
			slots[key] = nil
			pcall(function() prev:Cancel() end)
		end
		if not Perf.UiActive or Perf.ActiveTweens >= Perf.MaxTweens then
			for k, v in pairs(goal) do pcall(function() obj[k] = v end) end
			return nil
		end
		local tw = TweenService:Create(obj, info, goal)
		slots[key] = tw
		if (info.RepeatCount or 0) ~= 0 then -- bucles: no cuentan para el limite
			tw:Play()
			return tw
		end
		Perf.ActiveTweens = Perf.ActiveTweens + 1
		local released = false
		local conn
		local function release()
			if released then return end
			released = true
			if conn then conn:Disconnect() end
			Perf.ActiveTweens = math.max(0, Perf.ActiveTweens - 1)
			if slots[key] == tw then slots[key] = nil end
		end
		conn = tw.Completed:Connect(release)
		task.delay((info.Time or 0) + (info.DelayTime or 0) + 0.5, release) -- por si el objeto se destruye a medias
		tw:Play()
		return tw
	end

	function Perf.IconGet(key) return Perf.Icons[key] end
	function Perf.IconSet(key, asset)
		Perf.Icons[key] = asset
		return asset
	end

	function Perf.Stats()
		local tasks, frames = 0, 0
		for _ in pairs(Perf.Tasks) do tasks = tasks + 1 end
		for _, d in pairs(Perf.Dispatch) do
			if d.conn then frames = frames + 1 end
		end
		return {
			connections = #QBH.Connections, tasks = tasks, frameConnections = frames,
			activeTweens = Perf.ActiveTweens, uiActive = Perf.UiActive,
		}
	end

	function Perf.Clear()
		for _, d in pairs(Perf.Dispatch) do
			if d.conn then
				pcall(function() d.conn:Disconnect() end)
				d.conn = nil
			end
			d.list = {}
		end
		Perf.Tasks = {}
		Perf.UiListeners = {}
		Perf.Icons = {}
		Perf.ActiveTweens = 0
	end
end

-- Storage Manager --------------------------------------------------------------
-- Base = carpeta por defecto de PointSave ("PointSaveData"); todo vive dentro de QueenBeeH/ (la carpeta heredada
-- YARHM_Custom/ solo se lee durante la migracion).
local Storage = {
	Base = "PointSaveData",
	Available = QBH.Capabilities.Persistent,
	Ready = false,
	KnownDirs = {}, -- carpetas ya verificadas: evita llamar isfolder/makefolder en cada escritura
}
Storage.Root = Storage.Base .. "/" .. QBH.Root
Storage.LegacyRoot = Storage.Base .. "/" .. QBH.LegacyRoot
QBH.Root = Storage.Root
QBH.Storage = Storage

-- Rutas relativas a Root que usan las demas partes (una sola fuente de verdad).
Storage.Paths = {
	Controls = "Settings/Controls.json",        -- posiciones y tamanos de botones flotantes
	General = "Settings/General.json",
	ModulesState = "Settings/Modules.json",     -- modulos activados
	GitHubSources = "Settings/GitHubSources.json",
	Theme = "Themes/Active.json",
	Migration = "Settings/Migration.json",
	Errors = "Logs/Errors.txt",
	Cache = "Cache",                            -- iconos y datos descargados
}

local F = QBH.Capabilities.FileApi

local function unavailable()
	return false, "persistent storage unavailable (missing: " .. table.concat(QBH.Missing, ", ") .. ")"
end

-- Convierte una ruta relativa a absoluta dentro de Root. Rechaza ".." para no salir de la carpeta.
function Storage.Path(rel)
	rel = tostring(rel or "")
	rel = (rel:gsub("\\", "/"))
	rel = (rel:gsub("^/+", ""))
	rel = (rel:gsub("/+$", ""))
	if rel:find("..", 1, true) then return nil end
	if rel == "" then return Storage.Root end
	return Storage.Root .. "/" .. rel
end

local function ensureAbs(abs)
	local known = Storage.KnownDirs
	if known[abs] then return true end
	local current
	for segment in abs:gmatch("[^/]+") do
		current = current and (current .. "/" .. segment) or segment
		if not known[current] then
			local okExists, exists = pcall(F.isfolder, current)
			if not (okExists and exists) then
				local okMake, err = pcall(F.makefolder, current)
				if not okMake then return false, err end
			end
			known[current] = true
		end
	end
	return true
end

function Storage.CreateFolder(rel)
	if not Storage.Available then return unavailable() end
	local path = Storage.Path(rel)
	if not path then return false, "invalid path" end
	return ensureAbs(path)
end

function Storage.FolderExists(rel)
	if not Storage.Available then return false end
	local path = Storage.Path(rel)
	if not path then return false end
	local ok, res = pcall(F.isfolder, path)
	return ok and res == true
end

function Storage.FileExists(rel)
	if not Storage.Available then return false end
	local path = Storage.Path(rel)
	if not path then return false end
	local ok, res = pcall(F.isfile, path)
	return ok and res == true
end

function Storage.Read(rel)
	if not Storage.Available then return unavailable() end
	local path = Storage.Path(rel)
	if not path then return false, "invalid path" end
	if not Storage.FileExists(rel) then return false, "file not found" end
	local ok, res = pcall(F.readfile, path)
	if not ok then
		Log.error("Read failed: " .. path .. " :: " .. tostring(res))
		return false, res
	end
	return true, res
end

function Storage.Write(rel, content)
	if not Storage.Available then return unavailable() end
	local path = Storage.Path(rel)
	if not path then return false, "invalid path" end
	local parent = path:match("^(.*)/[^/]+$")
	if parent then
		local okDir, errDir = ensureAbs(parent)
		if not okDir then return false, errDir end
	end
	local ok, err = pcall(F.writefile, path, tostring(content))
	if not ok and parent then
		-- la carpeta pudo borrarse desde fuera: se revalida la cache y se reintenta una sola vez
		Storage.KnownDirs = {}
		if ensureAbs(parent) then ok, err = pcall(F.writefile, path, tostring(content)) end
	end
	if not ok then
		Log.error("Write failed: " .. path .. " :: " .. tostring(err))
		return false, err
	end
	return true
end

-- Elimina un archivo (o una carpeta si el executor expone delfolder).
function Storage.Delete(rel)
	if not Storage.Available then return unavailable() end
	local path = Storage.Path(rel)
	if not path then return false, "invalid path" end
	if Storage.FileExists(rel) then
		local ok, err = pcall(F.delfile, path)
		if not ok then Log.error("Delete failed: " .. path .. " :: " .. tostring(err)) end
		return ok, err
	end
	if Storage.FolderExists(rel) then
		if type(delfolder) == "function" then
			local ok, err = pcall(delfolder, path)
			Storage.KnownDirs = {}
			return ok, err
		end
		return false, "this executor has no delfolder; remove the folder manually"
	end
	return false, "not found"
end

-- Lista el contenido: arreglo de {Name, Path, IsFolder}, ordenado por nombre.
function Storage.List(rel)
	if not Storage.Available then return {} end
	local path = Storage.Path(rel)
	if not path then return {} end
	local ok, res = pcall(F.listfiles, path)
	if not ok or type(res) ~= "table" then return {} end
	local out = {}
	for _, p in ipairs(res) do
		p = tostring(p):gsub("\\", "/")
		local name = p:match("([^/]+)/?$")
		if name then
			local okF, isF = pcall(F.isfolder, p)
			table.insert(out, {Name = name, Path = p, IsFolder = okF and isF == true})
		end
	end
	table.sort(out, function(a, b) return a.Name:lower() < b.Name:lower() end)
	return out
end

function Storage.ReadJSON(rel, default)
	local ok, content = Storage.Read(rel)
	if not ok or content == "" then return default end
	local okJ, data = pcall(HttpService.JSONDecode, HttpService, content)
	if not okJ then
		Log.warn("Invalid JSON in " .. tostring(rel) .. " (using default)")
		return default
	end
	return data
end

function Storage.WriteJSON(rel, data)
	local okJ, json = pcall(HttpService.JSONEncode, HttpService, data)
	if not okJ then return false, json end
	return Storage.Write(rel, json)
end

-- Configuraciones nombradas: Config/<Nombre>.json (Default / Custom / Backup ...).
local function cleanName(name)
	return (tostring(name):gsub("[^%w_%-]", "_"))
end

function Storage.SaveConfig(name, data)
	name = cleanName(name)
	if name == "Custom" and Storage.FileExists("Config/Custom.json") then
		local okOld, old = Storage.Read("Config/Custom.json")
		if okOld and old ~= "" then Storage.Write("Config/Backup.json", old) end -- respaldo antes de sobrescribir
	end
	return Storage.WriteJSON("Config/" .. name .. ".json", data)
end

function Storage.GetConfig(name, default)
	return Storage.ReadJSON("Config/" .. cleanName(name) .. ".json", default)
end

Storage.Folders = {
	"", "Config", "Modules", "Modules/Local", "Modules/Imported", "Modules/BuiltIn", "Modules/Data",
	"Settings", "Themes", "Cache", "Logs",
}
Storage.DefaultFiles = {
	["Config/Default.json"] = {version = 1, controls = {}},
	["Config/Custom.json"] = {version = 1, controls = {}},
	["Config/Backup.json"] = {version = 1, controls = {}},
	["Settings/General.json"] = {version = 1},
	["Themes/Active.json"] = {version = 1},
	["Settings/Controls.json"] = {},
	["Settings/GitHubSources.json"] = {version = 1, sources = {}, favorites = {}, trusted = {}},
}

-- Migracion automatica desde PointSaveData/YARHM_Custom -------------------------------------------------------------
-- REGLAS: (1) la carpeta heredada SOLO SE LEE: nunca se borra ni se modifica; (2) un archivo que ya existe en QueenBeeH
-- nunca se sobrescribe (puede ser mas nuevo); (3) cada copia se verifica leyendola de vuelta; (4) un marcador
-- (Settings/Migration.json) se escribe solo si todo salio bien, asi no se vuelve a importar en cada arranque.
-- Storage.Migrate(true) fuerza una nueva pasada (sigue sin pisar nada).
do
	local LEGACY_MAP = { -- {patron de la ruta heredada, reemplazo}; lo que no coincide conserva la misma ruta relativa
		{"^Configs/", "Config/"},
		{"^GitHub/Cache/", "Cache/"},
		{"^GitHub/Repositories/", "Cache/Repositories/"},
		{"^GitHub/Sources%.json$", "Settings/GitHubSources.json"},
		{"^Settings/Theme%.json$", "Themes/Active.json"},
	}

	local function mapLegacy(rel)
		for _, rule in ipairs(LEGACY_MAP) do
			local out, n = rel:gsub(rule[1], rule[2])
			if n > 0 then return out end
		end
		return rel
	end

	local function walkLegacy(absFolder, rel, out, depth)
		if depth > 8 then return end
		local ok, list = pcall(F.listfiles, absFolder)
		if not ok or type(list) ~= "table" then return end
		for _, p in ipairs(list) do
			p = tostring(p):gsub("\\", "/")
			local name = p:match("([^/]+)/?$")
			if name then
				local childRel = (rel == "") and name or (rel .. "/" .. name)
				local okF, isF = pcall(F.isfolder, p)
				if okF and isF == true then
					walkLegacy(p, childRel, out, depth + 1)
				else
					table.insert(out, {abs = p, rel = childRel})
				end
			end
		end
	end

	function Storage.Migrate(force)
		local report = {Found = false, Already = false, Total = 0, Copied = 0, Skipped = 0, Failed = 0, Verified = true,
			Source = Storage.LegacyRoot}
		Storage.Migration = report
		if not Storage.Available then return report end
		if not force and Storage.FileExists(Storage.Paths.Migration) then
			report.Already = true
			return report
		end
		local okL, legacyExists = pcall(F.isfolder, Storage.LegacyRoot)
		report.Found = okL and legacyExists == true
		if report.Found then
			local files = {}
			walkLegacy(Storage.LegacyRoot, "", files, 0)
			report.Total = #files
			for _, item in ipairs(files) do
				local destRel = mapLegacy(item.rel)
				if Storage.FileExists(destRel) then
					report.Skipped = report.Skipped + 1 -- ya existe en QueenBeeH: no se pisa
				else
					local okR, content = pcall(F.readfile, item.abs)
					local verified = false
					if okR and type(content) == "string" then
						if Storage.Write(destRel, content) then
							local okB, back = Storage.Read(destRel)
							verified = okB and back == content
						end
					end
					if verified then
						report.Copied = report.Copied + 1
					else
						report.Failed = report.Failed + 1
						report.Verified = false
						Log.warn("Migration: could not copy '" .. item.rel .. "'")
					end
				end
			end
			Log.info(string.format("Migration from %s: %d found, %d copied, %d kept, %d failed",
				Storage.LegacyRoot, report.Total, report.Copied, report.Skipped, report.Failed))
		end
		if report.Failed == 0 then
			Storage.WriteJSON(Storage.Paths.Migration, {
				version = 1, from = QBH.LegacyRoot, at = os.time(), found = report.Found,
				copied = report.Copied, skipped = report.Skipped,
			})
		end
		return report
	end
end

-- Crea la estructura completa (sin pisar archivos existentes), migra lo heredado y escribe los archivos por defecto.
-- Si no hay API de archivos, lo informa.
function Storage.Init()
	if not Storage.Available then
		Log.warn("Persistent storage unavailable; settings will NOT be saved. Missing: " .. table.concat(QBH.Missing, ", "))
		return false
	end
	for _, folder in ipairs(Storage.Folders) do
		local ok, err = Storage.CreateFolder(folder)
		if not ok then
			Storage.Available = false
			Log.error("Could not create folder '" .. folder .. "': " .. tostring(err))
			return false
		end
	end
	Storage.Ready = true -- Read/Write ya pueden usarse (la migracion los necesita)
	QBH.Safe("migration", Storage.Migrate) -- un fallo de migracion nunca bloquea el arranque
	for rel, default in pairs(Storage.DefaultFiles) do
		if not Storage.FileExists(rel) then Storage.WriteJSON(rel, default) end
	end
	if not Storage.FileExists(Storage.Paths.Errors) then Storage.Write(Storage.Paths.Errors, "") end
	Log.flush()
	return true
end

-- Vuelca los errores pendientes a Logs/Errors.txt (maximo ~60 KB).
function Log.flush()
	if not Storage.Ready or #Log.Pending == 0 then return end
	local okOld, old = Storage.Read(Storage.Paths.Errors)
	local text = (okOld and old or "") .. table.concat(Log.Pending, "\n") .. "\n"
	if #text > 60000 then text = text:sub(-60000) end
	if Storage.Write(Storage.Paths.Errors, text) then Log.Pending = {} end
end

-- KV: almacen clave/valor persistente (JSON). Mantiene la API de PointSave: get / set / remove / clear.
-- Sin API de archivos sigue funcionando en memoria, pero set() devuelve false (no se guardo).
function Storage.KV(rel)
	local kv = {Path = rel, Data = nil, Dirty = false}
	local function load()
		if kv.Data ~= nil then return end
		local data = Storage.ReadJSON(rel, nil)
		kv.Data = type(data) == "table" and data or {}
	end
	local queueSave = debounce(0.6, function() kv:Flush() end)
	function kv:Flush()
		if not self.Dirty then return true end
		local ok, err = Storage.WriteJSON(rel, self.Data)
		if ok then self.Dirty = false end
		return ok, err
	end
	function kv:get(key)
		load()
		return self.Data[key]
	end
	function kv:set(key, value)
		load()
		self.Data[key] = value
		self.Dirty = true
		queueSave()
		return Storage.Available
	end
	function kv:remove(key)
		load()
		self.Data[key] = nil
		self.Dirty = true
		queueSave()
	end
	function kv:clear()
		self.Data = {}
		self.Dirty = true
		queueSave()
	end
	function kv:keys()
		load()
		local out = {}
		for k in pairs(self.Data) do table.insert(out, k) end
		table.sort(out)
		return out
	end
	table.insert(QBH.FlushHooks, function() kv:Flush() end)
	return kv
end

-- Compatibilidad con modulos escritos para PointSave: PointSave.new(namespace) -> Settings/<namespace>.json
local PointSave = {}
function PointSave.new(namespace)
	return Storage.KV("Settings/" .. cleanName(namespace) .. ".json")
end
QBH.PointSave = PointSave

local FloatingStore = Storage.KV(Storage.Paths.Controls) -- posiciones/tamanos de botones flotantes
QBH.Settings = Storage.KV(Storage.Paths.General)

-- Config: persistencia de controles ------------------------------------------------
-- Cada control tiene un id unico (modulo + pestana + seccion + nombre + indice) para que dos modulos
-- distintos nunca compartan estado. Se guarda en Config/Custom.json (respaldo en Backup.json).
local Config = {Data = {version = 1, controls = {}}, Defaults = {}, Loaded = false, BackedUp = false, DefaultsDirty = false}
QBH.Config = Config

function Config.MakeId(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, (tostring((select(i, ...))):gsub("::", ":")))
	end
	return table.concat(parts, "::")
end

function Config.Load()
	local data = Storage.GetConfig("Custom", nil)
	if type(data) == "table" and type(data.controls) == "table" then
		Config.Data = data
	else
		Config.Data = {version = 1, controls = {}}
	end
	Config.Loaded = true
	return Config.Data
end

function Config.Has(id)
	return Config.Data.controls[id] ~= nil
end

function Config.Get(id, default)
	local raw = Config.Data.controls[id]
	if raw == nil then return default end
	local ok, value = pcall(Util.decode, raw)
	if ok and value ~= nil then return value end
	return default
end

function Config.Save()
	if not Storage.Available then return false, "persistent storage unavailable" end
	if not Config.BackedUp then -- un respaldo por sesion antes de la primera escritura
		Config.BackedUp = true
		local okOld, old = Storage.Read("Config/Custom.json")
		if okOld and old ~= "" then Storage.Write("Config/Backup.json", old) end
	end
	Config.Data.savedAt = os.time()
	local ok, err = Storage.WriteJSON("Config/Custom.json", Config.Data)
	if Config.DefaultsDirty then
		if Storage.WriteJSON("Config/Default.json", {version = 1, controls = Config.Defaults}) then
			Config.DefaultsDirty = false
		end
	end
	return ok, err
end

local queueConfigSave = debounce(1, function() Config.Save() end)
function Config.QueueSave() queueConfigSave() end
table.insert(QBH.FlushHooks, function() Config.Save() end)

function Config.Set(id, value)
	if value == nil then
		Config.Data.controls[id] = nil
	else
		local ok, encoded = pcall(Util.encode, value)
		if not ok then
			Log.warn("Config.Set(" .. tostring(id) .. "): " .. tostring(encoded))
			return false
		end
		Config.Data.controls[id] = encoded
	end
	Config.QueueSave()
	return Storage.Available
end

function Config.Remove(id)
	Config.Data.controls[id] = nil
	Config.QueueSave()
end

-- Borra todos los valores de un modulo (ids que empiezan por "<moduleId>::").
function Config.RemoveModule(moduleId)
	local prefix = tostring(moduleId) .. "::"
	for id in pairs(Config.Data.controls) do
		if id:sub(1, #prefix) == prefix then Config.Data.controls[id] = nil end
	end
	Config.QueueSave()
end

function Config.RegisterDefault(id, value)
	if Config.Defaults[id] ~= nil then return end
	local ok, encoded = pcall(Util.encode, value)
	if ok then
		Config.Defaults[id] = encoded
		Config.DefaultsDirty = true
		Config.QueueSave()
	end
end

function Config.ResetToDefault(id)
	local raw = Config.Defaults[id]
	Config.Data.controls[id] = raw
	Config.QueueSave()
	if raw == nil then return nil end
	local ok, value = pcall(Util.decode, raw)
	return ok and value or nil
end

-- Theme ----------------------------------------------------------------------------
local Theme = {Listeners = {}}
QBH.Theme = Theme

-- Tema por defecto de QueenBee H: negro grafito + oro metalico (los valores vienen de QBH.Palette, Parte 1).
Theme.Default = {
	font = Enum.Font.Montserrat,
	textColor = QBH.Palette.Text,
	accentColor = QBH.Palette.Gold,
	primaryColor = QBH.Palette.Graphite2,
	secondaryColor = QBH.Palette.Graphite,

	backgroundColorCSQ = QBH.Palette.DarkSeq,
	strokeColorCSQ = QBH.Palette.GoldMetal,
}

local function mergeTheme(t)
	local out = {}
	for k, v in pairs(Theme.Default) do out[k] = v end
	if type(t) == "table" then
		for k, v in pairs(t) do
			if v ~= nil then out[k] = v end
		end
	end
	return out
end

Theme.colors = mergeTheme(nil)
QBH.Env.QBH_THEME = Theme.colors
Theme.Store = Storage.KV(Storage.Paths.Theme)

function Theme.get() return Theme.colors end
function Theme.set(t)
	Theme.colors = mergeTheme(t)
	QBH.Env.QBH_THEME = Theme.colors
end
function Theme.onChanged(fn) table.insert(Theme.Listeners, fn) end

-- Theme Manager: aplica los colores a todo objeto marcado con un StringValue "themedColor".
local themeLists = {}
for _, key in ipairs({"textColor", "accentColor", "primaryColor", "secondaryColor", "backgroundColorCSQ", "strokeColorCSQ"}) do
	themeLists[key] = {arr = {}, set = {}}
end

local function themeAdd(key, obj, added)
	local list = themeLists[key]
	if obj and not list.set[obj] then
		list.set[obj] = true
		table.insert(list.arr, obj)
		if added then
			local bucket = added[key]
			if not bucket then
				bucket = {}
				added[key] = bucket
			end
			table.insert(bucket, obj)
		end
	end
end

local function paintObject(obj, color)
	if obj:IsA("UIStroke") then
		obj.Color = color
	else
		obj.BackgroundColor3 = color
	end
end

-- Pinta UN objeto segun el tipo de color (lo usan updateColor y el registro incremental de objetos nuevos).
local function paintOne(colorType, obj, color)
	if colorType == "textColor" then
		obj.TextColor3 = color
	elseif colorType == "backgroundColorCSQ" or colorType == "strokeColorCSQ" then
		obj.Color = color
	else
		paintObject(obj, color)
	end
end

local ThemeManager = {colors = Theme.colors}
Theme.Manager = ThemeManager

-- Registra los objetos tematizados de "gui". Devuelve los que eran nuevos, agrupados por tipo de color.
function ThemeManager:sortObjects(gui)
	local added = {}
	for _, obj in ipairs(gui:GetDescendants()) do
		local tag = obj:FindFirstChild("themedColor")
		if tag and tag:IsA("StringValue") then
			local kind = tag.Value
			if kind == "primaryColor" or kind == "secondaryColor" or kind == "accentColor" then
				themeAdd(kind, obj, added)
			elseif kind == "backgroundColorCSQ" then
				local gradient = obj:FindFirstChildWhichIsA("UIGradient")
				if gradient then themeAdd("backgroundColorCSQ", gradient, added) end
			else
				Log.warn("Unknown themedColor '" .. tostring(kind) .. "' on " .. obj.Name)
			end
		end
		-- Solo se re-colorea el texto que ya es blanco o del color de texto de la marca: asi se conservan los rojos de
		-- advertencia, el dorado de los titulos y los acentos.
		if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
			local tc = obj.TextColor3
			if tc == Color3.new(1, 1, 1) or tc == QBH.Palette.Text then themeAdd("textColor", obj, added) end
		end
		if obj:IsA("UIStroke") then
			local gradient = obj:FindFirstChildWhichIsA("UIGradient")
			if gradient then themeAdd("strokeColorCSQ", gradient, added) end
		end
	end
	return added
end

function ThemeManager:updateColor(colorType, newColor)
	if colorType == "font" then
		return -- desactivado: cambiar la fuente rompe los tamanos de texto
	end
	local list = themeLists[colorType]
	if not list then return end
	for i = #list.arr, 1, -1 do
		local obj = list.arr[i]
		if not obj.Parent then -- objeto destruido: se retira de la lista
			list.set[obj] = nil
			table.remove(list.arr, i)
		else
			paintOne(colorType, obj, newColor)
		end
	end
end

function ThemeManager:setColorTable(t)
	Theme.set(t)
	ThemeManager.colors = Theme.colors
end

function ThemeManager:init(gui)
	ThemeManager:sortObjects(gui)
	for colorKey, color in pairs(Theme.colors) do
		local ok, err = pcall(function() ThemeManager:updateColor(colorKey, color) end)
		if not ok then Log.warn("Theme update '" .. tostring(colorKey) .. "': " .. tostring(err)) end
	end
end

-- Registra y colorea un objeto creado despues del arranque (controles nuevos, notificaciones...).
-- Solo pinta lo nuevo: antes se repintaban TODAS las listas por cada control creado.
function Theme.register(gui)
	local added = ThemeManager:sortObjects(gui)
	for colorKey, objs in pairs(added) do
		local color = Theme.colors[colorKey]
		if color ~= nil then
			for _, obj in ipairs(objs) do
				local ok, err = pcall(paintOne, colorKey, obj, color)
				if not ok then Log.warn("Theme register '" .. tostring(colorKey) .. "': " .. tostring(err)) end
			end
		end
	end
end

function Theme.apply(t)
	ThemeManager:setColorTable(t)
	ThemeManager:init(Converted["_QBH"])
	for _, fn in ipairs(Theme.Listeners) do QBH.Safe("Theme listener", fn, Theme.colors) end
end

-- Codigo de tema = base64(JSON). Mantiene el formato "Theme code" de siempre, asi que los codigos guardados siguen valiendo.
function Theme.Export()
	return Util.to_base64(https:JSONEncode(Util.encode(Theme.colors, {font = true})))
end

function Theme.Import(code)
	local ok, res = pcall(function()
		local data = Util.decode(https:JSONDecode(Util.from_base64(code)))
		assert(type(data) == "table", "the theme code is not a table")
		return data
	end)
	if not ok then return false, tostring(res) end
	Theme.apply(res)
	return true
end

function Theme.SaveCode(code) return Theme.Store:set("themeCode", code) end
function Theme.DeleteSavedCode() Theme.Store:remove("themeCode") end

function Theme.LoadSaved()
	local code = Theme.Store:get("themeCode")
	if not code then return false end
	local ok, err = Theme.Import(code)
	if not ok then Log.warn("Saved theme could not be applied: " .. tostring(err)) end
	return ok
end

-- Estado de la UI (equivale a los locals del FUNCTIONS original; lo usan las partes 5+) ----------
local States = {}
local toggleStates = {}
local rangeValueStates = {}
local AREA = Converted["_Area1"]          -- ScrollingFrame de contenido  (original: Menu.Area.Area)
local AREACONTAINER = Converted["_Area"]  -- contenedor del area         (original: Menu.Area)
local AREAModuleSelected = nil
local fBSF = Converted["_FloatingButtonSetting"]

local floatingButtonObjects = {}
local floatingButtonInvisibility = {}
local floatingButtonDraggers = {}
local floatingButtonKeybinds = {}
local floatingButtonConnections = {}
-- (original: getgenv().fBSFButton / fBSFRealButton / fBSF_ButtonDragger y el local fBSFResizeDragger)
local fBS = {ResizeDragger = nil, Button = nil, RealButton = nil, ButtonDragger = nil}

local selected = Instance.new("ObjectValue")
selected.Name = "Selected"
selected.Parent = Converted["_QBH"]

local icons = {
	info = "rbxassetid://11780939099",
	x = "rbxassetid://10002373478",
	cross = "rbxassetid://10002373478",
	check = "rbxassetid://11604833061"
}

local incomingNotif = false

-- Cierre limpio: guarda todo, desconecta eventos, libera memoria y destruye la UI (Parte 1 lo invoca al re-ejecutar).
-- (los ayudantes wipe/disconnectAny viven dentro de la funcion para no gastar locals del chunk principal)
function QBH.Destroy()
	local function wipe(t)
		if type(t) == "table" then
			for k in pairs(t) do t[k] = nil end
		end
	end
	local function disconnectAny(v)
		if typeof(v) == "RBXScriptConnection" then
			pcall(function() v:Disconnect() end)
		elseif type(v) == "table" then
			for _, inner in pairs(v) do
				if typeof(inner) == "RBXScriptConnection" then pcall(function() inner:Disconnect() end) end
			end
		end
	end
	for _, hook in ipairs(QBH.FlushHooks) do QBH.Safe("flush", hook) end
	Log.flush()
	QBH.Perf.Clear()
	for _, conn in ipairs(QBH.Connections) do
		pcall(function() conn:Disconnect() end)
	end
	QBH.Connections = {}
	QBH.ConnGroups = {}
	for _, dragger in pairs(floatingButtonDraggers) do
		if type(dragger) == "table" and dragger.Disable then pcall(dragger.Disable, dragger) end
	end
	if type(fBS.ResizeDragger) == "table" and fBS.ResizeDragger.Disable then pcall(fBS.ResizeDragger.Disable, fBS.ResizeDragger) end
	for _, c in pairs(floatingButtonConnections) do disconnectAny(c) end
	if Converted["_QBH"] then pcall(function() Converted["_QBH"]:Destroy() end) end
	-- liberar memoria: tablas de estado, listas del tema y oyentes
	wipe(States) wipe(toggleStates) wipe(rangeValueStates)
	wipe(floatingButtonObjects) wipe(floatingButtonInvisibility) wipe(floatingButtonDraggers)
	wipe(floatingButtonKeybinds) wipe(floatingButtonConnections)
	for _, list in pairs(themeLists) do
		list.arr = {}
		list.set = {}
	end
	Theme.Listeners = {}
	Storage.KnownDirs = {}
	if QBH.Env.QBH_THEME == Theme.colors then QBH.Env.QBH_THEME = nil end
	if QBH.Env.QueenBeeH == QBH then QBH.Env.QueenBeeH = nil end
end

-- [QBH] Arranque del almacenamiento: DEBE ejecutarse antes de crear cualquier control (las partes 5-8 restauran
-- valores guardados al construirse). Sin esto Config.Data estaria vacio y Config.Save sobrescribiria Config/Custom.json.
-- Aqui tambien se ejecuta la migracion automatica desde YARHM_Custom.
Storage.Init()
Config.Load()

-- ============================================================================
-- [QBH v2] PARTE 5: UI Engine I
-- Notificaciones, botones flotantes por control (arrastrar / redimensionar / bloquear / tecla), dialogos.
-- Optimizado: un solo oyente de teclado y uno de soltar-clic para todos los botones flotantes (antes uno por boton),
-- notificaciones sin sondeo por frame y registro de tema incremental.
-- ============================================================================

local FUNCTIONS = {__v = QBH.Version}
QBH.UI = FUNCTIONS

local Root = Converted["_QBH"]                        -- ScreenGui principal
local FloatingHolder = Converted["_FloatingButtons1"] -- contenedor de los botones flotantes ya creados
local FloatingTemplate = Converted["_FloatingButton"]

-- Estado compartido de botones flotantes y notificaciones (una sola tabla para no gastar locals del chunk principal).
local FB = {
	Invokers = {},   -- key -> funcion que ejecuta el control (atajos de teclado)
	Pressed = {},    -- key -> closeRipple del boton que esta pulsado ahora mismo
	Notifs = {},     -- notificaciones visibles
	InputConn = nil, -- unico InputBegan (teclas)
	ReleaseConn = nil, -- unico InputEnded (soltar clic/toque)
	GuiService = game:GetService("GuiService"),
}

-- Un solo oyente de teclado para todos los atajos de botones flotantes.
function FB.ensureInput()
	if FB.InputConn or not (UserInputService.KeyboardEnabled and UserInputService.MouseEnabled) then return end
	FB.InputConn = QBH.Track(UserInputService.InputBegan:Connect(function(inp, processed)
		if processed then return end
		for key, keycode in pairs(floatingButtonKeybinds) do
			if inp.KeyCode == keycode then
				local invoke = FB.Invokers[key]
				if invoke then QBH.Safe("keybind " .. key, invoke) end
			end
		end
	end))
end

-- Un solo oyente de "soltar" que solo avisa a los botones que estaban pulsados.
function FB.ensureRelease()
	if FB.ReleaseConn then return end
	FB.ReleaseConn = QBH.Track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			for key, release in pairs(FB.Pressed) do
				FB.Pressed[key] = nil
				release()
			end
		end
	end))
end

-- Compatibilidad con modulos que usan la tabla de utilidades (fu.getTheme(), fu.to_base64...)
FUNCTIONS.getTheme = Theme.get
FUNCTIONS.setTheme = Theme.set
FUNCTIONS.to_base64 = Util.to_base64
FUNCTIONS.from_base64 = Util.from_base64

-- Theme.register: version de la Parte 4 que ademas incluye al propio objeto "gui".
-- Registra gui y sus descendientes y colorea SOLO lo que era nuevo.
function Theme.register(gui)
	local added = {}
	local function one(obj)
		local tag = obj:FindFirstChild("themedColor")
		if tag and tag:IsA("StringValue") then
			local kind = tag.Value
			if kind == "primaryColor" or kind == "secondaryColor" or kind == "accentColor" then
				themeAdd(kind, obj, added)
			elseif kind == "backgroundColorCSQ" then
				local gradient = obj:FindFirstChildWhichIsA("UIGradient")
				if gradient then themeAdd(kind, gradient, added) end
			end
		end
		if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
			local tc = obj.TextColor3
			if tc == Color3.new(1, 1, 1) or tc == QBH.Palette.Text then themeAdd("textColor", obj, added) end
		end
		if obj:IsA("UIStroke") then
			local gradient = obj:FindFirstChildWhichIsA("UIGradient")
			if gradient then themeAdd("strokeColorCSQ", gradient, added) end
		end
	end
	one(gui)
	for _, d in ipairs(gui:GetDescendants()) do one(d) end
	for key, objs in pairs(added) do
		local color = Theme.colors[key]
		if color ~= nil then
			for _, obj in ipairs(objs) do pcall(paintOne, key, obj, color) end
		end
	end
end

-- Notificaciones ---------------------------------------------------------------
-- notification(texto, color?, icono?, duracion?)   (duracion = 4to argumento nuevo; por defecto 5 s)
function FUNCTIONS.notification(s, color, icon, duration)
	-- una notificacion nueva desplaza a las anteriores (antes: bandera global que cada notificacion sondeaba en cada frame)
	for old in pairs(FB.Notifs) do old:SetAttribute("close", true) end
	task.spawn(function()
		s = tostring(s)
		local notif = Converted["_NotificationSample"]:Clone()
		FB.Notifs[notif] = true
		notif.Parent = Root
		notif.Position = UDim2.fromScale(0.5, -0.1)
		notif.UIScale.Scale = 0.5
		notif.Visible = true
		notif.Name = s

		if typeof(color) == "Color3" then -- (el original comprobaba typeof(icon): era un error)
			notif.UIStroke.Color = color
			notif.ImageLabel.ImageColor3 = color
		end

		if icon then
			if icons[icon] then
				notif.ImageLabel.Image = icons[icon]
			elseif tonumber(icon) then
				notif.ImageLabel.Image = "rbxassetid://" .. tonumber(icon)
			else
				notif.ImageLabel.Image = icon
			end
		end

		notif.TextLabel.MaxVisibleGraphemes = 0
		notif.TextLabel.Text = s
		notif:SetAttribute("close", false)
		ts:Create(notif, TweenInfo.new(0.7, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 10)
		}):Play()

		ts:Create(notif.UIScale, TweenInfo.new(0.8, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Scale = 0.8
		}):Play()

		ts:Create(notif.TextLabel, TweenInfo.new(0.7, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			MaxVisibleGraphemes = #s
		}):Play()

		notif.Close.MouseButton1Click:Connect(function()
			notif:SetAttribute("close", true)
		end)

		local lastclock = os.clock()
		local life = tonumber(duration) or 5
		repeat task.wait(0.1) until os.clock() - lastclock > life or notif:GetAttribute("close")
		FB.Notifs[notif] = nil

		local finish = ts:Create(notif, TweenInfo.new(0.3, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, -0.1)
		})
		finish:Play()
		finish.Completed:Connect(function()
			notif:Destroy()
		end)
	end)
end
QBH.Notify = FUNCTIONS.notification

local lockMode = false
function FUNCTIONS.lockModeSet(s)
	lockMode = s
end

-- Botones flotantes ------------------------------------------------------------
-- Las claves de guardado usan item.Id (unico por modulo) cuando existe; si no, el nombre sin "_".
local function floatKey(item, buttonname)
	if type(item) == "table" and item.Id then return tostring(item.Id) end
	return (string.gsub(buttonname, "_", ""))
end

local function floatLabel(item, buttonname)
	if type(item) == "table" and item.Label then return tostring(item.Label) end
	return (string.gsub(buttonname, "_", " "))
end

-- Ejecuta la accion del control. item.Invoke (QBH) o item.Args[2] (formato ODH: funcion o tabla por nombre).
local function invokeItem(item, button, buttonname)
	if item.Invoke then
		item.Invoke(button)
	elseif typeof(item["Args"][2]) == "function" then
		item["Args"][2](button)
	else
		item["Args"][2][buttonname](button)
	end
end

local function saveFloatState(key, button, dragger)
	FloatingStore:set(key, udim2Serializer(button.Position) .. "|" .. udim2Serializer(button.Size) .. "|" .. tostring(button.Visible) .. "|" .. tostring(dragger.CanBeDragged))
end

function FUNCTIONS.closeFinetuneFB()
	if not fBS.Button then return end
	for _, b in ipairs(FloatingHolder:GetChildren()) do
		if b:IsA("TextButton") and b:FindFirstChildWhichIsA("UIScale") then
			local buttonScale = b:FindFirstChildWhichIsA("UIScale")
			ts:Create(buttonScale, TweenInfo.new(0.3), {
				Scale = 1
			}):Play()
		end
	end

	local buttonScale = fBS.Button:FindFirstChildWhichIsA("UIScale") or Instance.new("UIScale", fBS.Button)
	ts:Create(buttonScale, TweenInfo.new(0.3), {
		Scale = 0
	}):Play()
	ts:Create(fBSF, TweenInfo.new(0.3), {
		BackgroundTransparency = 1
	}):Play()
	local done = ts:Create(fBSF.ControlBarContainer.UIScale, TweenInfo.new(0.3), {
		Scale = 0
	})
	done:Play()
	done.Completed:Wait()
	if fBS.ResizeDragger then pcall(function() fBS.ResizeDragger:Disable() end) end
	if fBS.Button then fBS.Button:Destroy() end
	fBSF.Visible = false

	fBS.Button = nil
	fBS.RealButton = nil
	fBS.ButtonDragger = nil
	fBS.ResizeDragger = nil
end

function FUNCTIONS.finetuneFloatingButton(button, dragger)
	if fBS.RealButton then return end
	fBS.RealButton = button
	for _, b in ipairs(FloatingHolder:GetChildren()) do
		if b:IsA("TextButton") and b:FindFirstChildWhichIsA("UIScale") then
			local buttonScale = b:FindFirstChildWhichIsA("UIScale")
			ts:Create(buttonScale, TweenInfo.new(0.3), {
				Scale = 0
			}):Play()
		end
	end

	local finetuningButton = button:Clone()
	fBS.Button = finetuningButton
	finetuningButton.Parent = fBSF
	finetuningButton.Name = "fBSFButton"
	finetuningButton.AnchorPoint = Vector2.new(0, 0)
	finetuningButton.Position = UDim2.fromOffset(button.AbsolutePosition.X, button.AbsolutePosition.Y + FB.GuiService:GetGuiInset().Y)

	fBS.ResizeDragger = DraggableObject.new(finetuningButton, nil, nil, true)

	fBS.ButtonDragger = dragger
	local startingSize = finetuningButton.Size
	fBS.ResizeDragger.DragStarted = function()
		startingSize = finetuningButton.Size
	end
	fBS.ResizeDragger.Dragged = function(pos)
		local newSize = UDim2.fromOffset(math.clamp(startingSize.X.Offset + pos.X.Offset, 30, 500), math.clamp(startingSize.Y.Offset + pos.Y.Offset, 10, 350))
		ts:Create(finetuningButton, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = newSize
		}):Play()
		button.Size = newSize
		saveFloatState((string.gsub(button.Name, "_", "")), button, dragger)
	end
	fBS.ResizeDragger:Enable()

	fBSF.ControlBarContainer.UIScale.Scale = 0
	fBSF.BackgroundTransparency = 1
	fBSF.Visible = true
	ts:Create(fBSF, TweenInfo.new(0.3), {
		BackgroundTransparency = 0.5
	}):Play()
	ts:Create(fBSF.ControlBarContainer.UIScale, TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1
	}):Play()
	ts:Create(finetuningButton, TweenInfo.new(1, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5)
	}):Play()

	if finetuningButton.BackgroundTransparency == 1 then
		finetuningButton.Lock.TextTransparency = 0
		ts:Create(finetuningButton, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
			BackgroundTransparency = 0.5,
			TextTransparency = 0.5
		}):Play()
		ts:Create(finetuningButton.UIStroke, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
			Transparency = 0.5
		}):Play()
	end
end

function FUNCTIONS.ftToggleLock()
	if not (fBS.ButtonDragger and fBS.RealButton and fBS.Button) then return end
	if fBS.ButtonDragger.CanBeDragged then
		fBS.ButtonDragger:Disable()
		fBS.RealButton.Lock.UIScale.Scale = 1
		ts:Create(fBS.Button.Lock.UIScale, TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1
		}):Play()
	else
		fBS.ButtonDragger:Enable()
		fBS.RealButton.Lock.UIScale.Scale = 0
		ts:Create(fBS.Button.Lock.UIScale, TweenInfo.new(0.3), {
			Scale = 0
		}):Play()
	end
	saveFloatState((string.gsub(fBS.RealButton.Name, "_", "")), fBS.RealButton, fBS.ButtonDragger)
end

function FUNCTIONS.ftToggleVisibility()
	if not (fBS.ButtonDragger and fBS.RealButton and fBS.Button) then return end
	if fBS.Button.BackgroundTransparency == 0 then
		fBS.RealButton.BackgroundTransparency = 1
		fBS.RealButton.TextTransparency = 1
		fBS.RealButton.UIStroke.Transparency = 1
		fBS.RealButton.Lock.TextTransparency = 1

		ts:Create(fBS.Button, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
			BackgroundTransparency = 0.5,
			TextTransparency = 0.5
		}):Play()
		ts:Create(fBS.Button.UIStroke, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
			Transparency = 0.5
		}):Play()
	else
		fBS.RealButton.BackgroundTransparency = 0
		fBS.RealButton.TextTransparency = 0
		fBS.RealButton.UIStroke.Transparency = 0
		fBS.RealButton.Lock.TextTransparency = 0

		ts:Create(fBS.Button, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
			BackgroundTransparency = 0,
			TextTransparency = 0
		}):Play()
		ts:Create(fBS.Button.UIStroke, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), {
			Transparency = 0
		}):Play()
	end
	saveFloatState((string.gsub(fBS.RealButton.Name, "_", "")), fBS.RealButton, fBS.ButtonDragger)
end

-- Botones del panel de ajustes (en el original eran LocalScripts hijos de cada boton)
QBH.Track(Converted["_Visibility"].MouseButton1Click:Connect(function() FUNCTIONS.ftToggleVisibility() end))
QBH.Track(Converted["_Lock1"].MouseButton1Click:Connect(function() FUNCTIONS.ftToggleLock() end))
QBH.Track(Converted["_Exit"].MouseButton1Click:Connect(function() FUNCTIONS.closeFinetuneFB() end))

-- Crea (o, si ya existe, elimina) el boton flotante de un control. fromload = restaurado desde el guardado.
-- item = {Id?, Label?, Invoke? | Args = {nombre, accion}}   button = el boton original del panel
function FUNCTIONS.createFloatingButton(item, button, buttonname, fromload)
	local key = floatKey(item, buttonname)
	if not FloatingHolder:FindFirstChild(key) then
		if not fromload then
			FloatingStore:set(key, udim2Serializer(UDim2.fromOffset(125, 90)) .. "|" .. udim2Serializer(UDim2.fromOffset(200, 50)) .. "|true|true")
		end

		local newFloatingButton = FloatingTemplate:Clone()
		newFloatingButton.Parent = FloatingHolder

		newFloatingButton.Name = key
		newFloatingButton.Text = floatLabel(item, buttonname)

		newFloatingButton.BackgroundColor3 = Theme.get().primaryColor
		local themedColor = Instance.new("StringValue")
		themedColor.Name = "themedColor"
		themedColor.Value = "primaryColor"
		themedColor.Parent = newFloatingButton
		newFloatingButton.Visible = true

		newFloatingButton.Font = Enum.Font.Montserrat
		Theme.register(newFloatingButton)

		table.insert(floatingButtonObjects, newFloatingButton)
		local floatingButtonObjectSelf = newFloatingButton

		newFloatingButton.MouseButton1Click:Connect(function()
			QBH.Safe("floating button " .. key, invokeItem, item, button, buttonname)
		end)

		local ripple
		local closeRipple

		newFloatingButton.MouseButton1Down:Connect(function(x, y)
			FB.Pressed[key] = closeRipple
			FB.ensureRelease()
			ts:Create(newFloatingButton.UIScale, TweenInfo.new(0.1), {
				Scale = 0.95
			}):Play()

			ripple = newFloatingButton.Ripple:Clone()
			ripple.BackgroundColor3 = Theme.get().textColor
			ripple.Parent = newFloatingButton
			ripple.Position = UDim2.fromOffset(x - newFloatingButton.AbsolutePosition.X, (y - newFloatingButton.AbsolutePosition.Y) - FB.GuiService:GetGuiInset().Y)
			ts:Create(ripple, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				BackgroundTransparency = 0.6,
				Size = UDim2.fromOffset(50, 50)
			}):Play()
		end)

		closeRipple = function()
			if not fBS.RealButton then
				ts:Create(newFloatingButton.UIScale, TweenInfo.new(0.1), {
					Scale = 1
				}):Play()
			end

			if ripple then
				task.spawn(function()
					local rippleToRemove = ripple
					local fade = ts:Create(rippleToRemove, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
						BackgroundTransparency = 1,
						Size = UDim2.fromOffset(150, 150)
					})
					fade:Play()
					fade.Completed:Once(function()
						rippleToRemove:Destroy()
					end)
				end)
			end
		end
		-- (el "soltar" lo gestiona FB.ensureRelease: un solo oyente para todos los botones)

		local shouldBeDraggable = true
		local saved = FloatingStore:get(key)
		if not fromload then
			newFloatingButton.Position = UDim2.fromOffset(-125, 90)
		elseif saved then
			local data = tostring(saved):split("|")
			newFloatingButton.Position = udim2Serializer(data[1])
			ts:Create(newFloatingButton, TweenInfo.new(2, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {
				Size = udim2Serializer(data[2])
			}):Play()
			newFloatingButton.Visible = (data[3] == "true")
			if data[4] == "false" then
				newFloatingButton.Lock.UIScale.Scale = 1
				shouldBeDraggable = false
			end
		end

		if not fromload then
			ts:Create(newFloatingButton, TweenInfo.new(2, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(200, 50)
			}):Play()
			ts:Create(newFloatingButton, TweenInfo.new(0.7, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(125, 90)
			}):Play()
		end

		local dragger = DraggableObject.new(newFloatingButton)
		floatingButtonDraggers[key] = dragger
		if shouldBeDraggable then
			dragger:Enable()
		end
		dragger.Dragged = function(newPos)
			FloatingStore:set(key, udim2Serializer(newPos) .. "|" .. udim2Serializer(newFloatingButton.Size) .. "|" .. tostring(newFloatingButton.Visible) .. "|" .. tostring(dragger.CanBeDragged))
		end

		local holder = ClickAndHold.new(newFloatingButton)
		holder.Holded.Event:Connect(function()
			if dragger.Dragging then return end
			if ripple then
				ripple:Destroy()
			end
			FUNCTIONS.finetuneFloatingButton(floatingButtonObjectSelf, dragger)
		end)

		-- Clic derecho: asignar una tecla al boton (solo PC)
		newFloatingButton.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				FUNCTIONS.notification("Press a key to bind " .. floatLabel(item, buttonname) .. " to...")
				local keytobind
				local result
				repeat
					result = UserInputService.InputBegan:Wait()
					if result.UserInputType == Enum.UserInputType.Keyboard then keytobind = result.KeyCode end
				until keytobind

				FUNCTIONS.notification(floatLabel(item, buttonname) .. " binded to key " .. result.KeyCode.Name .. "!")
				task.wait(0.1)
				floatingButtonKeybinds[key] = keytobind
			end
		end)

		-- Atajo de teclado: un solo oyente compartido (FB.ensureInput) en vez de uno por boton
		FB.Invokers[key] = function() invokeItem(item, button, buttonname) end
		FB.ensureInput()

	else
		floatingButtonKeybinds[key] = nil
		FB.Invokers[key] = nil
		FB.Pressed[key] = nil
		if floatingButtonDraggers[key] then
			pcall(function() floatingButtonDraggers[key]:Disable() end)
			floatingButtonDraggers[key] = nil
		end
		FloatingStore:remove(key)
		task.spawn(function()
			local buttontodestroy = FloatingHolder:FindFirstChild(key)
			if not buttontodestroy then return end
			local btdtween = ts:Create(buttontodestroy, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				Size = UDim2.new(0, 0, 0, 0)
			})
			btdtween:Play()
			btdtween.Completed:Wait()
			buttontodestroy:Destroy()
		end)
	end
end

-- Registro de controles "flotables" (botones). El renderer (Parte 6) llama registerFloatable por cada boton;
-- si ese boton tenia un flotante guardado, se restaura al instante.
local floatableRegistry = {}

function FUNCTIONS.registerFloatable(item, buttonname)
	table.insert(floatableRegistry, {item = item, name = buttonname})
	local key = floatKey(item, buttonname)
	if FloatingStore:get(key) and not FloatingHolder:FindFirstChild(key) then
		FUNCTIONS.createFloatingButton(item, Instance.new("TextButton"), buttonname, true)
	end
end

function FUNCTIONS.loadFloatingButtons() -- idempotente: no alterna los que ya existen
	for _, entry in ipairs(floatableRegistry) do
		local key = floatKey(entry.item, entry.name)
		if FloatingStore:get(key) and not FloatingHolder:FindFirstChild(key) then
			FUNCTIONS.createFloatingButton(entry.item, Instance.new("TextButton"), entry.name, true)
		end
	end
end

-- Dialogos ---------------------------------------------------------------------
-- dialog(titulo, descripcion, {"Opcion 1", "Opcion 2"}) y luego waitfordialog() devuelve la opcion elegida.
function FUNCTIONS.dialog(title, description, buttons)
	local dialog = Converted["_Dialog"]
	dialog.DialogTitle.Text = title
	dialog.DialogDesc.Text = description

	for _, v in ipairs(dialog.Options:GetChildren()) do
		if v:IsA("TextButton") and v.Name ~= "OptionPlaceholder" then v:Destroy() end
	end
	for _, name in ipairs(buttons) do
		local newButton = dialog.Options.OptionPlaceholder:Clone()

		newButton.Visible = true
		newButton.Name = name
		newButton.Text = name
		newButton.Parent = dialog.Options
		newButton.MouseButton1Click:Connect(function()
			dialog.OnSelect:Fire(newButton.Name)
		end)
	end

	dialog.Size = UDim2.fromOffset(0, 147) -- el original asumia este estado inicial; aqui se fuerza
	dialog.UIScale.Scale = 0
	dialog.Visible = true
	ts:Create(dialog, TweenInfo.new(1.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(313, 147)
	}):Play()

	ts:Create(dialog.UIScale, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1
	}):Play()
end

function FUNCTIONS.closedialog()
	local dialog = Converted["_Dialog"]
	ts:Create(dialog, TweenInfo.new(1.1, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(0, 147)
	}):Play()

	local hide = ts:Create(dialog.UIScale, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 0
	})
	hide:Play()
	hide.Completed:Once(function()
		dialog.Visible = false
	end)
end

function FUNCTIONS.waitfordialog()
	return Converted["_Dialog"].OnSelect.Event:Wait()
end

-- Atajo: pregunta de confirmacion. Devuelve el texto de la opcion elegida.
function FUNCTIONS.ask(title, description, options)
	FUNCTIONS.dialog(title, description, options)
	local choice = FUNCTIONS.waitfordialog()
	FUNCTIONS.closedialog()
	return choice
end

-- ============================================================================
-- [QBH v2] PARTE 6: Component Renderer + ODH Compatibility Layer
-- (reemplaza el "loader" original, lineas 2265-2645: en vez de reconstruir la pagina al elegir un modulo,
--  cada pestana tiene su propia pagina persistente y sus controles conservan estado y referencia)
--
-- Flujo:  shared.CreateTab -> tab:AddSection -> section:AddToggle/AddSlider/... -> Component Renderer
--         -> control visual -> callback (con persistencia en Config por id unico de control)
-- v2: el arrastre solo mantiene conexiones mientras se arrastra, los atajos de teclado de los Keybind comparten UN oyente,
--     las animaciones del panel pasan por QBH.Perf.Tween y cada control libera sus conexiones al destruirse.
-- ============================================================================

local Adapter = {Tabs = {}, ByName = {}, Listeners = {}, CurrentModuleId = "External", Selected = nil, Keybinds = {}, KeybindConn = nil}
QBH.Adapter = Adapter

local API = {Name = QBH.Name, Version = QBH.Version, __qbh = true}
QBH.API = API

-- Utilidades locales del renderer --------------------------------------------------
local function mk(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do obj[k] = v end
	if parent then obj.Parent = parent end
	return obj
end

local function tag(obj, kind) mk("StringValue", {Name = "themedColor", Value = kind}, obj) end
local function corner(obj, r) return mk("UICorner", {CornerRadius = UDim.new(0, r or 8)}, obj) end
local function colors() return Theme.get() end
local function clampNum(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function toColor3(v)
	if typeof(v) == "Color3" then return v end
	if type(v) == "string" then
		local hex = v:gsub("^#", "")
		if #hex == 3 then hex = hex:gsub(".", "%0%0") end
		if #hex == 6 and hex:match("^%x+$") then
			return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
		end
	end
	return nil
end

local function toHex(c)
	return string.format("#%02X%02X%02X", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

-- Imagenes que siguen al color de acento del tema
local accentImages = setmetatable({}, {__mode = "k"})
Theme.onChanged(function(c)
	for img in pairs(accentImages) do
		if img.Parent then img.ImageColor3 = c.accentColor end
	end
end)

-- InputObject.Position y GuiObject.AbsolutePosition comparten espacio (el inset de la barra superior ya esta descontado en ambos),
-- asi que NO hay que sumarlo: sumarlo desplazaba el cursor del colorpicker ~36 px respecto al dedo/raton.
-- Por si algun cliente se comporta distinto, en cada pulsacion se comprueba que el punto caiga dentro del objeto pulsado
-- (si no, se prueba con +-inset y se recuerda la correccion).
local yShift = 0
local function calibrateInput(gui, pos)
	local inset = FB.GuiService:GetGuiInset().Y
	if inset == 0 then return end
	local ap, as = gui.AbsolutePosition, gui.AbsoluteSize
	local function inside(y) return y >= ap.Y - 2 and y <= ap.Y + as.Y + 2 end
	if inside(pos.Y + yShift) then return end
	for _, candidate in ipairs({0, inset, -inset}) do
		if inside(pos.Y + candidate) then
			yShift = candidate
			return
		end
	end
end
local function inputGuiPos(pos)
	return Vector2.new(pos.X, pos.Y + yShift)
end

-- Arrastre generico (mouse y tactil). onMove recibe la posicion del input.
-- Solo la conexion de "pulsar" vive siempre; las de mover y soltar existen unicamente mientras se arrastra
-- (antes: 2 conexiones globales por cada slider/colorpicker, activas aunque nadie estuviera arrastrando).
local function bindDrag(gui, onMove, onStart, onEnd)
	local dragging = false
	local moveConn, endConn
	local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	local function release()
		if moveConn then
			QBH.Untrack(moveConn)
			moveConn = nil
		end
		if endConn then
			QBH.Untrack(endConn)
			endConn = nil
		end
	end
	local function stop()
		if not dragging then return end
		dragging = false
		release()
		if onEnd then onEnd() end
	end
	local begin = QBH.Track(gui.InputBegan:Connect(function(input)
		if not isPress(input) then return end
		dragging = true
		if onStart then onStart() end
		onMove(input.Position)
		if not moveConn then
			moveConn = QBH.Track(UserInputService.InputChanged:Connect(function(i)
				if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
					onMove(i.Position)
				end
			end))
			endConn = QBH.Track(UserInputService.InputEnded:Connect(function(i)
				if dragging and isPress(i) then stop() end
			end))
		end
	end))
	-- el segundo elemento permite soltar las conexiones dinamicas si el control se destruye a mitad de arrastre
	return {begin, {Disconnect = function()
		dragging = false
		release()
	end}}
end

-- Popups (dropdown y colorpicker): un solo popup abierto a la vez, se cierra al tocar fuera ---------------
local dropdownFrame = Converted["_DropdownFrameSample"]
local dropdownScroll = dropdownFrame.ScrollingFrame
dropdownFrame.ZIndex = 91

local blocker = mk("TextButton", {
	Name = "PopupBlocker", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1), ZIndex = 90, Visible = false
}, Root)

local openPopup = nil
local popupToken = 0

local function closePopup()
	if openPopup then
		local p = openPopup
		openPopup = nil
		blocker.Visible = false
		p.close()
	end
end
blocker.MouseButton1Click:Connect(closePopup)

local function placePopup(frame, anchor, w, h)
	local cam = workspace.CurrentCamera
	local viewport = cam and cam.ViewportSize or Vector2.new(800, 600)
	local ap, as = anchor.AbsolutePosition, anchor.AbsoluteSize
	local x = clampNum(ap.X + as.X / 2, w / 2 + 4, viewport.X - w / 2 - 4)
	local y = ap.Y + as.Y + 4
	if y + h > viewport.Y - 4 then y = math.max(4, ap.Y - h - 4) end
	frame.Position = UDim2.fromOffset(x, y)
end

local function openDropdown(anchor, getItems, onPick)
	closePopup()
	popupToken += 1
	for _, v in ipairs(dropdownScroll:GetChildren()) do
		if v:IsA("TextButton") and v.Name ~= "Sample" then v:Destroy() end
	end

	local items = getItems()
	if type(items) ~= "table" then items = {} end
	if #items == 0 then items = {"(empty)"} end
	for _, v in ipairs(items) do
		local b = dropdownScroll.Sample:Clone()
		b.Name = tostring(v)
		b.Text = tostring(v)
		b.Visible = true
		b.Parent = dropdownScroll
		b.MouseButton1Click:Connect(function()
			closePopup()
			if v ~= "(empty)" then onPick(v) end
		end)
	end

	local w = math.max(108, anchor.AbsoluteSize.X)
	local h = clampNum(#items * 38 + 4, 44, 239)
	placePopup(dropdownFrame, anchor, w, h)
	dropdownFrame.Size = UDim2.fromOffset(w / 2, 0)
	dropdownFrame.Visible = true
	blocker.Visible = true
	QBH.Perf.Tween(dropdownFrame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(w, h)})

	local token = popupToken
	openPopup = {close = function()
		local t = QBH.Perf.Tween(dropdownFrame, TweenInfo.new(0.1, Enum.EasingStyle.Circular, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(w / 2, 0)})
		if t then
			t.Completed:Once(function()
				if popupToken == token then dropdownFrame.Visible = false end
			end)
		elseif popupToken == token then
			dropdownFrame.Visible = false -- sin animacion (panel cerrado o demasiados tweens)
		end
	end}
end

-- Colorpicker (popup compartido: cuadro SV + barra de matiz + hex) ----------------------------------------
local ColorUI = nil
local function getColorUI()
	if ColorUI then return ColorUI end
	local ui = {h = 0, s = 0, v = 1, target = nil}

	local frame = mk("Frame", {
		Name = "ColorPopup", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(200, 190),
		BackgroundColor3 = colors().primaryColor, BorderSizePixel = 0, Visible = false, ZIndex = 91, Active = true
	}, Root)
	corner(frame, 10)
	tag(frame, "primaryColor")
	mk("UIStroke", {Color = QBH.Palette.Gold, Thickness = 1.5, Transparency = 0.3}, frame)

	local sv = mk("Frame", {
		Name = "SV", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 120),
		BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 0, 0), Active = true
	}, frame)
	corner(sv, 6)
	local white = mk("Frame", {Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1)}, sv)
	corner(white, 6)
	mk("UIGradient", {Transparency = NumberSequence.new{NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)}}, white)
	local black = mk("Frame", {Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0)}, sv)
	corner(black, 6)
	mk("UIGradient", {Rotation = 90, Transparency = NumberSequence.new{NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0)}}, black)
	local cursor = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1}, sv)
	corner(cursor, 5)
	mk("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 2}, cursor)

	local hue = mk("Frame", {
		Name = "Hue", Position = UDim2.fromOffset(8, 136), Size = UDim2.new(1, -16, 0, 14),
		BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), Active = true
	}, frame)
	corner(hue, 7)
	mk("UIGradient", {Color = ColorSequence.new{
		ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
		ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
		ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)),
		ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
		ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)),
		ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1)),
	}}, hue)
	local hueCursor = mk("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 20), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0
	}, hue)
	corner(hueCursor, 3)
	mk("UIStroke", {Color = Color3.new(0, 0, 0), Thickness = 1}, hueCursor)

	local hex = mk("TextBox", {
		Position = UDim2.fromOffset(8, 158), Size = UDim2.new(1, -16, 0, 24), BackgroundColor3 = colors().secondaryColor,
		BorderSizePixel = 0, Font = Enum.Font.Montserrat, TextSize = 13, TextColor3 = QBH.Palette.Text,
		PlaceholderText = "#RRGGBB", Text = "", ClearTextOnFocus = false
	}, frame)
	corner(hex, 6)
	tag(hex, "secondaryColor")
	Theme.register(frame)

	local function refresh()
		sv.BackgroundColor3 = Color3.fromHSV(ui.h, 1, 1)
		cursor.Position = UDim2.fromScale(ui.s, 1 - ui.v)
		hueCursor.Position = UDim2.fromScale(ui.h, 0.5)
		hex.Text = toHex(Color3.fromHSV(ui.h, ui.s, ui.v))
	end
	local function push()
		refresh()
		if ui.target and ui.target.Alive then
			ui.target:SetRGBValue(Color3.fromHSV(ui.h, ui.s, ui.v), false, true)
		end
	end

	local svFresh = false
	bindDrag(sv, function(pos)
		if svFresh then
			svFresh = false
			calibrateInput(sv, pos)
		end
		local p, s = sv.AbsolutePosition, sv.AbsoluteSize
		local g = inputGuiPos(pos)
		ui.s = clampNum((g.X - p.X) / math.max(1, s.X), 0, 1)
		ui.v = 1 - clampNum((g.Y - p.Y) / math.max(1, s.Y), 0, 1)
		push()
	end, function() svFresh = true end)
	bindDrag(hue, function(pos)
		local p, s = hue.AbsolutePosition, hue.AbsoluteSize
		ui.h = clampNum((pos.X - p.X) / math.max(1, s.X), 0, 0.999)
		push()
	end)
	hex.FocusLost:Connect(function()
		local c = toColor3(hex.Text)
		if c then
			ui.h, ui.s, ui.v = c:ToHSV()
			push()
		else
			refresh()
		end
	end)

	function ui.load(c)
		ui.h, ui.s, ui.v = c:ToHSV()
		refresh()
	end
	ui.frame = frame
	ColorUI = ui
	return ui
end

local function openColorPicker(anchor, ctrl)
	closePopup()
	popupToken += 1
	local ui = getColorUI()
	ui.target = ctrl
	ui.load(ctrl.Value or Color3.new(1, 1, 1))
	placePopup(ui.frame, anchor, 200, 190)
	ui.frame.Visible = true
	blocker.Visible = true
	openPopup = {frame = ui.frame, close = function()
		ui.frame.Visible = false
		ui.target = nil
	end}
end

-- Control base ---------------------------------------------------------------------------
local Control = {}
Control.__index = Control
Control.__call = function(self, ...)
	if self._call then return self._call(self, ...) end
end

local function fire(ctrl, ...)
	if ctrl.Callback then
		QBH.Safe(ctrl.Tab.Name .. " > " .. ctrl.Name, ctrl.Callback, ...)
	end
end

-- Al restaurar valores guardados se llama al callback (en diferido, para que el modulo termine de cargar).
-- Se puede desactivar con QBH.Settings:set("restoreFiresCallbacks", false).
local function deferFire(ctrl, ...)
	if QBH.Settings:get("restoreFiresCallbacks") == false then return end
	local args = table.pack(...)
	task.defer(function()
		if ctrl.Alive then fire(ctrl, table.unpack(args, 1, args.n)) end
	end)
end

-- Un solo oyente de teclado para todos los controles Keybind (antes: uno por control).
function Adapter.ensureKeybindInput()
	if Adapter.KeybindConn then return end
	Adapter.KeybindConn = QBH.Track(UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		for ctrl in pairs(Adapter.Keybinds) do
			if ctrl.Alive and ctrl.Enabled and ctrl.Key and input.KeyCode == ctrl.Key and not ctrl.IsCapturing() then
				fire(ctrl)
			end
		end
	end))
end

-- Las conexiones de cada control se agrupan por modulo dueno (QBH.DisconnectGroup(ownerId) las suelta de golpe).
function Control:_track(conn)
	table.insert(self.Conns, QBH.Track(conn, self.Tab and self.Tab.OwnerId))
	return conn
end

function Control:GetValue() return self.Value end

function Control:SetValue(...)
	if self._set then return self._set(...) end
end

function Control:SetVisible(on)
	self.Visible = on and true or false
	self.Holder.Visible = self.Visible
end

function Control:SetEnabled(on)
	self.Enabled = on and true or false
	if not self._shield then
		self._shield = mk("TextButton", {
			Name = "Shield", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), ZIndex = 5, Visible = false
		}, self.Holder)
		corner(self._shield, 8)
	end
	self._shield.Visible = not self.Enabled
end

function Control:Destroy()
	if not self.Alive then return end
	self.Alive = false
	Adapter.Keybinds[self] = nil
	for _, c in ipairs(self.Conns) do QBH.Untrack(c) end -- desconecta y retira de la lista global (sin fugas)
	if self.Folder and self.Folder.Alive then self.Folder:Destroy() end
	if ColorUI and ColorUI.target == self then closePopup() end
	local list = self.Section.Controls
	local i = table.find(list, self)
	if i then table.remove(list, i) end
	if self.Holder then self.Holder:Destroy() end
end

-- Section (y Folder: mismo conjunto de metodos Add*) ---------------------------------------
local Sec = {}
Sec.__index = Sec

function Sec:_new(kind, name)
	name = tostring(name)
	local holder = mk("Frame", {
		Name = "Holder", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = #self.Controls + 1
	}, self.Content)
	local key = kind .. "|" .. name
	self.Counts[key] = (self.Counts[key] or 0) + 1
	local ctrl = setmetatable({
		Kind = kind, Name = name, Section = self, Tab = self.Tab, Holder = holder,
		Alive = true, Enabled = true, Visible = true, Conns = {},
	}, Control)
	-- id unico: modulo :: pestana :: seccion :: tipo :: nombre :: indice  (dos modulos nunca comparten estado)
	ctrl.Id = Config.MakeId(self.Tab.OwnerId, self.Tab.Name, self.IdPath, kind, name, self.Counts[key])
	table.insert(self.Controls, ctrl)
	task.defer(function()
		if ctrl.Alive and holder.Parent then Theme.register(holder) end
	end)
	return ctrl
end

local function clone(templateKey, ctrl)
	local f = Converted[templateKey]:Clone()
	f.Visible = true
	f.Parent = ctrl.Holder
	return f
end

local function makeFloatable(ctrl, gui, invoke)
	local item = {Id = ctrl.Id, Label = ctrl.Name, Invoke = invoke}
	local hold = ClickAndHold.new(gui, 0.5)
	hold.Holded.Event:Connect(function()
		FUNCTIONS.createFloatingButton(item, gui, ctrl.Name)
	end)
	FUNCTIONS.registerFloatable(item, ctrl.Name)
end

-- Label (text, allow_edit) ---------------------------------------------------------------
function Sec:AddLabel(text, allow_edit)
	local ctrl = self:_new("Label", text)
	local label = mk("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(text), TextWrapped = true, RichText = true, Font = Enum.Font.Montserrat, TextSize = 14,
		TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left
	}, ctrl.Holder)
	ctrl.Value = tostring(text)
	ctrl.Label = label
	ctrl._set = function(t)
		ctrl.Value = tostring(t)
		label.Text = ctrl.Value
	end
	return ctrl
end

-- Paragraph (title, description, allow_edit) -------------------------------------------------
function Sec:AddParagraph(title, description, allow_edit)
	local ctrl = self:_new("Paragraph", title)
	local box = mk("Frame", {
		BackgroundColor3 = colors().primaryColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y
	}, ctrl.Holder)
	corner(box, 8)
	tag(box, "primaryColor")
	mk("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, box)
	mk("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, box)
	local t = mk("TextLabel", {
		LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(title), TextWrapped = true, RichText = true, Font = Enum.Font.GothamBold, TextSize = 14,
		TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left
	}, box)
	local d = mk("TextLabel", {
		LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(description or ""), TextWrapped = true, RichText = true, Font = Enum.Font.Gotham, TextSize = 13,
		TextTransparency = 0.2, TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left
	}, box)
	ctrl.Value = tostring(description or "")
	ctrl._set = function(text)
		ctrl.Value = tostring(text)
		d.Text = ctrl.Value
	end
	function ctrl:SetTitle(text) t.Text = tostring(text) end
	return ctrl
end

-- Toggle (name, callback)  -> el control es invocable: ctrl() alterna el estado y llama al callback ----------
function Sec:AddToggle(name, callback, default)
	local ctrl = self:_new("Toggle", name)
	ctrl.Callback = callback
	default = default == true
	local frame = clone("_Toggle", ctrl)
	frame.TextLabel.Text = ctrl.Name
	frame.TextLabel.Font = Enum.Font.Montserrat
	local toggler = frame.Frame.Frame.Toggler
	local img = toggler.ImageLabel
	accentImages[img] = true
	img.ImageColor3 = colors().accentColor
	toggler.Parent.BackgroundColor3 = colors().primaryColor
	tag(toggler.Parent, "primaryColor")

	local function render(state, animate)
		local pos = UDim2.fromScale(state and 0.7 or 0.3, 0.5)
		if animate then
			QBH.Perf.Tween(toggler, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {Position = pos})
		else
			toggler.Position = pos
		end
		img.Image = state and "rbxassetid://5959696880" or "rbxassetid://10002373478"
	end
	local function set(state, silent)
		state = state and true or false
		ctrl.Value = state
		render(state, true)
		Config.Set(ctrl.Id, state)
		if not silent then fire(ctrl, state) end
	end

	ctrl.Value = default
	Config.RegisterDefault(ctrl.Id, default)
	local saved = Config.Get(ctrl.Id, default)
	if type(saved) ~= "boolean" then saved = default end
	ctrl.Value = saved
	render(saved, false)

	ctrl._set = set
	function ctrl:Toggle() set(not ctrl.Value) end
	ctrl._call = function() ctrl:Toggle() end
	ctrl:_track(toggler.MouseButton1Click:Connect(function() ctrl:Toggle() end))
	makeFloatable(ctrl, toggler, function() ctrl:Toggle() end)
	if saved then deferFire(ctrl, true) end
	return ctrl
end

-- Slider (name, min, max, default, callback) -------------------------------------------------
function Sec:AddSlider(name, min, max, default, callback)
	local ctrl = self:_new("Slider", name)
	ctrl.Callback = callback
	min = tonumber(min) or 0
	max = tonumber(max) or 100
	if max < min then min, max = max, min end
	if max == min then max = min + 1 end
	default = clampNum(tonumber(default) or min, min, max)
	local isInt = (min % 1 == 0) and (max % 1 == 0) and (default % 1 == 0)
	local step = isInt and 1 or 10 ^ math.floor(math.log10((max - min) / 100))
	local function snap(v)
		v = clampNum(tonumber(v) or default, min, max)
		v = math.round(v / step) * step
		return clampNum(tonumber(string.format("%.6g", v)), min, max)
	end

	local frame = clone("_Range", ctrl)
	frame.TextLabel.Text = ctrl.Name
	frame.TextLabel.Font = Enum.Font.Montserrat
	local track = frame.Frame.Track
	track.Ball.BackgroundColor3 = colors().accentColor
	track.BackgroundColor3 = colors().primaryColor
	tag(track.Ball, "accentColor")
	tag(track, "primaryColor")

	local function render(v)
		local frac = (v - min) / (max - min)
		track.Ball.Size = UDim2.new(lrp(0.06, 1, frac), 0, 1, 0)
		local text = tostring(v)
		track.Ball.BallProgress.Text = text
		track.TrackProgress.Text = text
		local inBall = frac > 0.5
		track.Ball.BallProgress.TextTransparency = inBall and 0 or 1
		track.Ball.BallProgress.TextStrokeTransparency = inBall and 0 or 1
		track.TrackProgress.TextTransparency = inBall and 1 or 0
		track.TrackProgress.TextStrokeTransparency = inBall and 1 or 0
	end
	local function set(v, silent)
		v = snap(v)
		local changed = v ~= ctrl.Value
		ctrl.Value = v
		render(v)
		Config.Set(ctrl.Id, v)
		if changed and not silent then fire(ctrl, v) end
		return v
	end

	ctrl.Value = default
	Config.RegisterDefault(ctrl.Id, default)
	local saved = Config.Get(ctrl.Id, default)
	saved = type(saved) == "number" and snap(saved) or default
	ctrl.Value = saved
	render(saved)

	ctrl._set = function(v) return set(v, false) end
	ctrl.Min, ctrl.Max = min, max

	ctrl.Drag = bindDrag(frame.Frame, function(pos)
		local p, s = track.AbsolutePosition, track.AbsoluteSize
		-- el borde derecho de la bola sigue al dedo/cursor
		local frac = clampNum((pos.X - p.X) / math.max(1, s.X), 0.06, 1)
		set(min + ((frac - 0.06) / 0.94) * (max - min), false)
	end, function()
		ctrl.Tab.Page.ScrollingEnabled = false
	end, function()
		ctrl.Tab.Page.ScrollingEnabled = true
	end)
	for _, c in ipairs(ctrl.Drag) do table.insert(ctrl.Conns, c) end
	if saved ~= default then deferFire(ctrl, saved) end
	return ctrl
end

-- Colorpicker (name, default_color, callback) ------------------------------------------------
function Sec:AddColorpicker(name, default_color, callback)
	local ctrl = self:_new("Colorpicker", name)
	ctrl.Callback = callback
	local default = toColor3(default_color) or Color3.new(1, 1, 1)
	local frame = clone("_Dropdown", ctrl)
	frame.TextLabel.Text = ctrl.Name
	local swatch = frame.Frame
	swatch.Text = ""
	mk("UIStroke", {Color = QBH.Palette.Gold, Transparency = 0.4, Thickness = 1}, swatch)

	function ctrl:SetRGBValue(c, silent, fromPopup)
		c = toColor3(c)
		if not c then return end
		ctrl.Value = c
		swatch.BackgroundColor3 = c
		Config.Set(ctrl.Id, c)
		if not fromPopup and ColorUI and ColorUI.target == ctrl then ColorUI.load(c) end
		if not silent then fire(ctrl, c) end
	end
	function ctrl:SetHexValue(hex, silent) ctrl:SetRGBValue(toColor3(hex), silent) end
	ctrl._set = function(v, silent) ctrl:SetRGBValue(v, silent) end

	Config.RegisterDefault(ctrl.Id, default)
	local saved = Config.Get(ctrl.Id, default)
	if typeof(saved) ~= "Color3" then saved = default end
	ctrl.Value = saved
	swatch.BackgroundColor3 = saved
	ctrl:_track(swatch.MouseButton1Click:Connect(function() openColorPicker(swatch, ctrl) end))
	if saved ~= default then deferFire(ctrl, saved) end
	return ctrl
end

-- Dropdown (name, list, callback)  [list: array o funcion que devuelve un array] ------------------------
local function itemsOf(ctrl)
	local l = ctrl.Items
	if type(l) == "function" then
		local ok, r = pcall(l)
		l = ok and r or {}
	end
	return type(l) == "table" and l or {}
end

function Sec:AddDropdown(name, list, callback)
	local ctrl = self:_new("Dropdown", name)
	ctrl.Callback = callback
	ctrl.Items = list
	local frame = clone("_Dropdown", ctrl)
	frame.TextLabel.Text = ctrl.Name
	local button = frame.Frame

	local function set(v, silent)
		ctrl.Value = v
		button.Text = v ~= nil and tostring(v) or "Select..."
		Config.Set(ctrl.Id, v ~= nil and tostring(v) or nil)
		if not silent and v ~= nil then fire(ctrl, v) end
	end

	function ctrl:Select(text)
		for _, v in ipairs(itemsOf(ctrl)) do
			if tostring(v) == tostring(text) then
				set(v)
				return true
			end
		end
		return false
	end
	function ctrl:ChangeItems(newList)
		ctrl.Items = newList
		if ctrl.Value ~= nil then
			local found = false
			for _, v in ipairs(itemsOf(ctrl)) do
				if tostring(v) == tostring(ctrl.Value) then found = true break end
			end
			if not found then
				ctrl.Value = nil
				button.Text = "Select..."
			end
		end
	end
	ctrl._set = function(v) return ctrl:Select(v) end

	local saved = Config.Get(ctrl.Id, nil)
	if saved ~= nil then
		for _, v in ipairs(itemsOf(ctrl)) do
			if tostring(v) == tostring(saved) then
				set(v, true)
				deferFire(ctrl, v)
				break
			end
		end
	end
	ctrl:_track(button.MouseButton1Click:Connect(function()
		openDropdown(button, function() return itemsOf(ctrl) end, function(v) set(v) end)
	end))
	return ctrl
end

-- PlayerDropdown (name, callback)  -> el callback recibe el Player ---------------------------------------
function Sec:AddPlayerDropdown(name, callback)
	local ctrl = self:_new("PlayerDropdown", name)
	ctrl.Callback = callback
	local frame = clone("_Dropdown", ctrl)
	frame.TextLabel.Text = ctrl.Name
	local button = frame.Frame

	local function names()
		local out = {}
		for _, p in ipairs(Players:GetPlayers()) do table.insert(out, p.Name) end
		table.sort(out)
		return out
	end
	local function set(plrName, silent)
		ctrl.Value = plrName
		button.Text = plrName or "Select..."
		local plr = plrName and Players:FindFirstChild(plrName)
		if plr and not silent then fire(ctrl, plr) end
	end
	function ctrl:Select(plrName)
		if Players:FindFirstChild(tostring(plrName)) then set(tostring(plrName)) return true end
		return false
	end
	ctrl._set = function(v)
		if typeof(v) == "Instance" then v = v.Name end
		return ctrl:Select(v)
	end
	function ctrl:GetValue() return ctrl.Value and Players:FindFirstChild(ctrl.Value) or nil end
	ctrl:_track(Players.PlayerRemoving:Connect(function(p)
		if ctrl.Value == p.Name then set(nil, true) end
	end))
	ctrl:_track(button.MouseButton1Click:Connect(function()
		openDropdown(button, names, function(v) set(v) end)
	end))
	return ctrl
end

-- TextBox (name, callback)  -> el callback recibe el texto (boton "OK" o Enter) ---------------------------------
function Sec:AddTextBox(name, callback)
	local ctrl = self:_new("TextBox", name)
	ctrl.Callback = callback
	local frame = clone("_TextBoxPlaceholder", ctrl)
	local box, ok = frame.TextBox, frame.TextButton
	box.PlaceholderText = ctrl.Name
	ok.Text = "OK"
	box.TextColor3 = QBH.Palette.Text
	ok.TextColor3 = QBH.Palette.Text
	box.BackgroundColor3 = colors().primaryColor
	ok.BackgroundColor3 = colors().primaryColor
	tag(box, "primaryColor")
	tag(ok, "primaryColor")
	ctrl.TextBox = box

	local saved = Config.Get(ctrl.Id, "")
	ctrl.Value = type(saved) == "string" and saved or ""
	box.Text = ctrl.Value

	local function submit()
		ctrl.Value = box.Text
		Config.Set(ctrl.Id, ctrl.Value)
		fire(ctrl, ctrl.Value)
	end
	ctrl._set = function(text, silent)
		box.Text = tostring(text)
		ctrl.Value = box.Text
		Config.Set(ctrl.Id, ctrl.Value)
		if not silent then fire(ctrl, ctrl.Value) end
	end
	ctrl:_track(ok.MouseButton1Click:Connect(submit))
	ctrl:_track(box.FocusLost:Connect(function(enter) if enter then submit() end end))
	return ctrl
end

-- Button (name, callback)  -> mantener pulsado crea un boton flotante ---------------------------------------
function Sec:AddButton(name, callback)
	local ctrl = self:_new("Button", name)
	ctrl.Callback = callback
	local button = mk("TextButton", {
		Text = ctrl.Name, TextScaled = true, TextColor3 = QBH.Palette.Text, Font = Enum.Font.GothamBold,
		Size = UDim2.new(1, 0, 0, 25), BackgroundColor3 = colors().primaryColor, BorderSizePixel = 0
	}, ctrl.Holder)
	mk("UIPadding", {PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5)}, button)
	corner(button, 8)
	tag(button, "primaryColor")
	ctrl.Button = button
	ctrl.Value = ctrl.Name
	ctrl._set = function(text)
		ctrl.Value = tostring(text)
		button.Text = ctrl.Value
	end
	ctrl._call = function() fire(ctrl) end
	ctrl:_track(button.MouseButton1Click:Connect(function() fire(ctrl) end))
	makeFloatable(ctrl, button, function() fire(ctrl) end)
	return ctrl
end

-- Keybind (name, default_key, callback) --------------------------------------------------------------------
function Sec:AddKeybind(name, default_key, callback)
	local ctrl = self:_new("Keybind", name)
	ctrl.Callback = callback
	local frame = clone("_Dropdown", ctrl)
	frame.TextLabel.Text = ctrl.Name
	local button = frame.Frame

	local function parse(k)
		if typeof(k) == "EnumItem" then return k end
		if type(k) == "string" then
			local ok, kc = pcall(function() return Enum.KeyCode[k] end)
			if ok then return kc end
		end
		return nil
	end
	local capturing = false
	local function set(key, noSave)
		ctrl.Key = key
		ctrl.Value = key and key.Name or nil
		button.Text = key and key.Name or "None"
		if not noSave then Config.Set(ctrl.Id, key or "None") end
	end

	local default = parse(default_key)
	Config.RegisterDefault(ctrl.Id, default or "None")
	local saved = Config.Get(ctrl.Id, default or "None")
	local initial = default
	if typeof(saved) == "EnumItem" then
		initial = saved
	elseif saved == "None" then
		initial = nil -- el usuario quito la tecla
	end
	set(initial, true)

	ctrl._set = function(v) set(parse(v)) end
	ctrl._call = function() fire(ctrl) end
	ctrl:_track(button.MouseButton1Click:Connect(function()
		if capturing then return end
		capturing = true
		button.Text = "..."
		local conn
		conn = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
			conn:Disconnect()
			capturing = false
			if input.KeyCode == Enum.KeyCode.Escape then
				set(ctrl.Key, true)
			elseif input.KeyCode == Enum.KeyCode.Backspace then
				set(nil)
			else
				set(input.KeyCode)
			end
		end)
	end))
	ctrl.IsCapturing = function() return capturing end
	Adapter.Keybinds[ctrl] = true
	Adapter.ensureKeybindInput()
	return ctrl
end

-- Extensiones propias de QueenBee H -----------------------------------------------------------------------
-- AddDivider(text?)
function Sec:AddDivider(text)
	local ctrl = self:_new("Divider", text or "")
	local box = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, ctrl.Holder)
	mk("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, box)
	mk("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4)}, box)
	local label
	if text and tostring(text) ~= "" then
		label = mk("TextLabel", {
			LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), Text = tostring(text),
			Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = QBH.Palette.TextDim, TextXAlignment = Enum.TextXAlignment.Left
		}, box)
	end
	mk("Frame", {LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = QBH.Palette.Gold, BackgroundTransparency = 0.75, BorderSizePixel = 0}, box)
	ctrl._set = function(t)
		if label then label.Text = tostring(t) end
	end
	return ctrl
end

-- AddProgressBar(name, default, max)
function Sec:AddProgressBar(name, default, max)
	local ctrl = self:_new("ProgressBar", name)
	max = tonumber(max) or 100
	if max <= 0 then max = 100 end
	local box = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34)}, ctrl.Holder)
	local label = mk("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0.7, 0, 0, 16), Text = ctrl.Name, Font = Enum.Font.Montserrat,
		TextSize = 13, TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left
	}, box)
	local pct = mk("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.3, 0, 0, 16),
		Text = "0%", Font = Enum.Font.Montserrat, TextSize = 12, TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Right
	}, box)
	local trackBar = mk("Frame", {Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = colors().primaryColor, BorderSizePixel = 0}, box)
	corner(trackBar, 4)
	tag(trackBar, "primaryColor")
	local fill = mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = colors().accentColor, BorderSizePixel = 0}, trackBar)
	corner(fill, 4)
	tag(fill, "accentColor")
	local function render(v)
		local frac = clampNum(v / max, 0, 1)
		QBH.Perf.Tween(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromScale(frac, 1)})
		pct.Text = tostring(math.round(frac * 100)) .. "%"
	end
	ctrl.Value = clampNum(tonumber(default) or 0, 0, max)
	render(ctrl.Value)
	ctrl.Label = label
	ctrl._set = function(v)
		ctrl.Value = clampNum(tonumber(v) or 0, 0, max)
		render(ctrl.Value)
	end
	return ctrl
end

-- AddImage(image, height)  [image: rbxassetid://, id numerico o URL de imagen de Roblox]
function Sec:AddImage(image, height)
	local ctrl = self:_new("Image", tostring(image))
	local img = mk("ImageLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, tonumber(height) or 100), ScaleType = Enum.ScaleType.Fit
	}, ctrl.Holder)
	local function norm(v)
		if tonumber(v) then return "rbxassetid://" .. tonumber(v) end
		return tostring(v)
	end
	img.Image = norm(image)
	ctrl.Value = img.Image
	ctrl._set = function(v)
		img.Image = norm(v)
		ctrl.Value = img.Image
	end
	return ctrl
end

-- AddStatus(name, text, kind)  kind: "ok" | "warn" | "error" | "info"
local statusColors = {
	ok = QBH.Palette.Ok, warn = QBH.Palette.Gold,
	error = QBH.Palette.Danger, info = Color3.fromRGB(110, 165, 255),
}
function Sec:AddStatus(name, text, kind)
	local ctrl = self:_new("Status", name)
	local box = mk("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22)}, ctrl.Holder)
	local dot = mk("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = statusColors[kind] or Color3.fromRGB(140, 140, 140), BorderSizePixel = 0
	}, box)
	corner(dot, 4)
	mk("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0.5, -16, 1, 0), Text = ctrl.Name,
		Font = Enum.Font.Montserrat, TextSize = 13, TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left
	}, box)
	local value = mk("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0),
		Text = tostring(text or ""), Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Right
	}, box)
	ctrl.Value = tostring(text or "")
	ctrl._set = function(t, k)
		ctrl.Value = tostring(t)
		value.Text = ctrl.Value
		if k ~= nil then dot.BackgroundColor3 = statusColors[k] or Color3.fromRGB(140, 140, 140) end
	end
	return ctrl
end

-- AddFolder(name, start_open) -> grupo plegable con los mismos metodos Add* ---------------------------------
function Sec:AddFolder(name, start_open)
	local ctrl = self:_new("Folder", name)
	local box = mk("Frame", {
		BackgroundColor3 = colors().primaryColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y
	}, ctrl.Holder)
	corner(box, 8)
	tag(box, "primaryColor")
	mk("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, box)
	mk("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, box)
	local OPEN, CLOSED = "\u{25BE}  ", "\u{25B8}  "
	local header = mk("TextButton", {
		LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), Font = Enum.Font.GothamBold, TextSize = 13,
		TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = ""
	}, box)
	local content = mk("Frame", {LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, box)
	mk("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, content)

	local open = start_open ~= false
	local function render()
		header.Text = (open and OPEN or CLOSED) .. ctrl.Name
		content.Visible = open
	end
	render()
	ctrl:_track(header.MouseButton1Click:Connect(function()
		open = not open
		render()
	end))
	ctrl.Value = open
	ctrl._set = function(v)
		open = v and true or false
		ctrl.Value = open
		render()
	end

	local folder = setmetatable({
		Tab = self.Tab, Title = self.Title, IdPath = self.IdPath .. "/" .. ctrl.Name, Content = content,
		Controls = {}, Counts = {}, Alive = true, Control = ctrl,
	}, Sec)
	ctrl.Folder = folder
	return folder
end

-- Metodos de la seccion (y del folder) ---------------------------------------------------------------------
function Sec:SetVisible(on)
	if self.Control then self.Control:SetVisible(on) elseif self.Frame then self.Frame.Visible = on and true or false end
end

function Sec:GetControls() return self.Controls end

function Sec:Destroy()
	if not self.Alive then return end
	self.Alive = false
	for i = #self.Controls, 1, -1 do self.Controls[i]:Destroy() end
	if self.Control then
		self.Control:Destroy()
	else
		local list = self.Tab.Sections
		local i = table.find(list, self)
		if i then table.remove(list, i) end
		if self.Frame then self.Frame:Destroy() end
	end
end

-- ============================================================================
-- [QBH v2] PARTE 7: Pestanas (Tab) + API publica + Barra de pestanas + Module Manager + GitHub Manager (nucleo)
-- (original: refreshlist 2646-2723 -> lista de pestanas; refresharea 2724-2727 ya no hace falta)
-- v2: barra inferior horizontal con indicador dorado, botones incrementales (no se reconstruye toda la barra),
--     cache de iconos en memoria y en disco (Cache/), rutas desde Storage.Paths, escaneo de modulos locales incremental,
--     las conexiones de un modulo se sueltan por grupo al descargarlo y los OnUnload se ejecutan al destruir el hub.
-- ============================================================================
-- El modulo "dueno" de una pestana se resuelve por hilo (sobrevive a task.wait) y, si no, por RunAs.
Adapter.OwnerByThread = setmetatable({}, {__mode = "k"})
-- Tabs -------------------------------------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab
function Adapter.OnChanged(fn) table.insert(Adapter.Listeners, fn) end
function Adapter.fire(event, tab)
	for _, fn in ipairs(Adapter.Listeners) do QBH.Safe("Adapter listener", fn, event, tab) end
end
function Adapter.SelectTab(tab)
	closePopup()
	Adapter.Selected = tab
	AREA.Visible = (tab == nil)
	for _, t in ipairs(Adapter.Tabs) do
		if t ~= tab then t.Page.Visible = false end
	end
	if tab then
		tab.Page.CanvasPosition = Vector2.zero
		tab.Page.Position = UDim2.fromScale(0.58, 0.5)
		tab.Page.Visible = true
		QBH.Perf.Tween(tab.Page, TweenInfo.new(0.45, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {Position = UDim2.fromScale(0.5, 0.5)})
	end
	Adapter.fire("selected", tab)
end
function Tab:AddSection(title, subtitle)
	title = tostring(title or "Section")
	local frame = mk("Frame", {
		Name = title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = #self.Sections + 1
	}, self.Page)
	mk("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, frame)

	local header = mk("Frame", {LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, frame)
	mk("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}, header)
	mk("TextLabel", {
		LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), AutomaticSize = Enum.AutomaticSize.Y,
		Text = title, TextWrapped = true, RichText = true, Font = Enum.Font.GothamBold, TextSize = 16,
		TextColor3 = QBH.Palette.Text, TextXAlignment = Enum.TextXAlignment.Left
	}, header)
	if subtitle and tostring(subtitle) ~= "" then
		mk("TextLabel", {
			LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), AutomaticSize = Enum.AutomaticSize.Y,
			Text = tostring(subtitle), TextWrapped = true, RichText = true, Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = QBH.Palette.TextDim, TextXAlignment = Enum.TextXAlignment.Left
		}, header)
	end
	local line = mk("Frame", {LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = colors().accentColor, BorderSizePixel = 0}, header)
	corner(line, 1)
	tag(line, "accentColor")

	local content = mk("Frame", {LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, frame)
	mk("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, content)

	local sec = setmetatable({
		Tab = self, Title = title, IdPath = title, Frame = frame, Content = content,
		Controls = {}, Counts = {}, Alive = true,
	}, Sec)
	table.insert(self.Sections, sec)
	Theme.register(frame)
	return sec
end
function Tab:Select() Adapter.SelectTab(self) end
function Tab:SetVisible(on)
	self.Hidden = not on
	Adapter.fire("changed", self)
end

function Tab:Destroy()
	if not self.Alive then return end
	self.Alive = false
	for i = #self.Sections, 1, -1 do self.Sections[i]:Destroy() end
	local i = table.find(Adapter.Tabs, self)
	if i then table.remove(Adapter.Tabs, i) end
	if Adapter.ByName[self.Name] == self then Adapter.ByName[self.Name] = nil end
	if Adapter.Selected == self then Adapter.SelectTab(nil) end
	self.Page:Destroy()
	Adapter.fire("removed", self)
end

-- shared.CreateTab(name, icon_path) ------------------------------------------------------------------------
-- Mismo modulo + mismo nombre = se reemplaza la pestana (re-ejecutar un plugin no duplica nada).
-- Otro modulo con el mismo nombre = se le agrega un sufijo " (2)", " (3)"...
function API.CreateTab(name, icon)
	name = tostring(name or "Module")
	local owner = Adapter.OwnerByThread[coroutine.running()] or Adapter.CurrentModuleId
	local existing = Adapter.ByName[name]
	if existing then
		if existing.OwnerId == owner then
			Log.info("Tab '" .. name .. "' replaced (module re-executed)")
			existing:Destroy()
		else
			local n = 2
			while Adapter.ByName[name .. " (" .. n .. ")"] do n += 1 end
			Log.warn("Duplicate tab name '" .. name .. "' from another module; using '" .. name .. " (" .. n .. ")'")
			name = name .. " (" .. n .. ")"
		end
	end

	local page = mk("ScrollingFrame", {
		Name = "Page_" .. name, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 0, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Selectable = false, Visible = false, Active = true
	}, AREACONTAINER)
	mk("UIListLayout", {Padding = UDim.new(0, 14), FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center}, page)
	mk("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 10)}, page)

	local tab = setmetatable({
		Name = name, Icon = icon, OwnerId = owner, Page = page, Sections = {}, Alive = true, Hidden = false,
		Id = Config.MakeId(owner, name),
	}, Tab)
	table.insert(Adapter.Tabs, tab)
	Adapter.ByName[name] = tab
	Adapter.fire("added", tab)
	return tab
end

function API.GetTab(name) return Adapter.ByName[tostring(name)] end
function API.GetTabs() return table.clone(Adapter.Tabs) end

-- shared.Notify(text, duration)  (3.er y 4.º argumento opcionales: color e icono)
function API.Notify(text, duration, color, icon)
	FUNCTIONS.notification(text, color, icon, duration)
end

-- Ejecuta fn atribuyendo las pestanas creadas a un modulo (lo usa el Module Manager)
function Adapter.RunAs(moduleId, fn, ...)
	local prev = Adapter.CurrentModuleId
	Adapter.CurrentModuleId = tostring(moduleId)
	local res = table.pack(pcall(fn, ...))
	Adapter.CurrentModuleId = prev
	return table.unpack(res, 1, res.n)
end

function Adapter.DestroyByOwner(moduleId)
	for i = #Adapter.Tabs, 1, -1 do
		local t = Adapter.Tabs[i]
		if t.OwnerId == tostring(moduleId) then t:Destroy() end
	end
end

-- Publicacion de la API. NO se exponen datos de cuenta/hardware de ODH (premium, discord, hwid...).
function Adapter.Publish()
	shared.CreateTab = API.CreateTab
	shared.Notify = API.Notify
	if QBH.Env.odh_shared_plugins == nil or (type(QBH.Env.odh_shared_plugins) == "table" and rawget(QBH.Env.odh_shared_plugins, "__qbh")) then
		QBH.Env.odh_shared_plugins = API -- alias: los plugins escritos para ODH (local shared = odh_shared_plugins) funcionan igual
	end
	QBH.Env.QueenBeeH_API = API
end

function Adapter.Unpublish()
	if shared.CreateTab == API.CreateTab then shared.CreateTab = nil end
	if shared.Notify == API.Notify then shared.Notify = nil end
	if QBH.Env.odh_shared_plugins == API then QBH.Env.odh_shared_plugins = nil end
	if QBH.Env.QueenBeeH_API == API then QBH.Env.QueenBeeH_API = nil end
end

local destroyUi = QBH.Destroy
function QBH.Destroy()
	pcall(Adapter.Unpublish)
	-- v2: los modulos cargados reciben su OnUnload antes de liberar el hub (detienen bucles y conexiones propias)
	local mm = QBH.ModuleManager
	if mm then
		local hooks = mm.Hooks
		mm.Hooks = {}
		for id, list in pairs(hooks) do
			for _, hook in ipairs(list) do task.spawn(QBH.Safe, "OnUnload " .. tostring(id), hook) end
		end
	end
	pcall(table.clear, Adapter.OwnerByThread)
	destroyUi()
end

-- HTTP (GET) con mensajes de error claros. Devuelve: ok, cuerpo | mensaje, codigo ----------------------------
function QBH.HttpGet(url, headers)
	local req = QBH.Capabilities.Http
	if not req then return false, "HTTP requests are unavailable in this executor (request/http_request missing)", 0 end
	local ok, res = pcall(req, {Url = url, Method = "GET", Headers = headers or {["User-Agent"] = "QueenBeeH/" .. QBH.Version}})
	if not ok or type(res) ~= "table" then return false, "Connection error: " .. tostring(res), 0 end
	local code = tonumber(res.StatusCode or res.status_code) or 0
	if code >= 200 and code < 300 then return true, res.Body or "", code end
	return false, res.Body or res.StatusMessage or "", code
end

-- Barra de pestanas inferior (equivale al refreshlist original) ---------------------------------------------------------
-- v2:
--  * horizontal dentro de _ScrollingFrame1 (la barra fija de abajo): pestana activa en dorado y el indicador _NavIndicator debajo;
--  * incremental: solo se crean botones para las pestanas nuevas y solo se destruyen los de las retiradas
--    (antes cada cambio destruia y reconstruia TODOS los botones);
--  * iconos con cache en memoria (Perf.IconGet/IconSet) y en disco (Storage.Paths.Cache), una sola descarga por icono;
--  * el indicador se anima con Perf.Tween: con el panel cerrado se coloca al instante y no consume nada.
do
	local listScroll = Converted["_ScrollingFrame1"]
	local navBar = Converted["_List"]
	local indicator = Converted["_NavIndicator"]
	local template = Converted["_ListButton"]
	local padLeft = Converted["_UIPadding12"].PaddingLeft.Offset
	local buttons = {} -- [tab] = TextButton
	local lastBtn = nil
	local getAsset = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset) or nil
	local loadingIcons = {}

	-- Icono de pestana: rbxassetid, o ruta de GitHub estilo ODH ("/user/repo/refs/heads/main/icon" -> .png).
	-- Cache en memoria (incluye los fallos, para no repetir la descarga) y en disco.
	local function iconAsset(icon)
		if icon == nil then return nil end
		if type(icon) == "number" then return "rbxassetid://" .. icon end
		icon = tostring(icon)
		if icon:match("^rbxasset") then return icon end
		if icon:sub(1, 1) == "/" and getAsset and Storage.Available then
			local cached = QBH.Perf.IconGet(icon)
			if cached ~= nil then return cached or nil end
			if loadingIcons[icon] then
				-- otra pestana ya esta descargando este mismo icono: se espera su resultado
				while loadingIcons[icon] do task.wait(0.1) end
				cached = QBH.Perf.IconGet(icon)
				return cached or nil
			end
			loadingIcons[icon] = true
			local asset = nil
			local rel = Storage.Paths.Cache .. "/icon_" .. (icon:gsub("[^%w_%-]", "_")) .. ".png"
			if not Storage.FileExists(rel) then
				local ok, body = QBH.HttpGet("https://raw.githubusercontent.com" .. icon .. ".png")
				if ok and #body > 0 then Storage.Write(rel, body) end
			end
			if Storage.FileExists(rel) then
				local ok, a = pcall(getAsset, Storage.Path(rel))
				if ok then asset = a end
			end
			QBH.Perf.IconSet(icon, asset or false)
			loadingIcons[icon] = nil
			return asset
		end
		return nil
	end

	local function paint(btn, on, animate)
		local c = colors()
		local goal = {
			BackgroundColor3 = on and QBH.Palette.Gold or c.primaryColor,
			TextColor3 = on and QBH.Palette.Black or c.textColor,
		}
		if animate then
			QBH.Perf.Tween(btn, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		else
			for k, v in pairs(goal) do btn[k] = v end
		end
	end

	-- Hace visible el boton elegido dentro del scroll horizontal (cambio instantaneo, sin animacion)
	local function reveal(btn)
		local sx, sw = listScroll.AbsolutePosition.X, listScroll.AbsoluteSize.X
		local bx, bw = btn.AbsolutePosition.X, btn.AbsoluteSize.X
		local cx = listScroll.CanvasPosition.X
		if bx < sx then
			cx = cx - (sx - bx) - 8
		elseif bx + bw > sx + sw then
			cx = cx + (bx + bw - (sx + sw)) + 8
		else
			return
		end
		listScroll.CanvasPosition = Vector2.new(math.max(0, cx), 0)
	end

	-- Coloca el indicador dorado bajo la pestana activa (recortado a la parte visible del scroll)
	local function placeIndicator(animate)
		local tab = Adapter.Selected
		local btn = tab and buttons[tab]
		if not (btn and btn.Parent) then
			indicator.Visible = false
			return
		end
		local bw = btn.AbsoluteSize.X
		if bw <= 0 then return end -- el layout aun no calculo el boton; AbsoluteCanvasSize vuelve a llamar a esta funcion
		local sx, sw = listScroll.AbsolutePosition.X, listScroll.AbsoluteSize.X
		local left = math.max(btn.AbsolutePosition.X, sx)
		local right = math.min(btn.AbsolutePosition.X + bw, sx + sw)
		if right - left < 8 then
			indicator.Visible = false
			return
		end
		local inset = math.min(10, (right - left) * 0.2)
		local goalPos = UDim2.new(0, left + inset - (navBar.AbsolutePosition.X + padLeft), 1, 2)
		local goalSize = UDim2.fromOffset(right - left - inset * 2, 2)
		if animate and indicator.Visible then
			QBH.Perf.Tween(indicator, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = goalPos, Size = goalSize})
		else
			indicator.Position, indicator.Size = goalPos, goalSize
			indicator.Visible = true
		end
	end

	local function makeButton(tab, order)
		local btn = template:Clone()
		btn.Name = tab.Name
		btn.Text = tab.Name
		btn.LayoutOrder = order
		btn.AnchorPoint = Vector2.zero
		btn.AutomaticSize = Enum.AutomaticSize.X
		btn.Size = UDim2.fromOffset(0, 34)
		btn.TextWrapped = false
		btn.TextSize = 13
		btn.Font = Enum.Font.GothamMedium
		local pad = mk("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14)}, btn)
		btn.Visible = true
		btn.Parent = listScroll
		buttons[tab] = btn
		paint(btn, Adapter.Selected == tab, false)
		if Adapter.Selected == tab then lastBtn = btn end

		-- Las conexiones de un boton viven en el propio boton: se sueltan solas al destruirlo (no se registran aparte).
		btn.MouseButton1Click:Connect(function() Adapter.SelectTab(tab) end)
		btn.MouseButton1Down:Connect(function()
			QBH.Perf.Tween(btn, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0.35})
		end)
		local function release()
			QBH.Perf.Tween(btn, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0})
		end
		btn.MouseButton1Up:Connect(release)
		btn.MouseLeave:Connect(release)

		if tab.Icon then
			task.spawn(function()
				local asset = iconAsset(tab.Icon)
				if asset and btn.Parent then
					mk("ImageLabel", {
						AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(18, 18),
						BackgroundTransparency = 1, Image = asset
					}, btn)
					pad.PaddingLeft = UDim.new(0, 32)
				end
			end)
		end
	end

	-- Sincroniza los botones con la lista de pestanas: crea los que faltan, destruye los sobrantes y reordena.
	local function sync()
		local ordered = {}
		for _, t in ipairs(Adapter.Tabs) do if t.OwnerId == "QBH" and not t.Hidden then table.insert(ordered, t) end end
		for _, t in ipairs(Adapter.Tabs) do if t.OwnerId ~= "QBH" and not t.Hidden then table.insert(ordered, t) end end
		local wanted = {}
		for _, t in ipairs(ordered) do wanted[t] = true end
		for t, btn in pairs(table.clone(buttons)) do
			if not wanted[t] then
				if lastBtn == btn then lastBtn = nil end
				btn:Destroy()
				buttons[t] = nil
			end
		end
		for i, tab in ipairs(ordered) do
			local btn = buttons[tab]
			if btn then
				btn.LayoutOrder = i
			else
				QBH.Safe("list button " .. tab.Name, makeButton, tab, i)
			end
		end
		task.defer(placeIndicator, false)
	end

	local queued = false
	Adapter.OnChanged(function(event)
		if event == "selected" then
			local btn = Adapter.Selected and buttons[Adapter.Selected] or nil
			-- solo cambian dos botones (el anterior y el nuevo): no se anima la barra completa
			if lastBtn and lastBtn ~= btn and lastBtn.Parent then paint(lastBtn, false, true) end
			if btn then paint(btn, true, true) end
			lastBtn = btn
			task.defer(function()
				if btn and btn.Parent then reveal(btn) end
				placeIndicator(true)
			end)
		elseif not queued then
			queued = true
			task.defer(function()
				queued = false
				sync()
			end)
		end
	end)

	-- El indicador solo se recalcula con el panel abierto; al abrirse se coloca de golpe.
	QBH.Track(listScroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(function()
		if QBH.Perf.UiActive then placeIndicator(false) end
	end))
	QBH.Track(listScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if QBH.Perf.UiActive then placeIndicator(false) end
	end))
	QBH.Perf.OnUiState(function(active)
		if active then task.defer(placeIndicator, false) end
	end)
	Theme.onChanged(function()
		task.defer(function()
			for t, b in pairs(buttons) do
				if b.Parent then paint(b, t == Adapter.Selected, false) end
			end
		end)
	end)
	sync()
end

-- ============================================================================
-- MODULE MANAGER: modulos Local (Modules/Local/*.lua), Imported (GitHub) y Built-in
-- Metadatos: Name, Author, Description, Enabled, ModuleId (unico), Dependencies (+ Version)
-- ============================================================================
do
	local MM = {Modules = {}, Listeners = {}, Hooks = {}, FileIndex = {}} -- FileIndex: [ruta] = {Hash, Id} (escaneo incremental)
	QBH.ModuleManager = MM
	local EnabledStore = Storage.KV(Storage.Paths.ModulesState)

	local function safeId(s) return (tostring(s):gsub("[^%w_%-%./@]", "_")) end
	MM.SafeId = safeId

	local function quickHash(s)
		local h = 5381
		for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
		return string.format("%08x:%d", h, #s)
	end
	MM.Hash = quickHash

	function MM.OnChanged(fn) table.insert(MM.Listeners, fn) end
	function MM.fire(event, rec)
		for _, fn in ipairs(MM.Listeners) do QBH.Safe("ModuleManager listener", fn, event, rec) end
	end

	-- Metadatos desde el encabezado del archivo (primeras 40 lineas). Formatos validos:
	--   --[[ @QBH            -- Name: Mi modulo
	--   Name: Mi modulo      -- Author: yo
	--   Author: yo           -- Dependencies: otro_modulo, local/otro
	--   ]]
	local KNOWN = {name = "Name", author = "Author", description = "Description", version = "Version",
		dependencies = "Dependencies", depends = "Dependencies", moduleid = "ModuleId", id = "ModuleId"}
	function MM.ParseMetadata(src, fallback)
		local meta = {Name = fallback, Author = "Unknown", Description = "", Version = "", Dependencies = {}}
		local n = 0
		for line in tostring(src):gmatch("[^\r\n]+") do
			n += 1
			if n > 40 then break end
			local key, value = line:match("^%s*%-*%s*%[*=*%[*%s*@?(%a+)%s*:%s*(.-)%s*$")
			local canon = key and KNOWN[key:lower()]
			if canon then
				value = value:gsub("%]=*%]%s*$", "")
				value = value:match("^(.-)%s*$")
				if canon == "Dependencies" then
					local deps = {}
					for d in value:gmatch("[^,;]+") do
						d = d:match("^%s*(.-)%s*$")
						if d ~= "" then table.insert(deps, d) end
					end
					meta.Dependencies = deps
				elseif value ~= "" then
					meta[canon] = value
				end
			end
		end
		return meta
	end

	function MM.Find(nameOrId)
		local q = tostring(nameOrId)
		if MM.Modules[q] then return MM.Modules[q] end
		local lower = q:lower()
		for _, rec in pairs(MM.Modules) do
			if rec.Name:lower() == lower then return rec end
		end
		return nil
	end

	local KIND_ORDER = {builtin = 1, imported = 2, ["local"] = 3}
	function MM.List()
		local out = {}
		for _, rec in pairs(MM.Modules) do table.insert(out, rec) end
		table.sort(out, function(a, b)
			if a.Kind ~= b.Kind then return (KIND_ORDER[a.Kind] or 9) < (KIND_ORDER[b.Kind] or 9) end
			return a.Name:lower() < b.Name:lower()
		end)
		return out
	end

	-- rec = {ModuleId, Name, Author, Description, Version, Dependencies, Kind = "builtin"|"local"|"imported",
	--        Path (archivo relativo a la carpeta base), Run (solo builtin), Origin/Versions/Current (imported)}
	function MM.Register(rec)
		rec.ModuleId = safeId(rec.ModuleId)
		rec.Dependencies = rec.Dependencies or {}
		local old = MM.Modules[rec.ModuleId]
		if old then
			for k, v in pairs(rec) do
				if k ~= "Name" then old[k] = v end -- el nombre mostrado ya es unico: se conserva
			end
			MM.fire("updated", old)
			return old
		end
		-- nombres duplicados: otro modulo con el mismo nombre recibe el sufijo " (2)", " (3)"...
		local base = rec.Name or rec.ModuleId
		local name, n = base, 1
		local function taken(nm)
			for _, m in pairs(MM.Modules) do
				if m.Name:lower() == nm:lower() then return true end
			end
			return false
		end
		while taken(name) do
			n += 1
			name = base .. " (" .. n .. ")"
		end
		rec.Name = name
		local saved = EnabledStore:get(rec.ModuleId)
		rec.Enabled = (saved == nil) or (saved == true)
		rec.Loaded = false
		MM.Modules[rec.ModuleId] = rec
		MM.fire("added", rec)
		return rec
	end

	function MM.RegisterBuiltin(meta, run)
		meta.Kind = "builtin"
		meta.Run = run
		meta.Author = meta.Author or "QueenBee H"
		return MM.Register(meta)
	end

	function MM.Unregister(id)
		local rec = MM.Modules[id]
		if not rec then return end
		MM.Modules[id] = nil
		MM.fire("removed", rec)
	end

	-- Ejecuta fn en un hilo propio: si el modulo hace task.wait no bloquea a los demas, y sus pestanas se le atribuyen.
	local function runIsolated(rec, fn)
		local done, okRun, errRun = false, true, nil
		task.spawn(function()
			Adapter.OwnerByThread[coroutine.running()] = rec.ModuleId
			okRun, errRun = pcall(fn)
			done = true
			if not okRun then
				rec.Error = tostring(errRun)
				rec.Loaded = false
				Log.error("Module '" .. rec.Name .. "' failed: " .. rec.Error)
				MM.fire("error", rec)
			end
		end)
		return done, okRun, errRun
	end

	function MM.Load(id, stack)
		local rec = MM.Modules[id]
		if not rec then return false, "unknown module" end
		if rec.Loaded then return true end
		stack = stack or {}
		if stack[id] then return false, "dependency cycle at " .. id end
		stack[id] = true

		for _, dep in ipairs(rec.Dependencies) do
			local d = MM.Find(dep)
			if not d then
				rec.Error = "Missing dependency: " .. dep
				MM.fire("error", rec)
				return false, rec.Error
			end
			if not d.Loaded then
				local ok, err = MM.Load(d.ModuleId, stack)
				if not ok then
					rec.Error = "Dependency '" .. dep .. "' failed: " .. tostring(err)
					MM.fire("error", rec)
					return false, rec.Error
				end
			end
		end

		local fn = rec.Run
		if not fn then
			if not QBH.Capabilities.Loadstring then
				rec.Error = "loadstring is unavailable in this executor"
				MM.fire("error", rec)
				return false, rec.Error
			end
			local okR, src = Storage.Read(rec.Path or "")
			if not okR then
				rec.Error = "Cannot read " .. tostring(rec.Path) .. ": " .. tostring(src)
				MM.fire("error", rec)
				return false, rec.Error
			end
			local compiled, cerr
			if QBH.Compat then compiled, cerr = QBH.Compat.Compile(rec, src) else compiled, cerr = loadstring(src, "=" .. rec.ModuleId) end
			if not compiled then
				rec.Error = "Syntax error: " .. tostring(cerr)
				Log.error("Module '" .. rec.Name .. "': " .. rec.Error)
				MM.fire("error", rec)
				return false, rec.Error
			end
			fn = compiled
		end

		rec.Error = nil
		rec.Loaded = true
		local done, ok, err = runIsolated(rec, fn)
		if done and not ok then return false, tostring(err) end
		MM.fire("loaded", rec)
		return true
	end

	function MM.Unload(id)
		local rec = MM.Modules[id]
		if not rec then return false end
		for _, hook in ipairs(MM.Hooks[id] or {}) do QBH.Safe("OnUnload " .. id, hook) end
		MM.Hooks[id] = nil
		if QBH.Compat then QBH.Compat.Cleanup(id) end
		Adapter.DestroyByOwner(id)
		QBH.DisconnectGroup(id) -- v2: suelta de golpe las conexiones que el modulo dejo registradas
		rec.Loaded = false
		MM.fire("unloaded", rec)
		return true
	end

	function MM.Reload(id)
		MM.Unload(id)
		return MM.Load(id)
	end

	function MM.SetEnabled(id, on)
		local rec = MM.Modules[id]
		if not rec then return false end
		on = on and true or false
		if rec.Enabled == on then return true end
		rec.Enabled = on
		EnabledStore:set(id, on)
		MM.fire("updated", rec)
		task.spawn(function()
			if on then
				local ok, err = MM.Load(id)
				if not ok then QBH.Notify(rec.Name .. ": " .. tostring(err), Color3.fromRGB(235, 70, 70), "x", 7) end
			else
				MM.Unload(id)
			end
		end)
		return true
	end

	function MM.LoadAll()
		for _, rec in ipairs(MM.List()) do
			if rec.Enabled and not rec.Loaded then
				local ok, err = MM.Load(rec.ModuleId)
				if not ok then
					Log.warn("Module '" .. rec.Name .. "' not loaded: " .. tostring(err))
					QBH.Notify(rec.Name .. ": " .. tostring(err), Color3.fromRGB(235, 70, 70), "x", 7)
				end
			end
		end
	end

	-- Local Modules: detecta los .lua de Modules/Local.
	-- v2: incremental. Un archivo cuyo hash no cambio no se vuelve a analizar ni a registrar (antes cada escaneo reanalizaba
	-- todo y disparaba un evento "updated" por modulo, que reconstruia las listas de la interfaz).
	function MM.ScanLocal()
		if not Storage.Available then return 0 end
		local seen, count, present = {}, 0, {}
		local index = MM.FileIndex
		for _, f in ipairs(Storage.List("Modules/Local")) do
			if not f.IsFolder and f.Name:lower():match("%.luau?$") then
				local rel = "Modules/Local/" .. f.Name
				local ok, src = Storage.Read(rel)
				if ok then
					present[rel] = true
					local hash = quickHash(src)
					local known = index[rel]
					if known and known.Hash == hash and MM.Modules[known.Id] then
						seen[known.Id] = true -- sin cambios: no se toca
						count += 1
					else
						local base = f.Name:gsub("%.luau?$", "")
						local meta = MM.ParseMetadata(src, base)
						local id = safeId(meta.ModuleId or ("local/" .. base))
						local prev = MM.Modules[id]
						seen[id] = true
						count += 1
						index[rel] = {Hash = hash, Id = id}
						local rec = MM.Register({
							ModuleId = id, Name = meta.Name, Author = meta.Author, Description = meta.Description,
							Version = meta.Version, Dependencies = meta.Dependencies, Kind = "local", Path = rel, Hash = hash,
						})
						if QBH.Compat then rec.Format = QBH.Compat.Detect(src) end
						if prev and prev.Hash ~= hash and prev.Loaded then rec.Stale = true end -- el archivo cambio: recargar para aplicar
					end
				end
			end
		end
		for rel in pairs(table.clone(index)) do
			if not present[rel] then index[rel] = nil end
		end
		for id, rec in pairs(table.clone(MM.Modules)) do
			if rec.Kind == "local" and not seen[id] then
				MM.Unload(id)
				MM.Unregister(id)
			end
		end
		return count
	end

	-- Imported Modules: Modules/Imported/<id>.json describe el modulo y sus versiones guardadas
	function MM.RegisterImported(record)
		local current
		for _, v in ipairs(record.Versions or {}) do
			if v.Sha == record.Current then current = v end
		end
		if not current or not Storage.FileExists(current.File) then return nil, "current version file missing" end
		return MM.Register({
			ModuleId = record.ModuleId, Name = record.Name, Author = record.Author, Description = record.Description,
			Version = record.Version, Dependencies = record.Dependencies, Kind = "imported", Path = current.File,
			Origin = record.Origin, Versions = record.Versions, Current = record.Current, Hash = current.Hash,
		})
	end

	function MM.ScanImported()
		if not Storage.Available then return 0 end
		local count = 0
		for _, f in ipairs(Storage.List("Modules/Imported")) do
			if not f.IsFolder and f.Name:lower():match("%.json$") then
				local record = Storage.ReadJSON("Modules/Imported/" .. f.Name, nil)
				if type(record) == "table" and record.ModuleId and type(record.Versions) == "table" then
					local rec, err = MM.RegisterImported(record)
					if rec then
						count += 1
					else
						Log.warn("Imported module '" .. f.Name .. "' skipped: " .. tostring(err))
					end
				elseif f.Name ~= "" then
					Log.warn("Imported module metadata is incomplete: " .. f.Name)
				end
			end
		end
		return count
	end

	function MM.Remove(id)
		local rec = MM.Modules[id]
		if not rec then return false, "unknown module" end
		if rec.Kind == "builtin" then return false, "built-in modules cannot be removed (disable them instead)" end
		MM.Unload(id)
		if rec.Kind == "local" then
			Storage.Delete(rec.Path)
			MM.FileIndex[rec.Path] = nil
		else
			for _, v in ipairs(rec.Versions or {}) do Storage.Delete(v.File) end
			Storage.Delete("Modules/Imported/" .. (id:gsub("/", "__")) .. ".json")
		end
		Config.RemoveModule(id)
		EnabledStore:remove(id)
		MM.Unregister(id)
		return true
	end

	function MM.Init()
		MM.ScanLocal()
		MM.ScanImported()
	end

	-- API extra para los modulos
	function API.OnUnload(fn)
		local owner = Adapter.OwnerByThread[coroutine.running()] or Adapter.CurrentModuleId
		MM.Hooks[owner] = MM.Hooks[owner] or {}
		table.insert(MM.Hooks[owner], fn)
	end
	function API.GetModuleId() return Adapter.OwnerByThread[coroutine.running()] or Adapter.CurrentModuleId end
	function API.GetModules()
		local out = {}
		for _, rec in ipairs(MM.List()) do
			table.insert(out, {ModuleId = rec.ModuleId, Name = rec.Name, Author = rec.Author, Description = rec.Description,
				Enabled = rec.Enabled, Loaded = rec.Loaded, Dependencies = rec.Dependencies, Version = rec.Version})
		end
		return out
	end

	-- ========================================================================
	-- GITHUB MANAGER (nucleo): validar -> consultar -> identificar -> inspeccionar -> autorizar -> importar
	-- Entradas: repo (github.com/user/repo), ruta .lua (user/repo:ruta.lua), URL raw, commit fijo (...@sha)
	-- ========================================================================
	local GH = {Pending = nil, Listeners = {}}
	QBH.GitHub = GH
	local Sources = Storage.KV(Storage.Paths.GitHubSources) -- favorites, trusted

	function GH.OnChanged(fn) table.insert(GH.Listeners, fn) end
	local function ghFire(event)
		for _, fn in ipairs(GH.Listeners) do QBH.Safe("GitHub listener", fn, event, GH.Pending) end
	end

	local function explain(code, body)
		body = tostring(body or "")
		if code == 0 then return body end
		if code == 404 then return "Not found (404): the repository, branch or file does not exist or is private" end
		if code == 403 or code == 429 then
			if body:lower():find("rate limit", 1, true) then return "GitHub API rate limit reached; try again in a few minutes" end
			return "Access denied by GitHub (" .. code .. ")"
		end
		return "GitHub returned HTTP " .. tostring(code)
	end

	local function api(path)
		local ok, body, code = QBH.HttpGet("https://api.github.com" .. path, {
			Accept = "application/vnd.github+json", ["User-Agent"] = "QueenBeeH/" .. QBH.Version
		})
		if not ok then return false, explain(code, body) end
		local okJ, data = pcall(HttpService.JSONDecode, HttpService, body)
		if not okJ then return false, "Invalid response from GitHub" end
		return true, data
	end

	local function isSha(s) return type(s) == "string" and #s >= 7 and #s <= 40 and s:match("^%x+$") ~= nil end

	-- Valida y normaliza la direccion. Devuelve spec o nil, mensaje.
	function GH.Parse(input)
		local s = tostring(input or ""):match("^%s*(.-)%s*$")
		if s == "" then return nil, "Enter a repository, a raw URL or a .lua path" end
		local pin
		local base, p = s:match("^(.-)@(%x+)$")
		if base and isSha(p) then s, pin = base, p end
		s = s:gsub("^https?://", ""):gsub("^www%.", "")
		local spec = {Pin = pin, Input = tostring(input)}
		local u, r, rest = s:match("^raw%.githubusercontent%.com/([^/]+)/([^/]+)/(.+)$")
		if u then
			local ref, path = rest:match("^refs/heads/([^/]+)/(.+)$")
			if not ref then ref, path = rest:match("^([^/]+)/(.+)$") end
			if not ref then return nil, "Invalid raw URL" end
			spec.Kind, spec.User, spec.Repo, spec.Ref, spec.Path = "file", u, r, ref, path
		else
			u, r, rest = s:match("^github%.com/([^/]+)/([^/]+)(.*)$")
			if u then
				spec.User, spec.Repo = u, r
				local ref, path = rest:match("^/blob/([^/]+)/(.+)$")
				if not ref then ref, path = rest:match("^/raw/([^/]+)/(.+)$") end
				if ref then
					spec.Kind, spec.Ref, spec.Path = "file", ref, path
				else
					spec.Kind = "repo"
					local tref, dir = rest:match("^/tree/([^/]+)/?(.*)$")
					if tref then
						spec.Ref = tref
						if dir ~= "" then spec.Dir = dir end
					end
				end
			else
				local u2, r2, path = s:match("^([%w%-_%.]+)/([%w%-_%.]+):(.+)$")
				if u2 then
					spec.Kind, spec.User, spec.Repo, spec.Path = "file", u2, r2, path
				else
					u2, r2, path = s:match("^([%w%-_%.]+)/([%w%-_%.]+)/(.+)$")
					if u2 and path:match("%.luau?$") then
						spec.Kind, spec.User, spec.Repo, spec.Path = "file", u2, r2, path
					else
						u2, r2 = s:match("^([%w%-_%.]+)/([%w%-_%.]+)$")
						if not u2 then return nil, "Not a valid GitHub address" end
						spec.Kind, spec.User, spec.Repo = "repo", u2, r2
					end
				end
			end
		end
		spec.Repo = spec.Repo:gsub("%.git$", "")
		if spec.Ref and #spec.Ref == 40 and spec.Ref:match("^%x+$") then spec.Pin = spec.Pin or spec.Ref end
		if spec.Kind == "file" and not spec.Path:match("%.luau?$") then return nil, "The file must be .lua or .luau" end
		spec.Pinned = spec.Pin ~= nil
		spec.Key = (spec.User .. "/" .. spec.Repo):lower()
		return spec
	end

	local function rawUrl(spec, sha, path)
		local enc = path:gsub("[^%w%-%._~/]", function(c) return string.format("%%%02X", c:byte()) end)
		return ("https://raw.githubusercontent.com/%s/%s/%s/%s"):format(spec.User, spec.Repo, sha, enc)
	end

	-- Revision estatica del codigo: lista lo que suele ser riesgoso para que el usuario sepa que mirar.
	local RISKS = {
		{"loads more code (loadstring)", {"loadstring%s*%("}},
		{"environment tampering (getfenv/setfenv/hook*)", {"getfenv", "setfenv", "hookfunction", "hookmetamethod", "getrawmetatable"}},
		{"network requests", {"HttpGet", "HttpPost", "request%s*%(", "http_request", "WebSocket"}},
		{"Discord webhooks", {"discord%.com/api/webhooks", "discordapp%.com/api/webhooks"}},
		{"writes/deletes files", {"writefile", "appendfile", "delfile", "delfolder", "makefolder"}},
		{"clipboard access", {"setclipboard", "toclipboard"}},
		{"identifiers/fingerprinting (HWID, executor)", {"gethwid", "HWID", "identifyexecutor", "RbxAnalyticsService"}},
		{"requires an asset by id", {"require%s*%(%s*%d+"}},
		{"kicks/shuts down the game", {":Kick%(", "Shutdown%("}},
	}
	function GH.Scan(src)
		local findings = {}
		for _, risk in ipairs(RISKS) do
			local total = 0
			for _, pat in ipairs(risk[2]) do total += select(2, src:gsub(pat, "")) end
			if total > 0 then table.insert(findings, {Label = risk[1], Count = total}) end
		end
		return findings
	end

	-- Texto del codigo apto para RichText (escapado y recortado)
	function GH.Preview(src, maxChars)
		src = tostring(src or "")
		local cut = #src > (maxChars or 2500)
		src = src:sub(1, maxChars or 2500):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		return src .. (cut and "\n... (truncated; the full file is saved for review after importing)" or "")
	end

	local function pickDefault(files, repo)
		local wanted = {"main.lua", "init.lua", "module.lua", "script.lua", (repo or ""):lower() .. ".lua"}
		for _, w in ipairs(wanted) do
			for _, f in ipairs(files) do
				if f:lower():match("([^/]+)$") == w then return f end
			end
		end
		return files[1]
	end

	-- Descarga y analiza un archivo concreto del repositorio inspeccionado
	function GH.SelectFile(path)
		local p = GH.Pending
		if not p then return false, "Nothing to inspect yet" end
		local url = rawUrl(p.Spec, p.Sha, path)
		local ok, src, code = QBH.HttpGet(url)
		if not ok then return false, explain(code, src) .. " (" .. path .. ")" end
		if #src > 1500000 then return false, "File too large (over 1.5 MB)" end
		p.Path, p.Url, p.Source = path, url, src
		p.Meta = MM.ParseMetadata(src, path:match("([^/]+)%.luau?$") or path)
		p.Scan = GH.Scan(src)
		p.Hash = quickHash(src)
		p.Lines = select(2, src:gsub("\n", "\n")) + 1
		ghFire("file")
		return true
	end

	-- Consulta el repositorio/commit y deja el resultado en GH.Pending. Hace llamadas HTTP: usar dentro de task.spawn.
	function GH.Inspect(input)
		local spec, perr = GH.Parse(input)
		if not spec then return false, perr end
		local ref = spec.Pin or spec.Ref
		if not ref then
			local ok, info = api(("/repos/%s/%s"):format(spec.User, spec.Repo))
			if not ok then return false, info end
			ref = info.default_branch or "main"
		end
		local ok, commit = api(("/repos/%s/%s/commits/%s"):format(spec.User, spec.Repo, ref))
		if not ok then return false, commit end
		local c = commit.commit or {}
		local pending = {
			Spec = spec, Sha = commit.sha, Ref = ref, Files = {},
			Date = c.committer and c.committer.date or nil,
			Message = tostring(c.message or ""):match("^[^\n]*"),
		}
		if spec.Kind == "file" then
			pending.Files = {spec.Path}
		else
			local okT, tree = api(("/repos/%s/%s/git/trees/%s?recursive=1"):format(spec.User, spec.Repo, commit.sha))
			if not okT then return false, tree end
			for _, e in ipairs(tree.tree or {}) do
				if e.type == "blob" and e.path:match("%.luau?$") and (not spec.Dir or e.path:sub(1, #spec.Dir) == spec.Dir) then
					table.insert(pending.Files, e.path)
				end
			end
			table.sort(pending.Files)
			pending.Truncated = tree.truncated == true
			if #pending.Files == 0 then return false, "No .lua files were found in this repository" end
		end
		GH.Pending = pending
		local okS, errS = GH.SelectFile(pickDefault(pending.Files, spec.Repo))
		if not okS then return false, errS end
		ghFire("inspected")
		return true, pending
	end

	function GH.Clear()
		GH.Pending = nil
		ghFire("cleared")
	end

	-- Registro de confianza (repositorio + commit) y favoritos ------------------------------------------------
	function GH.Trusted() return Sources:get("trusted") or {} end
	function GH.IsTrusted(key, sha)
		local t = GH.Trusted()[key]
		return t ~= nil and type(t.commits) == "table" and t.commits[sha] ~= nil
	end
	function GH.Trust(key, sha, path)
		local all = GH.Trusted()
		local t = all[key] or {commits = {}, since = os.time()}
		t.commits = t.commits or {}
		t.commits[sha] = {path = path, at = os.time()}
		all[key] = t
		Sources:set("trusted", all)
	end
	function GH.Revoke(key, sha)
		local all = GH.Trusted()
		local t = all[key]
		if not t then return end
		if sha and t.commits then
			t.commits[sha] = nil
			if next(t.commits) == nil then all[key] = nil end
		else
			all[key] = nil
		end
		Sources:set("trusted", all)
	end

	function GH.Favorites() return Sources:get("favorites") or {} end
	function GH.AddFavorite(input)
		local spec, err = GH.Parse(input)
		if not spec then return false, err end
		local favs = GH.Favorites()
		for _, f in ipairs(favs) do
			if f == spec.Input then return true end
		end
		table.insert(favs, spec.Input)
		Sources:set("favorites", favs)
		return true
	end
	function GH.RemoveFavorite(input)
		local favs = GH.Favorites()
		for i = #favs, 1, -1 do
			if favs[i] == input then table.remove(favs, i) end
		end
		Sources:set("favorites", favs)
	end

	-- Autorizar e importar el archivo inspeccionado. Rechazo = no se guarda nada. ------------------------------
	function GH.Import()
		local p = GH.Pending
		if not p or not p.Source then return false, "Inspect a module first" end
		if not Storage.Available then
			return false, "Persistent storage is unavailable, so the module cannot be saved (missing: " .. table.concat(QBH.Missing, ", ") .. ")"
		end
		local key = p.Spec.Key
		local meta = p.Meta
		if not GH.IsTrusted(key, p.Sha) then
			local summary = ("%s %s by %s\n%s @ %s\nThis code runs with full access to your client. Authorize only what you inspected."):format(
				meta.Name, meta.Version ~= "" and ("v" .. meta.Version) or "", meta.Author, key, p.Sha:sub(1, 7))
			if FUNCTIONS.ask("Authorize module?", summary, {"Authorize", "Reject"}) ~= "Authorize" then
				Log.info("Import rejected: " .. key .. "@" .. p.Sha:sub(1, 7))
				return false, "rejected"
			end
			GH.Trust(key, p.Sha, p.Path)
		end
		local id = safeId("github/" .. p.Spec.User .. "/" .. p.Spec.Repo .. "/" .. p.Path:gsub("%.luau?$", ""))
		local flat = id:gsub("/", "__")
		local file = ("Modules/Imported/%s@%s.lua"):format(flat, p.Sha:sub(1, 7))
		local okW, errW = Storage.Write(file, p.Source)
		if not okW then return false, "Could not save the module: " .. tostring(errW) end
		local jsonRel = "Modules/Imported/" .. flat .. ".json"
		local record = Storage.ReadJSON(jsonRel, nil)
		local versions = (type(record) == "table" and record.Versions) or {}
		local exists = false
		for _, v in ipairs(versions) do
			if v.Sha == p.Sha then exists = true v.File = file v.Hash = p.Hash end
		end
		if not exists then
			table.insert(versions, {Sha = p.Sha, File = file, Date = p.Date, Hash = p.Hash, ImportedAt = os.time()})
		end
		record = {
			ModuleId = id, Name = meta.Name, Author = meta.Author, Description = meta.Description, Version = meta.Version,
			Dependencies = meta.Dependencies,
			Origin = {User = p.Spec.User, Repo = p.Spec.Repo, Path = p.Path, Ref = p.Spec.Pin and p.Sha or p.Ref,
				Sha = p.Sha, Date = p.Date, Pinned = p.Spec.Pinned, Url = p.Url, Input = p.Spec.Input},
			Versions = versions, Current = p.Sha, ImportedAt = os.time(),
		}
		local okJ, errJ = Storage.WriteJSON(jsonRel, record)
		if not okJ then return false, "Could not save the module metadata: " .. tostring(errJ) end
		local wasLoaded = MM.Modules[id] and MM.Modules[id].Loaded
		local rec, rerr = MM.RegisterImported(record)
		if not rec then return false, rerr end
		if wasLoaded then MM.Reload(id) elseif rec.Enabled then task.spawn(MM.Load, id) end
		GH.Pending = nil
		ghFire("imported")
		return true, id
	end

	-- Cambios de version, actualizacion y rollback ----------------------------------------------------------------
	function GH.CheckUpdates()
		local found = {}
		for _, rec in ipairs(MM.List()) do
			local o = rec.Origin
			if rec.Kind == "imported" and o and not o.Pinned then
				local ok, commit = api(("/repos/%s/%s/commits/%s"):format(o.User, o.Repo, o.Ref))
				if ok and commit.sha and commit.sha ~= rec.Current then
					rec.UpdateAvailable = {Sha = commit.sha, Date = commit.commit and commit.commit.committer and commit.commit.committer.date}
					table.insert(found, rec)
				else
					rec.UpdateAvailable = nil
				end
				if not ok then Log.warn("Update check failed for " .. rec.Name .. ": " .. tostring(commit)) end
			end
		end
		if #found > 0 then MM.fire("updated", found[1]) end
		return found
	end

	-- Actualiza a la version nueva (el commit nuevo se vuelve a autorizar). Hace HTTP: usar dentro de task.spawn.
	function GH.Update(id)
		local rec = MM.Modules[id]
		if not (rec and rec.Origin and rec.UpdateAvailable) then return false, "no update available" end
		local o = rec.Origin
		local okI, err = GH.Inspect(("%s/%s:%s@%s"):format(o.User, o.Repo, o.Path, rec.UpdateAvailable.Sha))
		if not okI then return false, err end
		local okM, res = GH.Import()
		if okM then rec.UpdateAvailable = nil end
		return okM, res
	end

	-- Vuelve a la version anterior conocida (los archivos de cada version se conservan)
	function GH.Rollback(id)
		local rec = MM.Modules[id]
		if not (rec and rec.Kind == "imported") then return false, "not an imported module" end
		local prev
		for i, v in ipairs(rec.Versions) do
			if v.Sha == rec.Current and i > 1 then prev = rec.Versions[i - 1] end
		end
		if not prev then return false, "no earlier version is stored" end
		rec.Current, rec.Path = prev.Sha, prev.File
		rec.Origin.Sha, rec.Origin.Date = prev.Sha, prev.Date
		local flat = id:gsub("/", "__")
		local jsonRel = "Modules/Imported/" .. flat .. ".json"
		local record = Storage.ReadJSON(jsonRel, nil)
		if type(record) == "table" then
			record.Current = prev.Sha
			record.Origin = rec.Origin
			Storage.WriteJSON(jsonRel, record)
		end
		rec.Hash = prev.Hash
		MM.fire("updated", rec)
		if rec.Loaded then MM.Reload(id) end
		return true, prev.Sha
	end

	function GH.SetPinned(id, pinned)
		local rec = MM.Modules[id]
		if not (rec and rec.Origin) then return false end
		rec.Origin.Pinned = pinned and true or false
		local jsonRel = "Modules/Imported/" .. (id:gsub("/", "__")) .. ".json"
		local record = Storage.ReadJSON(jsonRel, nil)
		if type(record) == "table" and record.Origin then
			record.Origin.Pinned = rec.Origin.Pinned
			Storage.WriteJSON(jsonRel, record)
		end
		MM.fire("updated", rec)
		return true
	end
end

-- ============================================================================
-- [QBH v2] PARTE 7c: Capa de compatibilidad de scripts (ODH Bridge)
-- Permite cargar con el Module Manager (Local / GitHub) dos formatos de script:
--   * "odh"        plugins escritos para ODH: usan odh_shared_plugins / shared.CreateTab / shared.Notify / shared.game_name.
--   * "standalone" LocalScripts independientes con su propia interfaz (ScreenGui propio, RunService, writefile...).
-- Cada modulo se ejecuta en su propio entorno (setfenv) que:
--   - registra las Instance.new que crea y las destruye al descargar el modulo,
--   - envuelve task.spawn/defer/delay (atribuye las pestanas al modulo aunque se creen tras un task.wait y cancela los hilos),
--   - desconecta al descargar las conexiones a eventos comunes (RunService, UserInputService, Players...) creadas por el modulo
--     (requiere getconnections + getfenv; sin ellos se omite este paso),
--   - redirige writefile/readfile/isfile/... a Modules/Data/<modulo>/ (los archivos antiguos en la raiz se siguen pudiendo leer),
--   - define `script` (un LocalScript vacio) para los scripts que lo consultan.
-- Ademas publica shared.game_name / odh_shared_plugins.game_name (los plugins de ODH comprueban el juego con eso).
-- v2: reutiliza los servicios del nucleo (menos locales en el chunk principal) y, al destruir el hub, cada modulo recibe
--     primero su OnUnload y despues la limpieza de su entorno (mismo orden que MM.Unload).
-- ============================================================================
do
	local Compat = {State = {}}
	QBH.Compat = Compat

	local MarketplaceService = game:GetService("MarketplaceService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local chunkEnv = nil
	if getfenv then
		local okEnv, e = pcall(getfenv, 1)
		if okEnv then chunkEnv = e end
	end

	local LABELS = {odh = "ODH plugin", standalone = "Standalone script", builtin = "Built-in"}
	function Compat.Label(fmt) return LABELS[fmt] or "Unknown" end

	-- Formato -----------------------------------------------------------------------------------------------
	function Compat.Detect(src)
		src = tostring(src or "")
		if src:find("odh_shared_plugins", 1, true) or src:find("shared.CreateTab", 1, true)
			or src:find("shared.Notify", 1, true) or src:find("QueenBeeH_API", 1, true) then
			return "odh"
		end
		return "standalone"
	end

	-- Nombre del juego (shared.game_name) ------------------------------------------------------------------
	local KNOWN_PLACES = {[142823291] = "Murder Mystery 2"}
	local KNOWN_UNIVERSES = {[66654135] = "Murder Mystery 2"}
	-- Heuristica de ultimo recurso (una copia modificada de MM2 tiene los mismos Remotes, por eso NO se usa antes del nombre del lugar)
	local function remotesGuess()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if remotes and remotes:FindFirstChild("Gameplay") and remotes:FindFirstChild("Extras") then return "Murder Mystery 2" end
		return nil
	end

	-- Nombre del lugar en Roblox -> nombre que esperan los plugins de ODH
	local function normalizeName(name)
		local l = name:lower()
		if l:find("modded", 1, true) or l:find("mmv", 1, true) or l:find("murder mystery v", 1, true) then return "Murder Mystery Modded" end
		if l:find("murder mystery 2", 1, true) or l:find("mm2", 1, true) then return "Murder Mystery 2" end
		return name
	end

	local productName -- cache: string, o false si la consulta fallo
	local function fetchProductName()
		if productName == nil then
			local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
			productName = (ok and type(info) == "table" and type(info.Name) == "string" and info.Name) or false
		end
		return productName or nil
	end

	local function setGameName(name)
		API.game_name = name
		pcall(function() shared.game_name = name end)
	end

	-- Orden: valor manual (Settings > "Game name override") > lugar conocido > nombre del lugar en Roblox > Remotes.
	-- Es sincrono (puede tardar un instante la primera vez) para que los plugins vean el nombre correcto al cargar.
	function Compat.PublishGameName()
		local override = QBH.Settings:get("gameNameOverride")
		if type(override) == "string" and override ~= "" then setGameName(override) return end
		local known = KNOWN_PLACES[game.PlaceId] or KNOWN_UNIVERSES[game.GameId]
		if known then setGameName(known) return end
		local pn = fetchProductName()
		if pn then setGameName(normalizeName(pn)) return end
		setGameName(remotesGuess() or "Unknown")
	end

	local publish = Adapter.Publish
	function Adapter.Publish()
		publish()
		QBH.Safe("game_name", Compat.PublishGameName)
	end

	-- Archivos de cada modulo (sandbox en Modules/Data/<id>/) ----------------------------------------------------
	local function sandboxRel(id, path)
		path = tostring(path or ""):gsub("\\", "/")
		path = path:gsub("^%./", ""):gsub("^/+", ""):gsub("/+$", "")
		if path:find("..", 1, true) then return nil end
		local folder = "Modules/Data/" .. tostring(id):gsub("[^%w_%-%.]", "_")
		if path == "" then return folder end
		return folder .. "/" .. path
	end

	local function makeFileApi(id)
		local F = QBH.Capabilities.FileApi
		local api = {}
		local function need(path)
			local rel = sandboxRel(id, path)
			if not rel then error("invalid path: " .. tostring(path), 3) end
			return rel
		end
		function api.writefile(path, data)
			local ok, err = Storage.Write(need(path), data)
			if not ok then error(tostring(err), 2) end
		end
		function api.readfile(path)
			local rel = need(path)
			local ok, res = Storage.Read(rel)
			if ok then return res end
			-- archivo antiguo en la raiz del executor (se lee, pero las escrituras van a la carpeta del modulo)
			if F and F.isfile and F.readfile then
				local okF, exists = pcall(F.isfile, path)
				if okF and exists then
					local okR, body = pcall(F.readfile, path)
					if okR then return body end
				end
			end
			error("file not found: " .. tostring(path), 2)
		end
		function api.isfile(path)
			local rel = sandboxRel(id, path)
			if rel and Storage.FileExists(rel) then return true end
			if F and F.isfile then
				local ok, res = pcall(F.isfile, path)
				return ok and res == true
			end
			return false
		end
		function api.isfolder(path)
			local rel = sandboxRel(id, path)
			if rel and Storage.FolderExists(rel) then return true end
			if F and F.isfolder then
				local ok, res = pcall(F.isfolder, path)
				return ok and res == true
			end
			return false
		end
		function api.makefolder(path)
			local ok, err = Storage.CreateFolder(need(path))
			if not ok then error(tostring(err), 2) end
		end
		function api.appendfile(path, data)
			local rel = need(path)
			local ok, old = Storage.Read(rel)
			local good, err = Storage.Write(rel, (ok and old or "") .. tostring(data))
			if not good then error(tostring(err), 2) end
		end
		function api.delfile(path)
			Storage.Delete(need(path))
		end
		function api.listfiles(path)
			local out = {}
			local prefix = tostring(path or ""):gsub("\\", "/"):gsub("/+$", "")
			for _, item in ipairs(Storage.List(need(path))) do
				out[#out + 1] = (prefix ~= "" and prefix .. "/" or "") .. item.Name
			end
			return out
		end
		function api.getcustomasset(path, ...)
			local rel = sandboxRel(id, path)
			local real = rel and Storage.FileExists(rel) and Storage.Path(rel) or path
			local fn = getcustomasset or getsynasset
			if not fn then error("getcustomasset is unavailable in this executor", 2) end
			return fn(real, ...)
		end
		return api
	end

	-- Entorno del modulo ----------------------------------------------------------------------------------------------
	local weak = {__mode = "k"}

	local function buildEnv(rec, state)
		local id = rec.ModuleId
		local env = {}
		local base = QBH.Env

		-- Instancias creadas por el modulo
		local instances = state.instances
		env.Instance = setmetatable({
			new = function(class, parent)
				local obj = Instance.new(class, parent)
				instances[obj] = true
				return obj
			end,
		}, {__index = Instance})

		-- Hilos creados por el modulo (y atribucion de pestanas)
		local threads = state.threads
		local function owned(fn)
			if type(fn) ~= "function" then return fn end
			return function(...)
				Adapter.OwnerByThread[coroutine.running()] = id
				return fn(...)
			end
		end
		env.task = setmetatable({
			spawn = function(fn, ...)
				local th = task.spawn(owned(fn), ...)
				threads[th] = true
				return th
			end,
			defer = function(fn, ...)
				local th = task.defer(owned(fn), ...)
				threads[th] = true
				return th
			end,
			delay = function(t, fn, ...)
				local th = task.delay(t, owned(fn), ...)
				threads[th] = true
				return th
			end,
		}, {__index = task})

		-- script
		local okS, stub = pcall(function()
			local s = Instance.new("LocalScript")
			s.Name = tostring(rec.Name or id)
			return s
		end)
		if okS and stub then
			instances[stub] = true
			pcall(function()
				local lp = Players.LocalPlayer
				stub.Parent = lp and lp:FindFirstChildOfClass("PlayerScripts")
			end)
			env.script = stub
		end

		-- Archivos
		if Storage.Available and QBH.Settings:get("compatSandboxFiles") ~= false then
			for name, fn in pairs(makeFileApi(id)) do env[name] = fn end
			state.sandbox = true
		end

		if getgenv and type(base) == "table" then
			setmetatable(env, {__index = base})
		else
			setmetatable(env, {__index = function(_, k)
				local v = base and base[k]
				if v == nil and chunkEnv then v = chunkEnv[k] end
				return v
			end})
		end
		return env
	end

	-- Compilacion ----------------------------------------------------------------------------------------------------
	-- Devuelve la funcion lista para ejecutar (con su entorno) o nil, error.
	function Compat.Compile(rec, src)
		rec.Format = Compat.Detect(src)
		local compiled, err = loadstring(src, "=" .. rec.ModuleId)
		if not compiled then return nil, err end
		Compat.Cleanup(rec.ModuleId) -- una recarga empieza limpia
		local state = {instances = setmetatable({}, weak), threads = setmetatable({}, weak), format = rec.Format}
		Compat.State[rec.ModuleId] = state
		if type(setfenv) == "function" then
			state.env = buildEnv(rec, state)
			local ok, serr = pcall(setfenv, compiled, state.env)
			if not ok then
				state.env = nil
				Log.warn("Compat: setfenv failed for " .. rec.ModuleId .. " (" .. tostring(serr) .. "); running without isolation")
			end
		else
			Log.warn("Compat: this executor has no setfenv; " .. rec.ModuleId .. " runs without isolation (no automatic cleanup)")
		end
		rec.Isolated = state.env ~= nil
		return compiled
	end

	-- Conexiones del modulo a eventos comunes ------------------------------------------------------------------------
	local function commonSignals()
		local list = {}
		local function add(parent, name)
			local ok, sig = pcall(function() return parent[name] end)
			if ok and typeof(sig) == "RBXScriptSignal" then list[#list + 1] = sig end
		end
		for _, n in ipairs({"Heartbeat", "RenderStepped", "Stepped", "PreRender", "PreSimulation", "PostSimulation"}) do add(RunService, n) end
		for _, n in ipairs({"InputBegan", "InputChanged", "InputEnded", "TouchTap", "TouchStarted", "TouchMoved", "TouchEnded", "JumpRequest", "WindowFocused", "WindowFocusReleased"}) do add(UserInputService, n) end
		for _, n in ipairs({"PlayerAdded", "PlayerRemoving"}) do add(Players, n) end
		local lp = Players.LocalPlayer
		if lp then for _, n in ipairs({"CharacterAdded", "CharacterRemoving", "Chatted", "Idled"}) do add(lp, n) end end
		for _, n in ipairs({"DescendantAdded", "DescendantRemoving", "ChildAdded", "ChildRemoved"}) do add(workspace, n) end
		return list
	end

	local function disconnectModuleConnections(env)
		if not (getconnections and getfenv and env) then return 0 end
		local count = 0
		for _, sig in ipairs(commonSignals()) do
			local ok, conns = pcall(getconnections, sig)
			if ok and type(conns) == "table" then
				for _, c in ipairs(conns) do
					pcall(function()
						local fn = c.Function
						if type(fn) == "function" and getfenv(fn) == env then
							c:Disconnect()
							count += 1
						end
					end)
				end
			end
		end
		return count
	end

	-- Limpieza al descargar ----------------------------------------------------------------------------------------------
	function Compat.Cleanup(id)
		local state = Compat.State[id]
		if not state then return end
		Compat.State[id] = nil
		local me = coroutine.running()
		for th in pairs(state.threads) do
			if th ~= me then pcall(task.cancel, th) end
		end
		for th, owner in pairs(Adapter.OwnerByThread) do
			if owner == id and th ~= me then
				pcall(task.cancel, th)
				Adapter.OwnerByThread[th] = nil
			end
		end
		local conns = disconnectModuleConnections(state.env)
		local destroyed = 0
		for inst in pairs(state.instances) do
			pcall(function() inst:Destroy() end)
			destroyed += 1
		end
		Log.info(("Compat cleanup %s: %d instances, %d connections"):format(id, destroyed, conns))
	end
	-- Al destruir QueenBee H tambien se limpian los modulos con entorno propio
	local destroy = QBH.Destroy
	function QBH.Destroy(...)
		-- primero los OnUnload (el modulo aun conserva su entorno e instancias) y despues la limpieza; task.spawn evita que un
		-- hook que espere bloquee la destruccion del hub
		local mm = QBH.ModuleManager
		if mm then
			local hooks = mm.Hooks
			mm.Hooks = {}
			for id, list in pairs(hooks) do
				for _, hook in ipairs(list) do task.spawn(QBH.Safe, "OnUnload " .. tostring(id), hook) end
			end
		end
		for id in pairs(table.clone(Compat.State)) do pcall(Compat.Cleanup, id) end
		return destroy(...)
	end
end

-- ============================================================================
-- [QBH v2] PARTE 8: Pestanas integradas (Modules / GitHub / Settings)
-- Se construyen con la MISMA API publica (shared.CreateTab -> AddSection -> Add*), asi que prueban el adaptador.
-- Pertenecen al modulo interno "QBH" (siempre aparecen primero en la lista).
-- v2: la lista de modulos es incremental (solo se crea, actualiza o destruye la fila afectada; antes cada cambio destruia y
--     reconstruia toda la seccion) y Settings muestra la migracion de datos, la estructura de carpetas y el estado del rendimiento.
-- ============================================================================
do
	local MM, GH = QBH.ModuleManager, QBH.GitHub
	local RED = QBH.Palette.Danger

	local function esc(s) return (tostring(s or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
	local function short(sha) return tostring(sha or ""):sub(1, 7) end
	local function day(date) return date and tostring(date):gsub("T", " "):gsub("Z", " UTC") or "unknown date" end
	local function fail(msg) QBH.Notify(tostring(msg), RED, "x", 7) end

	local function newTab(name, icon)
		local ok, tab = Adapter.RunAs("QBH", API.CreateTab, name, icon)
		if not ok then Log.error("Could not create tab '" .. name .. "': " .. tostring(tab)) end
		return tab
	end

	-- ========================================================================
	-- Pestana MODULES (Module Manager)
	-- ========================================================================
	local modulesTab = newTab("Modules")
	local actions = modulesTab:AddSection("Module Manager", "Local, GitHub and built-in modules")
	actions:AddParagraph("Local modules folder", esc(QBH.Root .. "/Modules/Local") .. "\nDrop .lua files there and press Rescan.\nOptional header: Name:, Author:, Description:, Version:, Dependencies:")

	local listSec = modulesTab:AddSection("Installed modules", nil)
	local emptyLabel = nil
	local refs = {} -- ModuleId -> {sig, state, toggle, folder}

	local function stateOf(rec)
		if rec.Error then return "Error: " .. rec.Error, "error" end
		if not rec.Enabled then return "Disabled", "warn" end
		if rec.Loaded then
			if rec.Stale then return "Loaded (file changed: reload)", "warn" end
			return "Loaded", "ok"
		end
		return "Enabled (not loaded)", "info"
	end

	local function sig(rec)
		return table.concat({
			tostring(rec.Current), tostring(rec.UpdateAvailable and rec.UpdateAvailable.Sha),
			tostring(rec.Origin and rec.Origin.Pinned), tostring(#(rec.Versions or {})), tostring(rec.Version),
		}, "|")
	end

	local function buildModule(rec)
		local id = rec.ModuleId
		local version = (rec.Version or "") ~= "" and (" v" .. rec.Version) or ""
		local f = listSec:AddFolder(rec.Name .. version, false)
		local entry = {sig = sig(rec), folder = f}
		refs[id] = entry

		-- Enabled: el Module Manager es la fuente de verdad. AddToggle restaura/dispara valores guardados,
		-- por eso se ignora cualquier llamada cuyo estado no coincida con el valor actual del toggle.
		local tg
		tg = f:AddToggle("Enabled", function(state)
			if tg and state ~= tg.Value then return end
			MM.SetEnabled(id, state)
		end)
		tg:SetValue(rec.Enabled, true)
		entry.toggle = tg
		entry.state = f:AddStatus("State", stateOf(rec))

		local lines = {}
		if (rec.Description or "") ~= "" then table.insert(lines, esc(rec.Description)) end
		table.insert(lines, "Author: " .. esc(rec.Author))
		table.insert(lines, "Type: " .. rec.Kind .. "   |   Id: " .. esc(id))
		if rec.Kind ~= "builtin" then
			table.insert(lines, "Format: " .. (rec.Format and QBH.Compat.Label(rec.Format) or "detected on load"))
		end
		if #rec.Dependencies > 0 then table.insert(lines, "Dependencies: " .. esc(table.concat(rec.Dependencies, ", "))) end
		if rec.Origin then
			table.insert(lines, ("Source: %s/%s  %s"):format(esc(rec.Origin.User), esc(rec.Origin.Repo), esc(rec.Origin.Path)))
			table.insert(lines, ("Version: %s  (%s)"):format(short(rec.Current), day(rec.Origin.Date)))
		end
		f:AddParagraph("Details", table.concat(lines, "\n"))

		f:AddButton("Reload", function()
			task.spawn(function()
				local ok, err = MM.Reload(id)
				if not ok then fail(rec.Name .. ": " .. tostring(err)) end
			end)
		end)

		if rec.Kind == "imported" and rec.Origin then
			if rec.UpdateAvailable then
				f:AddStatus("Update", ("%s  (%s)"):format(short(rec.UpdateAvailable.Sha), day(rec.UpdateAvailable.Date)), "warn")
				f:AddButton("Update to " .. short(rec.UpdateAvailable.Sha), function()
					task.spawn(function()
						local ok, res = GH.Update(id)
						if ok then QBH.Notify(rec.Name .. " updated", nil, "check") elseif res ~= "rejected" then fail(res) end
					end)
				end)
			end
			for i, v in ipairs(rec.Versions or {}) do
				if v.Sha == rec.Current and i > 1 then
					f:AddButton("Roll back to " .. short(rec.Versions[i - 1].Sha), function()
						local ok, res = GH.Rollback(id)
						if ok then QBH.Notify(rec.Name .. " rolled back to " .. short(res), nil, "check") else fail(res) end
					end)
				end
			end
			local pin
			pin = f:AddToggle("Pin this version (skip update checks)", function(state)
				if pin and state ~= pin.Value then return end
				GH.SetPinned(id, state)
			end)
			pin:SetValue(rec.Origin.Pinned == true, true)
		end

		if rec.Kind ~= "builtin" then
			f:AddButton("Remove", function()
				task.spawn(function()
					if FUNCTIONS.ask("Remove module?", rec.Name .. " will be deleted from disk together with its saved values.", {"Remove", "Cancel"}) == "Remove" then
						local ok, err = MM.Remove(id)
						if not ok then fail(err) end
					end
				end)
			end)
		end
	end

	local function dropRow(id)
		local e = refs[id]
		refs[id] = nil
		if e and e.folder and e.folder.Alive then e.folder:Destroy() end
	end

	-- Sincroniza las filas con el Module Manager: crea las que faltan, destruye las sobrantes, rehace SOLO las que cambiaron
	-- (version, actualizacion disponible, fijado) y reordena. Las demas filas no se tocan.
	local function syncList()
		local list = MM.List()
		local present = {}
		for _, rec in ipairs(list) do present[rec.ModuleId] = true end
		for id in pairs(table.clone(refs)) do
			if not present[id] then dropRow(id) end
		end
		for i, rec in ipairs(list) do
			local e = refs[rec.ModuleId]
			if e and e.sig ~= sig(rec) then
				dropRow(rec.ModuleId)
				e = nil
			end
			if not e then QBH.Safe("module row " .. rec.Name, buildModule, rec) end
			e = refs[rec.ModuleId]
			if e and e.folder.Control then e.folder.Control.Holder.LayoutOrder = i end
		end
		if #list == 0 then
			if not emptyLabel then
				emptyLabel = listSec:AddLabel("No modules yet. Add .lua files to Modules/Local or import one from GitHub.")
			end
		elseif emptyLabel then
			emptyLabel:Destroy()
			emptyLabel = nil
		end
	end

	local syncQueued = false
	local function queueSync()
		if syncQueued then return end
		syncQueued = true
		task.defer(function()
			syncQueued = false
			QBH.Safe("sync modules tab", syncList)
		end)
	end

	actions:AddButton("Rescan local modules", function()
		local n = MM.ScanLocal()
		task.spawn(MM.LoadAll)
		queueSync()
		QBH.Notify(n .. " local module(s) found", nil, "info")
	end)
	actions:AddButton("Check GitHub updates", function()
		task.spawn(function()
			QBH.Notify("Checking for updates...", nil, "info", 2)
			local found = GH.CheckUpdates()
			queueSync()
			QBH.Notify(#found > 0 and (#found .. " update(s) available") or "Everything is up to date", nil, #found > 0 and "info" or "check")
		end)
	end)

	MM.OnChanged(function(event, rec)
		if event == "added" or event == "removed" then queueSync() return end
		local e = rec and refs[rec.ModuleId]
		if not e then return end
		if sig(rec) ~= e.sig then queueSync() return end
		e.state:SetValue(stateOf(rec))
		e.toggle:SetValue(rec.Enabled, true)
	end)
	syncList()

	-- ========================================================================
	-- Pestana GITHUB (GitHub Manager)
	-- ========================================================================
	local ghTab = newTab("GitHub")
	local uiReady = false -- ignora los callbacks que AddDropdown/AddTextBox disparan al restaurar valores guardados
	task.delay(0.5, function() uiReady = true end)

	local addSec = ghTab:AddSection("Add module from GitHub", "Repository, raw URL, user/repo:file.lua or ...@commit (pinned)")
	local inputBox, statusRow
	local busy = false

	local function inspect(input)
		if busy then QBH.Notify("Already inspecting, please wait", nil, "info", 2) return end
		busy = true
		statusRow:SetValue("Inspecting...", "info")
		task.spawn(function()
			local ok, res = GH.Inspect(input)
			busy = false
			if ok then
				statusRow:SetValue("Ready to review", "ok")
			else
				statusRow:SetValue(tostring(res), "error")
				fail(res)
			end
		end)
	end

	inputBox = addSec:AddTextBox("github.com/user/repo  |  raw URL  |  user/repo:file.lua  |  ...@commit", function(text)
		if uiReady then inspect(text) end
	end)
	addSec:AddButton("Inspect", function() inspect(inputBox.TextBox.Text) end)
	statusRow = addSec:AddStatus("Status", "Idle", "info")

	local inspSec = ghTab:AddSection("Inspection", "Review everything before you authorize")
	local suppress = false
	local fileDd = inspSec:AddDropdown("Lua file", {}, function(path)
		if suppress or not uiReady or not GH.Pending then return end
		task.spawn(function()
			local ok, err = GH.SelectFile(path)
			if not ok then fail(err) end
		end)
	end)
	local repoRow = inspSec:AddStatus("Repository", "-", "info")
	local commitRow = inspSec:AddStatus("Commit", "-", "info")
	local trustRow = inspSec:AddStatus("Trust", "-", "info")
	local metaP = inspSec:AddParagraph("Module", "Nothing inspected yet.")
	local scanP = inspSec:AddParagraph("Security scan", "-")
	local codeP = inspSec:AddParagraph("Code preview", "-")
	local importBtn = inspSec:AddButton("Authorize & import", function()
		task.spawn(function()
			local ok, res = GH.Import()
			if ok then
				statusRow:SetValue("Imported", "ok")
				QBH.Notify("Module imported and registered", nil, "check")
			elseif res ~= "rejected" then
				statusRow:SetValue(tostring(res), "error")
				fail(res)
			end
		end)
	end)
	inspSec:AddButton("Discard", function() GH.Clear() end)
	importBtn:SetEnabled(false)

	local function refreshInspection(p)
		if not p or not p.Source then
			repoRow:SetValue("-", "info")
			commitRow:SetValue("-", "info")
			trustRow:SetValue("-", "info")
			metaP:SetValue("Nothing inspected yet.")
			scanP:SetValue("-")
			codeP:SetValue("-")
			importBtn:SetEnabled(false)
			return
		end
		local spec, meta = p.Spec, p.Meta
		repoRow:SetValue(spec.User .. "/" .. spec.Repo .. (spec.Pinned and " (pinned)" or ""), "info")
		commitRow:SetValue(short(p.Sha) .. "  " .. day(p.Date), "info")
		local trusted = GH.IsTrusted(spec.Key, p.Sha)
		trustRow:SetValue(trusted and "Commit already authorized" or "Not authorized yet", trusted and "ok" or "warn")

		local lines = {
			"Name: " .. esc(meta.Name),
			"Author: " .. esc(meta.Author) .. ((meta.Version or "") ~= "" and ("   |   v" .. esc(meta.Version)) or ""),
		}
		if (meta.Description or "") ~= "" then table.insert(lines, esc(meta.Description)) end
		if #meta.Dependencies > 0 then table.insert(lines, "Dependencies: " .. esc(table.concat(meta.Dependencies, ", "))) end
		table.insert(lines, ("File: %s  (%d lines)"):format(esc(p.Path), p.Lines))
		if (p.Message or "") ~= "" then table.insert(lines, "Commit: " .. esc(p.Message)) end
		if p.Truncated then table.insert(lines, "Note: the repository is large; the file list may be incomplete.") end
		metaP:SetValue(table.concat(lines, "\n"))

		if #p.Scan == 0 then
			scanP:SetValue("No risky patterns detected. This is only a quick check: still read the code.")
		else
			local out = {}
			for _, f in ipairs(p.Scan) do table.insert(out, ("\u{2022} %s  x%d"):format(f.Label, f.Count)) end
			scanP:SetValue(table.concat(out, "\n"))
		end
		codeP:SetValue(GH.Preview(p.Source, 2500))

		suppress = true
		fileDd:ChangeItems(p.Files)
		fileDd:Select(p.Path)
		suppress = false
		importBtn:SetEnabled(true)
	end

	local favSec = ghTab:AddSection("Favorite sources", "Saved addresses you use often")
	local favDd = favSec:AddDropdown("Saved sources", GH.Favorites(), function(value)
		if not uiReady then return end
		inputBox:SetValue(value, true)
		inspect(value)
	end)
	favSec:AddButton("Save current address as favorite", function()
		local ok, err = GH.AddFavorite(inputBox.TextBox.Text)
		if ok then
			favDd:ChangeItems(GH.Favorites())
			QBH.Notify("Saved to favorites", nil, "check", 3)
		else
			fail(err)
		end
	end)
	favSec:AddButton("Remove selected favorite", function()
		local v = favDd:GetValue()
		if v then
			GH.RemoveFavorite(v)
			favDd:ChangeItems(GH.Favorites())
		end
	end)

	local refreshTrusted
	local trustSec = ghTab:AddSection("Trusted sources", "Repositories and commits you authorized")
	local trustP = trustSec:AddParagraph("Registry", "-")
	local trustDd = trustSec:AddDropdown("Repository", {}, function() end)
	trustSec:AddButton("Revoke trust for selected repository", function()
		local key = trustDd:GetValue()
		if not key then return end
		GH.Revoke(key)
		QBH.Notify("Trust revoked for " .. tostring(key), nil, "info", 3)
		refreshTrusted()
	end)

	function refreshTrusted()
		local all, keys, lines = GH.Trusted(), {}, {}
		for key in pairs(all) do table.insert(keys, key) end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local n = 0
			for _ in pairs(all[key].commits or {}) do n += 1 end
			table.insert(lines, ("%s  (%d commit%s)"):format(esc(key), n, n == 1 and "" or "s"))
		end
		trustP:SetValue(#lines > 0 and table.concat(lines, "\n") or "Nothing authorized yet.")
		trustDd:ChangeItems(keys)
	end
	refreshTrusted()

	GH.OnChanged(function(event, p)
		if event == "imported" then
			refreshInspection(nil)
		elseif event == "cleared" then
			refreshInspection(nil)
			statusRow:SetValue("Idle", "info")
		else
			refreshInspection(p)
		end
		refreshTrusted()
	end)
	MM.OnChanged(function(event)
		if event == "removed" then refreshTrusted() end
	end)

	-- Lo usa el boton "+" del menu: abre la pestana e inspecciona la direccion
	QBH.GitHubUI = {
		Open = function(input)
			ghTab:Select()
			if input and tostring(input):match("%S") then
				inputBox:SetValue(input, true)
				inspect(input)
			end
		end,
	}

	-- ========================================================================
	-- Pestana SETTINGS (tema, comportamiento, estado del sistema)
	-- ========================================================================
	local setTab = newTab("Settings")
	local themeSec = setTab:AddSection("Theme", "Colors are saved automatically")
	local pickers, pendingColors = {}, {}
	local applyLater = debounce(0.1, function()
		local t = table.clone(Theme.colors)
		for k, v in pairs(pendingColors) do t[k] = v end
		pendingColors = {}
		Theme.apply(t)
	end)
	for _, def in ipairs({
		{"accentColor", "Accent color"}, {"primaryColor", "Primary color"},
		{"secondaryColor", "Secondary color"}, {"textColor", "Text color"},
	}) do
		local key = def[1]
		pickers[key] = themeSec:AddColorpicker(def[2], Theme.Default[key], function(color)
			pendingColors[key] = color
			applyLater()
		end)
	end
	local function syncPickers()
		for key, p in pairs(pickers) do p:SetRGBValue(Theme.colors[key], true) end
	end

	local codeBox
	codeBox = themeSec:AddTextBox("Theme code (paste and press OK to import)", function(text)
		if not uiReady or not text:match("%S") then return end
		local ok, err = Theme.Import(text)
		if ok then
			syncPickers()
			QBH.Notify("Theme imported", nil, "check", 3)
		else
			fail("Invalid theme code: " .. tostring(err))
		end
	end)
	themeSec:AddButton("Export theme code", function()
		local code = Theme.Export()
		if type(setclipboard) == "function" and pcall(setclipboard, code) then
			QBH.Notify("Theme code copied to the clipboard", nil, "check", 3)
		else
			codeBox:SetValue(code, true)
			QBH.Notify("setclipboard is unavailable: the code is in the box above", nil, "info", 5)
		end
	end)
	themeSec:AddButton("Reset theme", function()
		Theme.apply(Theme.Default)
		syncPickers()
	end)

	local behaviorSec = setTab:AddSection("Behavior")
	behaviorSec:AddToggle("Saved values fire callbacks on start", function(state)
		QBH.Settings:set("restoreFiresCallbacks", state)
	end, QBH.Settings:get("restoreFiresCallbacks") ~= false)
	behaviorSec:AddParagraph("What does this do?", "When on, a toggle/slider/dropdown restored from your saved config calls its callback once at start (so features come back on). When off, values are restored visually only.")

	local compatSec = setTab:AddSection("Script compatibility", "ODH plugins and standalone scripts")
	compatSec:AddToggle("Save module files in their own folder", function(state)
		QBH.Settings:set("compatSandboxFiles", state)
	end, QBH.Settings:get("compatSandboxFiles") ~= false)
	compatSec:AddParagraph("Module files", "When on, writefile/readfile/isfile... called by a module are redirected to Modules/Data/<module>/ inside the QueenBee H folder (old files in the executor root can still be read). Applies the next time a module loads.")
	local gameBox
	gameBox = compatSec:AddTextBox("Game name override (ODH plugins check shared.game_name)", function(text)
		QBH.Settings:set("gameNameOverride", text)
		QBH.Compat.PublishGameName()
		QBH.Notify("shared.game_name = " .. tostring(API.game_name) .. ". Reload the plugin to apply it.", nil, "info", 6)
	end)
	compatSec:AddStatus("Current game name", tostring(API.game_name or "Unknown"), "info")
	compatSec:AddParagraph("Game name", "Detected automatically (Murder Mystery 2 is recognised). Type a name only if an ODH plugin refuses to load because it expects a different one, for example Murder Mystery Modded. Empty = automatic.")

	local sysSec = setTab:AddSection("System", QBH.Name .. " v" .. QBH.Version)
	local caps = QBH.Capabilities
	sysSec:AddStatus("Persistent storage", Storage.Available and "Available" or "Unavailable", Storage.Available and "ok" or "error")
	if not Storage.Available then
		sysSec:AddParagraph("Nothing will be saved", "Missing executor functions: " .. esc(table.concat(QBH.Missing, ", ")))
	end
	sysSec:AddStatus("HTTP requests", caps.Http and "Available" or "Unavailable", caps.Http and "ok" or "warn")
	sysSec:AddStatus("loadstring", caps.Loadstring and "Available" or "Unavailable", caps.Loadstring and "ok" or "warn")
	sysSec:AddParagraph("Data folder", esc(QBH.Root))
	sysSec:AddParagraph("Folders", "Config/   Modules/ (Local, Imported, BuiltIn, Data)   Settings/   Themes/   Cache/   Logs/")

	local function migText(mg)
		if not Storage.Available then return "Storage unavailable", "warn" end
		if mg.Found then
			if mg.Failed > 0 then return ("%d/%d copied, %d failed"):format(mg.Copied, mg.Total, mg.Failed), "error" end
			return ("%d copied, %d kept"):format(mg.Copied, mg.Skipped), "ok"
		end
		if mg.Already then return "Already migrated", "ok" end
		return "Nothing to migrate", "info"
	end
	local mg0 = Storage.Migration or {}
	local migRow = sysSec:AddStatus("Previous data", migText(mg0))
	if mg0.Found then
		sysSec:AddParagraph("Previous folder (kept untouched)", esc(mg0.Source) .. "\nNothing was deleted or modified there. You can remove it yourself once you checked that everything came over.")
	end
	sysSec:AddButton("Check previous data again", function()
		task.spawn(function()
			if not Storage.Available then fail("Persistent storage is unavailable") return end
			local r = Storage.Migrate(true) -- no pisa nada: solo copia lo que falte
			migRow:SetValue(migText(r))
			if not r.Found then
				QBH.Notify("No previous data folder found", nil, "info", 4)
			elseif r.Failed > 0 then
				fail(("%d file(s) could not be copied (see the log)"):format(r.Failed))
			else
				QBH.Notify(("%d copied, %d already present"):format(r.Copied, r.Skipped), nil, "check", 4)
			end
		end)
	end)
	local perfSec = setTab:AddSection("Performance", "Connections and animations")
	local perfConns = perfSec:AddStatus("Active connections", "-", "info")
	local perfFrames = perfSec:AddStatus("Frame loops", "-", "info")
	local perfTweens = perfSec:AddStatus("Running animations", "-", "info")
	local perfTasks = perfSec:AddStatus("Background tasks", "-", "info")
	local function refreshPerf()
		local s = QBH.Perf.Stats()
		perfConns:SetValue(tostring(s.connections), "info")
		perfFrames:SetValue(tostring(s.frameConnections), s.frameConnections <= 2 and "ok" or "warn")
		perfTweens:SetValue(tostring(s.activeTweens), "info")
		perfTasks:SetValue(tostring(s.tasks), "info")
	end
	refreshPerf()
	perfSec:AddButton("Refresh statistics", refreshPerf)
	perfSec:AddParagraph("Automatic savings", "With the panel closed, interface animations and effects pause (only the minimized icon stays active). ESP and similar loops run only while their toggle is on, and a module's connections are released when it is unloaded.")

	sysSec:AddButton("Save log now", function()
		Log.flush()
		QBH.Notify(Storage.Available and "Log saved to Logs/Errors.txt" or "Storage unavailable: log not saved", nil, "info", 3)
	end)
	sysSec:AddButton("Reset saved control values", function()
		task.spawn(function()
			if FUNCTIONS.ask("Reset saved values?", "All saved toggles, sliders, dropdowns and colors will be forgotten. Restart QueenBee H to apply.", {"Reset", "Cancel"}) == "Reset" then
				Config.Data.controls = {}
				Config.Save()
				QBH.Notify("Saved values cleared", nil, "check", 4)
			end
		end)
	end)
	sysSec:AddButton("Close QueenBee H", function()
		task.spawn(function()
			if FUNCTIONS.ask("Close QueenBee H?", "The interface will be removed. Run the script again to bring it back.", {"Close", "Cancel"}) == "Close" then
				QBH.Destroy()
			end
		end)
	end)
end

-- ============================================================================
-- [QBH v2] PARTE 9: Ventana (abrir/cerrar), esfera de minimizar y dialogo "+"
-- Original: CloseOpen 7143-7443 (resortes, minimizar a esfera, parallax), Animator 7121, AutoSetup 7444 (vacio),
--           Add/Cancel 7041-7120 y "+" 7499 (ahora llaman a QBH.GitHubUI.Open).
-- v2: SIN boton flotante (_QBHToggle eliminado): la ventana se abre y se cierra con la esfera (minimizar / expandir) o con
--     Alt izquierdo + Y. Rendimiento: los resortes de la ventana duermen cuando todo esta en reposo (antes 1 RenderStepped
--     permanente), el parallax es una tarea ui = true (solo con el panel abierto), el borde animado solo gira mientras la
--     ventana es visible y Perf.SetUiActive se actualiza al abrir / minimizar / ocultar.
-- Todo vive dentro de do...end para no gastar locals del chunk. Expone QBH.Menu.
-- ============================================================================
do
	local menu = Converted["_Menu"]
	local closeArea = Converted["_CloseArea"]
	local orbLayer = Converted["_CanvasGroup"] -- capa que se ve cuando la ventana esta minimizada (esfera)
	local opener = Converted["_Opener"]
	local menuScale = Converted["_UIScale3"]
	local area = Converted["_Area"]
	local list = Converted["_List"]
	local closeLabel = Converted["_TextLabel5"] -- texto de ayuda dentro de CloseArea
	local dialog = Converted["_AddCustomModule"]
	local dialogBox = Converted["_TextBox1"]

	-- [fix emblema] El nombre, la descripcion y el emblema del encabezado cuelgan del Menu (no de la lista): al minimizar a
	-- esfera de 60 px se desbordaban y se veia el texto "QueenBee H" fuera del circulo. Se ocultan mientras esta minimizada.
	local header = {Converted["_HubName"], Converted["_HubDesc"], Converted["_HubEmblem"]}
	local function setHeaderVisible(on)
		for _, o in ipairs(header) do o.Visible = on end
	end

	-- [fix emblema] Carga robusta de la imagen (esfera + encabezado). Si el ID no carga directo (p. ej. es un Decal) se resuelve
	-- a la imagen real con game:GetObjects; si nada funciona, la esfera muestra "QB" dorado en vez de quedar vacia y se avisa en el log.
	do
		local EMBLEM_ID = "rbxassetid://120289177919979"
		local orbImg, headImg = Converted["_ImageLabel"], Converted["_HubEmblem"]
		local glyph = Instance.new("TextLabel")
		glyph.Name = "EmblemFallback"
		glyph.AnchorPoint = Vector2.new(0.5, 0.5)
		glyph.Position = UDim2.fromScale(0.5, 0.5)
		glyph.Size = UDim2.fromScale(0.8, 0.8)
		glyph.BackgroundTransparency = 1
		glyph.Font = Enum.Font.GothamBlack
		glyph.Text = "QB"
		glyph.TextColor3 = QBH.Palette.Gold
		glyph.TextScaled = true
		glyph.ZIndex = 3
		glyph.Visible = false
		glyph.Parent = orbLayer
		orbImg.Image, headImg.Image = EMBLEM_ID, EMBLEM_ID
		task.spawn(function()
			-- La esfera vive en una capa oculta: una imagen que no se dibuja nunca marca IsLoaded, asi que se mide el resultado
			-- real de la descarga (AssetFetchStatus) en vez de la propiedad IsLoaded.
			local function preload(url)
				local fetched = false
				pcall(function()
					game:GetService("ContentProvider"):PreloadAsync({url}, function(_, status)
						if status == Enum.AssetFetchStatus.Success then fetched = true end
					end)
				end)
				return fetched
			end
			local chosen = EMBLEM_ID
			local ok = preload(chosen)
			if not ok then
				local got, objs = pcall(function() return game:GetObjects(EMBLEM_ID) end)
				if got and type(objs) == "table" then
					for _, o in ipairs(objs) do
						local url
						local okTex, tex = pcall(function() return o.Texture end)
						if okTex and type(tex) == "string" and tex ~= "" then url = tex end
						if not url then
							local okImg, img = pcall(function() return o.Image end)
							if okImg and type(img) == "string" and img ~= "" then url = img end
						end
						if url and not ok then
							chosen = url
							ok = preload(url)
						end
						pcall(function() o:Destroy() end)
					end
				end
			end
			if ok then
				orbImg.Image, headImg.Image = chosen, chosen
				glyph.Visible = false
			else
				-- No se pudo confirmar la descarga: no se oculta nada. Se comprueba lo que de verdad se ve cuando la esfera
				-- se muestre por primera vez (ahi IsLoaded si es fiable) y solo entonces se muestra el "QB" de respaldo.
				local watcher
				watcher = orbLayer:GetPropertyChangedSignal("Visible"):Connect(function()
					if not orbLayer.Visible then return end
					watcher:Disconnect()
					task.delay(1.5, function()
						if orbImg.IsLoaded then return end
						orbImg.Image = ""
						glyph.Visible = true
						Log.warn("Emblem rbxassetid://120289177919979 did not render on the minimized orb (is it an Image asset, public and approved?). Showing the QB fallback.")
					end)
				end)
			end
		end)
	end

	local OPEN_W, OPEN_H = 441, 268
	local ORB = 60

	local function tween(obj, time, props, style, dir)
		local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Cubic, dir or Enum.EasingDirection.Out), props)
		t:Play()
		return t
	end

	-- ------------------------------------------------------------------------
	-- Utilidades: Bezier cuadratico (el original solo usa 3 puntos) y resorte propio
	-- ------------------------------------------------------------------------
	local Bezier = {}
	Bezier.__index = Bezier
	function Bezier.new(p0, p1, p2) return setmetatable({p0, p1, p2}, Bezier) end
	function Bezier:Get(t)
		local u = 1 - t
		return u * u * self[1] + 2 * u * t * self[2] + t * t * self[3]
	end
	function Bezier:GetPath(step)
		local n = math.floor(1 / step + 1e-9)
		local pts = table.create(n + 1)
		for i = 0, n do pts[i + 1] = self:Get(i * step) end
		if n * step < 1 - 1e-9 then
			-- igual que el original: si el ultimo punto queda cerca de 1 se reemplaza, si no se agrega
			pts[#pts + ((1 - n * step) < step * 0.5 and 0 or 1)] = self:Get(1)
		end
		return pts
	end

	-- Resorte: x'' + damping * x' + (constant / mass) * (x - goal) = 0 (misma ecuacion que el modulo Spring original)
	local Spring = {}
	Spring.__index = Spring
	-- eps = tolerancia de reposo (en las unidades del resorte). Spring.OnWake despierta la tarea que los avanza.
	function Spring.new(mass, damping, constant, offset, velocity, goal, eps)
		return setmetatable({Mass = mass, Damping = damping, Constant = constant, Offset = offset or 0, Velocity = velocity or 0, Goal = goal or 0, Eps = eps or 0.05}, Spring)
	end
	function Spring:SetGoal(g)
		if g == self.Goal then return end
		self.Goal = g
		if Spring.OnWake then Spring.OnWake() end
	end
	function Spring:AtRest()
		return math.abs(self.Goal - self.Offset) < self.Eps and math.abs(self.Velocity) < self.Eps * 10
	end
	function Spring:Step(dt)
		local steps = math.max(1, math.ceil(dt * 240))
		local h = dt / steps
		local k = self.Constant / self.Mass
		for _ = 1, steps do
			self.Velocity += (k * (self.Goal - self.Offset) - self.Damping * self.Velocity) * h
			self.Offset += self.Velocity * h
		end
	end

	local function rootOrigin()
		local ok, p = pcall(function() return Root.AbsolutePosition end)
		return ok and p or Vector2.zero
	end

	-- Mantiene un UDim2 dentro de la pantalla (el arrastre con CallbackOnly no limita nada)
	local function clampPos(pos)
		local vp = Root.AbsoluteSize
		if vp.X <= 0 or vp.Y <= 0 then return pos end
		local x = math.clamp(pos.X.Scale * vp.X + pos.X.Offset, 0, vp.X)
		local y = math.clamp(pos.Y.Scale * vp.Y + pos.Y.Offset, 0, vp.Y)
		return UDim2.new(pos.X.Scale, x - pos.X.Scale * vp.X, pos.Y.Scale, y - pos.Y.Scale * vp.Y)
	end

	-- ------------------------------------------------------------------------
	-- Estado inicial de la ventana (equivale al Init original)
	-- ------------------------------------------------------------------------
	local startPos = menu.Position
	menu.Visible = false
	orbLayer.Visible = false
	orbLayer.GroupTransparency = 1
	orbLayer.Interactable = true -- el original lo activa al terminar Init; sin esto el boton Opener no recibe clics
	Converted["_TextLabel4"].Visible = false
	Converted["_ImageLabel"].Visible = true

	-- borde animado del menu (Animator 7121): solo gira mientras la ventana es visible (abierta o minimizada en esfera)
	local spin = TweenService:Create(Converted["_UIGradient4"], TweenInfo.new(10, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false), {Rotation = -180})
	QBH.Track(Root.Destroying:Connect(function() spin:Cancel() end))

	local function areaCorner()
		local c = area:FindFirstChildWhichIsA("UICorner")
		if not c then c = Instance.new("UICorner") c.Parent = area end
		return c
	end

	-- ------------------------------------------------------------------------
	-- Resortes de posicion / tamano / rotacion (CloseOpen original)
	-- ------------------------------------------------------------------------
	local MenuPosXScale = Spring.new(0.7, 30, 160, startPos.X.Scale, 0, startPos.X.Scale, 1e-4)
	local MenuPosYScale = Spring.new(0.7, 45, 190, startPos.Y.Scale, 0, startPos.Y.Scale, 1e-4)
	local MenuPosXOffset = Spring.new(0.7, 30, 160, 0, 0, 0)
	local MenuPosYOffset = Spring.new(0.7, 45, 190, 0, 0, 0)
	local MenuSizeX = Spring.new(1, 25, 120, OPEN_W, 0, OPEN_W)
	local MenuSizeY = Spring.new(1, 25, 120, OPEN_H, 0, OPEN_H)
	local MenuRotation = Spring.new(1, 18, 100, 0, 0, 0)

	local shown = false
	local minimized = false
	local dialogOpen = false -- dialogo "+" abierto
	local openerDraggable = false -- true mientras esta minimizada (la esfera se puede arrastrar)
	local textHidden = false
	local closing -- tween que desvanece la capa de la esfera al expandir
	local lastPos = startPos
	local closedLastPos = UDim2.fromScale(0.5, 0.1)
	local parallax = Vector2.zero -- cuanto parallax esta sumado a las metas de posicion

	-- El "panel abierto" para el Performance Manager es la ventana visible y NO minimizada (la esfera no cuenta).
	local function updateUiState()
		QBH.Perf.SetUiActive(shown and not minimized)
	end
	updateUiState() -- la ventana empieza oculta: los efectos de UI quedan suspendidos hasta mostrarla

	local function setSpringPosGoal(u)
		parallax = Vector2.zero
		MenuPosXScale:SetGoal(u.X.Scale)
		MenuPosYScale:SetGoal(u.Y.Scale)
		MenuPosXOffset:SetGoal(u.X.Offset)
		MenuPosYOffset:SetGoal(u.Y.Offset)
	end
	local function setSpringSizeGoal(w, h)
		MenuSizeX:SetGoal(w)
		MenuSizeY:SetGoal(h)
	end
	local function goalPos() -- meta actual sin el parallax
		return UDim2.new(MenuPosXScale.Goal, MenuPosXOffset.Goal - parallax.X, MenuPosYScale.Goal, MenuPosYOffset.Goal - parallax.Y)
	end

	local cam = workspace.CurrentCamera
	local lastLook = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
	local uiOffset = Vector2.zero
	local function normalizeAngle(a)
		while a > math.pi do a -= 2 * math.pi end
		while a <= -math.pi do a += 2 * math.pi end
		return a
	end

	-- Resortes de la ventana: UNA tarea de Perf que avanza los 7 resortes y duerme cuando todos estan en reposo; cualquier
	-- cambio de meta (SetGoal) la despierta. Con la ventana quieta no se ejecuta nada por frame.
	local springs = {MenuPosXScale, MenuPosYScale, MenuPosXOffset, MenuPosYOffset, MenuSizeX, MenuSizeY, MenuRotation}
	Spring.OnWake = function() QBH.Perf.Resume("QBH.Window") end
	QBH.Perf.Add("QBH.Window", function(dt)
		if not shown then
			QBH.Perf.Suspend("QBH.Window")
			return
		end
		dt = math.min(dt, 0.1)
		local rest = true
		for _, s in ipairs(springs) do
			s:Step(dt)
			if not s:AtRest() then rest = false end
		end
		if rest then
			for _, s in ipairs(springs) do s.Offset, s.Velocity = s.Goal, 0 end
		end
		menu.Position = UDim2.new(MenuPosXScale.Offset, MenuPosXOffset.Offset, MenuPosYScale.Offset, MenuPosYOffset.Offset)
		menu.Size = UDim2.fromOffset(math.max(MenuSizeX.Offset, 1), math.max(MenuSizeY.Offset, 1))
		menu.Rotation = MenuRotation.Offset
		MenuRotation:SetGoal(0)
		if rest then QBH.Perf.Suspend("QBH.Window") end
	end, {event = "RenderStepped", suspended = true})

	-- Parallax con la camara: efecto de UI (ui = true), solo con el panel abierto. Solo toca las metas cuando el desplazamiento
	-- cambia de verdad; al reanudarse se descarta el movimiento de camara acumulado mientras estaba suspendido.
	QBH.Perf.OnUiState(function(active)
		if active then
			local c = workspace.CurrentCamera
			if c then lastLook = c.CFrame.LookVector end
			uiOffset = Vector2.zero
		end
	end)
	QBH.Perf.Add("QBH.Parallax", function()
		local camera = workspace.CurrentCamera
		if not camera then return end
		local look = camera.CFrame.LookVector
		local dYaw = normalizeAngle(math.atan2(look.X, look.Z) - math.atan2(lastLook.X, lastLook.Z))
		local dPitch = math.asin(math.clamp(look.Y, -1, 1)) - math.asin(math.clamp(lastLook.Y, -1, 1))
		lastLook = look
		local target = Vector2.new(dYaw * 15, dPitch * 15)
		uiOffset = uiOffset:Lerp(target, 0.2)
		if uiOffset.Magnitude < 0.02 and target.Magnitude < 0.02 then uiOffset = Vector2.zero end
		if not shown or openerDraggable then return end
		if uiOffset ~= parallax then
			MenuPosXOffset:SetGoal(MenuPosXOffset.Goal - parallax.X + uiOffset.X)
			MenuPosYOffset:SetGoal(MenuPosYOffset.Goal - parallax.Y + uiOffset.Y)
			parallax = uiOffset
		end
	end, {event = "RenderStepped", ui = true})

	local function hideCloseText()
		if textHidden then return end
		textHidden = true
		tween(closeLabel, 1, {TextTransparency = 1, BackgroundTransparency = 1})
	end

	-- ------------------------------------------------------------------------
	-- Minimizar a esfera / expandir
	-- ------------------------------------------------------------------------
	local function collapse(thrown) -- thrown = vector de velocidad si se lanzo la ventana
		hideCloseText()
		minimized = true
		if not thrown then lastPos = goalPos() end
		tween(menu, 2, {AnchorPoint = Vector2.new(0.5, 0.5)})
		if thrown then
			local here = menu.Position
			local far = Vector3.new(here.X.Offset + thrown.X * 10, here.Y.Offset + thrown.Y * 10, 0)
			local curve = Bezier.new(Vector3.new(here.X.Offset, here.Y.Offset, 0), far, Vector3.new(closedLastPos.X.Offset, closedLastPos.Y.Offset, 0))
			local pts = curve:GetPath(0.5)
			local mid = pts[math.ceil(#pts / 2)]
			setSpringPosGoal(UDim2.new(closedLastPos.X.Scale, mid.X, closedLastPos.Y.Scale, mid.Y))
			setSpringSizeGoal(ORB - thrown.Y * 2, ORB - thrown.Y * 2)
			task.wait(0.1)
			if not minimized then return end -- se expandio durante la espera
		end
		setSpringPosGoal(closedLastPos)
		setSpringSizeGoal(ORB, ORB)
		areaCorner().CornerRadius = UDim.new(0, 16)
		task.delay(thrown and 0.25 or 0.05, function() if minimized then list.Visible = false end end)
		orbLayer.Visible = true
		setHeaderVisible(false) -- [fix emblema] el texto del encabezado no debe verse fuera de la esfera
		openerDraggable = true
		if closing then closing:Cancel() closing = nil end
		tween(orbLayer, 0.5, {GroupTransparency = 0})
		updateUiState() -- minimizada: los efectos del panel se suspenden (la esfera sigue activa)
	end

	local function expand()
		minimized = false
		setHeaderVisible(true) -- [fix emblema]
		updateUiState()
		tween(menu, 0.5, {AnchorPoint = Vector2.new(0.5, 0)})
		local from = Vector3.new(closedLastPos.X.Offset, closedLastPos.Y.Offset, 0)
		local to = Vector3.new(lastPos.X.Offset, lastPos.Y.Offset, 0)
		local curve = Bezier.new(from, Vector3.new((from.X + to.X) / 2, to.Y + math.abs(to.Y - from.Y) * 2.5 * -math.sign(from.Y - to.Y), 0), to)
		local pts = curve:GetPath(0.2)
		task.spawn(function()
			for i, p in ipairs(pts) do
				if minimized or not shown then return end
				local a = i / #pts
				setSpringPosGoal(UDim2.new(
					closedLastPos.X.Scale + (lastPos.X.Scale - closedLastPos.X.Scale) * a, p.X,
					closedLastPos.Y.Scale + (lastPos.Y.Scale - closedLastPos.Y.Scale) * a, p.Y))
				task.wait() task.wait()
			end
		end)
		setSpringSizeGoal(OPEN_W, OPEN_H)
		openerDraggable = false
		areaCorner().CornerRadius = UDim.new(0, 0)
		list.Visible = true
		closing = tween(orbLayer, 0.5, {GroupTransparency = 1})
		local mine = closing
		mine.Completed:Once(function()
			if closing == mine and not minimized then orbLayer.Visible = false end
		end)
	end

	-- Evita que soltar un arrastre cuente como clic (la esfera y la barra superior son a la vez "asa" y boton)
	local function dragGuard(handle)
		-- moved: lo consume el clic (wasDrag). everMoved: lo lee DragEnded. Asi el resultado no depende de que evento llegue primero.
		local g = {moved = false, everMoved = false, origin = nil}
		QBH.Track(handle.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				g.moved, g.everMoved, g.origin = false, false, nil
			end
		end))
		function g.note(pos)
			g.origin = g.origin or pos
			local dx, dy = pos.X.Offset - g.origin.X.Offset, pos.Y.Offset - g.origin.Y.Offset
			if dx * dx + dy * dy > 64 then g.moved, g.everMoved = true, true end
		end
		function g.wasDrag()
			local m = g.moved
			g.moved = false
			return m
		end
		return g
	end

	local barGuard = dragGuard(closeArea)
	local orbGuard = dragGuard(opener)

	local MenuDrag = DraggableObject.new(closeArea, menu, false, true)
	local dragScaled = false
	MenuDrag.DragStarted = function() barGuard.origin = nil end
	MenuDrag.Dragged = function(pos)
		if minimized then return end
		pos = clampPos(pos)
		barGuard.note(pos)
		if barGuard.everMoved then
			local delta = pos - goalPos()
			MenuRotation:SetGoal(math.clamp(delta.X.Offset * 0.5, -25, 25))
			setSpringPosGoal(pos)
			if not dragScaled then
				dragScaled = true
				tween(menuScale, 0.6, {Scale = 0.95})
			end
		end
	end
	MenuDrag.DragEnded = function(vel)
		dragScaled = false
		if not dialogOpen then tween(menuScale, 0.6, {Scale = 1}) end
		if not barGuard.everMoved then return end
		if minimized then return end
		if math.abs(vel.Y) > 10 then
			task.spawn(collapse, vel)
		else
			lastPos = goalPos()
		end
	end
	MenuDrag:Enable()

	local OrbDrag = DraggableObject.new(opener, menu, false, true)
	OrbDrag.DragStarted = function() orbGuard.origin = nil end
	OrbDrag.Dragged = function(pos)
		if not openerDraggable then return end
		pos = clampPos(pos)
		orbGuard.note(pos)
		closedLastPos = pos
		setSpringPosGoal(pos)
	end
	OrbDrag:Enable()

	QBH.Track(closeArea.MouseButton1Click:Connect(function()
		if barGuard.wasDrag() or minimized then return end
		collapse(nil)
	end))
	QBH.Track(opener.MouseButton1Click:Connect(function()
		if orbGuard.wasDrag() or not minimized then return end
		expand()
	end))

	-- ------------------------------------------------------------------------
	-- Dialogo "+" (anadir modulo de GitHub): Add / Cancel / "+" de la lista
	-- ------------------------------------------------------------------------
	local function closeDialog()
		dialogOpen = false
		tween(menuScale, 1, {Scale = 1}, Enum.EasingStyle.Quad)
		tween(dialog, 1, {Position = UDim2.fromScale(0.5, -0.5)}, Enum.EasingStyle.Quad)
		dialogBox:ReleaseFocus()
	end
	local function openDialog()
		if dialogOpen then return end
		closePopup()
		dialogOpen = true
		tween(menuScale, 0.6, {Scale = 0.9}, Enum.EasingStyle.Quad)
		tween(dialog, 0.6, {Position = UDim2.fromScale(0.5, 0.5)}, Enum.EasingStyle.Quad)
	end
	local function submitDialog()
		local text = dialogBox.Text
		if not text:match("%S") then
			QBH.Notify("Write a GitHub address first", nil, "info", 3)
			return
		end
		closeDialog()
		dialogBox.Text = ""
		if QBH.GitHubUI then
			QBH.GitHubUI.Open(text)
		else
			QBH.Notify("GitHub Manager is not available", QBH.Palette.Danger, "x", 5)
		end
	end
	QBH.Track(Converted["_AddCustomModule1"].MouseButton1Click:Connect(openDialog))
	QBH.Track(Converted["_Add"].MouseButton1Click:Connect(submitDialog))
	QBH.Track(Converted["_Cancel"].MouseButton1Click:Connect(closeDialog))
	QBH.Track(dialogBox.FocusLost:Connect(function(enter) if enter and dialogOpen then submitDialog() end end))

	-- ------------------------------------------------------------------------
	-- Mostrar / ocultar la ventana completa
	-- ------------------------------------------------------------------------
	local firstShow = true
	local showToken = 0
	local function setShown(on)
		on = on and true or false
		if on == shown then return end
		shown = on
		updateUiState()
		showToken += 1
		local token = showToken
		closePopup()
		if on then
			if firstShow then
				firstShow = false
				MenuPosYScale.Offset, MenuPosYScale.Velocity = -0.6, 0 -- entra cayendo desde arriba, como el original
			end
			menuScale.Scale = 0.01
			menu.Visible = true
			spin:Play()
			QBH.Perf.Resume("QBH.Window") -- despierta los resortes (la ventana acaba de aparecer)
			tween(menuScale, 0.45, {Scale = 1}, Enum.EasingStyle.Back)
		else
			if dialogOpen then closeDialog() end
			local t = tween(menuScale, 0.2, {Scale = 0.01}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			t.Completed:Once(function()
				if token == showToken and not shown then
					menu.Visible = false
					spin:Pause()
				end
			end)
		end
	end

	QBH.Menu = {
		Show = function() setShown(true) end,
		Hide = function() setShown(false) end,
		-- Sin boton flotante: Toggle muestra la ventana si estaba oculta; si no, la minimiza a esfera o la expande
		Toggle = function()
			if not shown then setShown(true) elseif minimized then expand() else collapse(nil) end
		end,
		IsShown = function() return shown end,
		Minimize = function() if shown and not minimized then collapse(nil) end end,
		Expand = function() if shown and minimized then expand() end end,
	}

	-- ------------------------------------------------------------------------
	-- v2: el boton flotante _QBHToggle de la v1 ya no existe. La ventana se abre y se cierra con la esfera (minimizar / expandir).
	-- Si cambia el tamano de pantalla (rotar el movil) con la ventana minimizada, la esfera se mantiene visible.
	-- ------------------------------------------------------------------------
	QBH.Track(Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not minimized then return end
		local vp = Root.AbsoluteSize
		if vp.X <= 0 or vp.Y <= 0 then return end
		local m = ORB / 2 + 6
		local x = math.clamp(closedLastPos.X.Scale * vp.X + closedLastPos.X.Offset, m, vp.X - m)
		local y = math.clamp(closedLastPos.Y.Scale * vp.Y + closedLastPos.Y.Offset, m, vp.Y - m)
		closedLastPos = UDim2.new(closedLastPos.X.Scale, x - closedLastPos.X.Scale * vp.X, closedLastPos.Y.Scale, y - closedLastPos.Y.Scale * vp.Y)
		setSpringPosGoal(closedLastPos)
	end))

	-- Atajo de teclado: Alt izquierdo + Y (el mismo del original) muestra la ventana o la minimiza / expande
	QBH.Track(UserInputService.InputBegan:Connect(function(inp, processed)
		if processed then return end
		if inp.KeyCode == Enum.KeyCode.Y and UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then QBH.Menu.Toggle() end
	end))
end

-- ============================================================================
-- [QBH v2] PARTE 10a: Murder Mystery 2 (modulo interno): ESP, prediccion y circulo FOV
-- Original: Murder Mystery 2 5273-6800 (reescrito con la API shared.CreateTab -> AddSection -> Add*), ESPIndicator 2811
-- (reemplazado por un ESP propio y compacto), miniFling minificado (reescrito legible), Init 4813 (arranque).
-- Se registra con MM.RegisterBuiltin: aparece en la pestana Modules y se puede desactivar/recargar como cualquier modulo.
-- Eliminado por no servir: Auto-shoot y Coin magnet (sin interfaz en el original), motor de prediccion AI de YARHM
-- (red inexistente; sustituido por un predictor propio con auto-calibracion opcional), "Ignore knife throws (doesn't work)", Flee the Facility / Universal / Forsaken / FlyUtility.
-- v2 (rendimiento, sin cambiar ninguna funcion de MM2): los lazos por frame del modulo pasan al Performance Manager (QBH.Perf):
--   ESP     -> tarea "QBH.MM2.ESP"   (RenderStepped) solo corre mientras hay entradas; sin flechas revisa a 4 Hz
--   Historial de jugadores -> "QBH.MM2.Track" (Heartbeat) solo registra si el predictor / cuchillo / auto-calibracion estan activos
--   Circulo FOV -> "QBH.MM2.FOV" (RenderStepped, en la Parte 10b) solo mientras el circulo existe
--   El estado de la calibracion en pantalla solo se refresca con el panel abierto.
-- ============================================================================
do
	local MM = QBH.ModuleManager
	local RED = Color3.fromRGB(235, 70, 70)
	local ARROW_IMAGE = "rbxassetid://97136202386756"

	-- ------------------------------------------------------------------------
	-- ESP compacto: Highlight + etiqueta + flecha en el borde de la pantalla cuando el objetivo esta fuera de vista
	-- ------------------------------------------------------------------------
	local ESP = {}
	ESP.__index = ESP

	function ESP.new()
		local gui = Instance.new("ScreenGui")
		gui.Name = "QBH_ESP"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 5
		local ok = pcall(function() gui.Parent = Root.Parent end)
		if not ok or not gui.Parent then gui.Parent = game:GetService("CoreGui") end
		local self = setmetatable({Gui = gui, Groups = {}, HasArrow = false, NextCheck = 0}, ESP)
		-- v2: sin RenderStepped permanente. Tarea de Perf en pausa: Add la despierta y _update la duerme al quedarse sin entradas
		self.Task = QBH.Perf.Add("QBH.MM2.ESP", function() self:_update() end, {event = "RenderStepped", suspended = true})
		return self
	end

	local function destroyEntry(e)
		for _, inst in ipairs(e.Instances) do pcall(function() inst:Destroy() end) end
		e.Dead = true
	end

	-- opts: Group, Color, Label (texto), Arrow (bool), ArrowSize (px)
	function ESP:Add(target, opts)
		local group = opts.Group or "default"
		local list = self.Groups[group]
		if not list then
			list = {}
			self.Groups[group] = list
		end
		local color = opts.Color or Color3.new(1, 1, 0)
		local e = {Target = target, Instances = {}, Dead = false}

		local hl = Instance.new("Highlight")
		hl.Adornee = target
		hl.FillColor, hl.OutlineColor = color, color
		hl.FillTransparency, hl.OutlineTransparency = 0.7, 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = self.Gui
		table.insert(e.Instances, hl)

		if opts.Label then
			local bb = Instance.new("BillboardGui")
			bb.Adornee = target
			bb.AlwaysOnTop = true
			bb.Size = UDim2.fromOffset(120, 24)
			bb.StudsOffset = Vector3.new(0, 3, 0)
			bb.MaxDistance = math.huge
			bb.Parent = self.Gui
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Font = Enum.Font.GothamBold
			text.TextScaled = true
			text.Text = opts.Label
			text.TextColor3 = color
			text.TextStrokeTransparency = 0.4
			text.Parent = bb
			table.insert(e.Instances, bb)
		end

		if opts.Arrow then
			local size = opts.ArrowSize or 40
			local arrow = Instance.new("ImageLabel")
			arrow.AnchorPoint = Vector2.new(0.5, 0.5)
			arrow.Size = UDim2.fromOffset(size, size)
			arrow.BackgroundTransparency = 1
			arrow.Image = ARROW_IMAGE
			arrow.ImageColor3 = color
			arrow.Visible = false
			arrow.Parent = self.Gui
			e.Arrow = arrow
			table.insert(e.Instances, arrow)
		end

		table.insert(list, e)
		if opts.Arrow then self.HasArrow = true end
		self.NextCheck = 0
		if QBH.Perf.Tasks["QBH.MM2.ESP"] == self.Task then QBH.Perf.Resume("QBH.MM2.ESP") end
		return e
	end

	function ESP:RemoveGroup(name)
		local list = self.Groups[name]
		if not list then return end
		for _, e in ipairs(list) do destroyEntry(e) end
		self.Groups[name] = nil
	end

	function ESP:Clear()
		for name in pairs(table.clone(self.Groups)) do self:RemoveGroup(name) end
	end

	function ESP:_update()
		-- sin flechas solo hace falta comprobar que los objetivos sigan existiendo: 4 veces por segundo bastan
		local now = os.clock()
		if not self.HasArrow and now < self.NextCheck then return end
		self.NextCheck = now + 0.25
		local hasArrow = false
		local cam = workspace.CurrentCamera
		for name, list in pairs(self.Groups) do
			for i = #list, 1, -1 do
				local e = list[i]
				if e.Dead or not e.Target.Parent then -- el objetivo desaparecio (personaje muerto, objeto recogido)
					destroyEntry(e)
					table.remove(list, i)
				elseif e.Arrow and cam then
					hasArrow = true
					local target = e.Target
					local pos = target:IsA("Model") and target:GetPivot().Position or target.Position
					local _, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						e.Arrow.Visible = false
					else
						local vp = cam.ViewportSize
						local rel = cam.CFrame:PointToObjectSpace(pos)
						local dir = Vector2.new(rel.X, -rel.Y)
						dir = dir.Magnitude > 1e-4 and dir.Unit or Vector2.new(0, -1)
						local half = vp / 2 - Vector2.new(50, 50)
						local k = math.min(half.X / math.max(math.abs(dir.X), 1e-4), half.Y / math.max(math.abs(dir.Y), 1e-4))
						local p = vp / 2 + dir * k
						e.Arrow.Position = UDim2.fromOffset(p.X, p.Y)
						e.Arrow.Rotation = math.deg(math.atan2(dir.X, -dir.Y))
						e.Arrow.Visible = true
					end
				end
			end
			if #list == 0 then self.Groups[name] = nil end
		end
		self.HasArrow = hasArrow
		if next(self.Groups) == nil then QBH.Perf.Suspend("QBH.MM2.ESP") end -- nada que dibujar: la tarea duerme hasta el proximo Add
	end

	function ESP:Destroy()
		if QBH.Perf.Tasks["QBH.MM2.ESP"] == self.Task then QBH.Perf.Remove("QBH.MM2.ESP") end
		self.Task = nil
		self:Clear()
		pcall(function() self.Gui:Destroy() end)
	end

	-- ------------------------------------------------------------------------
	-- Modulo Murder Mystery 2
	-- ------------------------------------------------------------------------
	local function run()
		local localplayer = Players.LocalPlayer
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local alive = true
		local conns, cleanups = {}, {}

		local function say(text, color, icon, duration) QBH.Notify(text, color, icon, duration) end
		local function connect(signal, fn)
			local c = signal:Connect(fn)
			table.insert(conns, c)
			return c
		end
		-- Todo callback de la UI corre en su propio hilo y con captura de errores
		local function act(label, fn)
			return function(...)
				local args = table.pack(...)
				task.spawn(QBH.Safe, "MM2 " .. label, fn, table.unpack(args, 1, args.n))
			end
		end

		API.OnUnload(function()
			alive = false
			for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
			for _, fn in ipairs(cleanups) do pcall(fn) end
		end)

		-- ¿Es realmente MM2? (el original pregunta si no existe la carpeta Remotes)
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
		local playerData = {}
		if not remotes then
			local choice = FUNCTIONS.ask("Not MM2", "Looks like this game isn't Murder Mystery 2. Load the module anyway?", {"Load", "No"})
			if choice ~= "Load" then
				say("MM2 module disabled. Turn it on from the Modules tab if you change your mind.", RED, "x", 6)
				MM.SetEnabled("builtin/mm2", false)
				return
			end
		else
			local gameplay = remotes:WaitForChild("Gameplay", 5)
			local changed = gameplay and gameplay:WaitForChild("PlayerDataChanged", 5)
			if changed then
				connect(changed.OnClientEvent, function(data)
					playerData = type(data) == "table" and data or {}
					if QBH.MM2 then QBH.MM2.QueueReload() end
				end)
			end
		end

		-- --------------------------------------------------------------------
		-- Roles y utilidades
		-- --------------------------------------------------------------------
		local function hasTool(player, toolName)
			local backpack = player:FindFirstChildOfClass("Backpack")
			if backpack and backpack:FindFirstChild(toolName) then return true end
			return player.Character ~= nil and player.Character:FindFirstChild(toolName) ~= nil
		end

		local function findRole(toolName, roleName, skipMe)
			for _, p in ipairs(Players:GetPlayers()) do
				if not (skipMe and p == localplayer) and hasTool(p, toolName) then return p end
			end
			for name, data in pairs(playerData) do
				if type(data) == "table" and data.Role == roleName then
					local p = Players:FindFirstChild(name)
					if p and not (skipMe and p == localplayer) then return p end
				end
			end
			return nil
		end
		local function findMurderer() return findRole("Knife", "Murderer") end
		local function findSheriff() return findRole("Gun", "Sheriff") end
		local function findSheriffNotMe() return findRole("Gun", "Sheriff", true) end

		local function isMap(o) return o:FindFirstChild("CoinContainer") ~= nil and o:FindFirstChild("Spawns") ~= nil end
		local function getMap()
			for _, o in ipairs(workspace:GetChildren()) do
				if isMap(o) then return o end
			end
			return nil
		end

		local function rootOf(player)
			local char = player and player.Character
			return char and char:FindFirstChild("HumanoidRootPart")
		end

		local function findNearestPlayer()
			local mine = rootOf(localplayer)
			if not mine then return nil end
			local best, bestDist = nil, math.huge
			for _, p in ipairs(Players:GetPlayers()) do
				local r = p ~= localplayer and rootOf(p)
				if r then
					local d = (mine.Position - r.Position).Magnitude
					if d < bestDist then best, bestDist = p, d end
				end
			end
			return best
		end

		-- Equipa una herramienta del Backpack y la devuelve (nil si no la tienes)
		local function equip(toolName)
			local char = localplayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum then return nil end
			local tool = char:FindFirstChild(toolName)
			if tool then return tool end
			local backpack = localplayer:FindFirstChildOfClass("Backpack")
			tool = backpack and backpack:FindFirstChild(toolName)
			if not tool then return nil end
			hum:EquipTool(tool)
			return char:WaitForChild(toolName, 2)
		end

		local function handPosition()
			local char = localplayer.Character
			local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart"))
			return hand and hand.Position
		end

		-- --------------------------------------------------------------------
		-- Estado de las funciones
		-- --------------------------------------------------------------------
		local playerESP, gunESP, trapESP, hideMyESP = false, false, false, false
		local shootOffset, pingMult = 2.8, 1
		local instakill, spawnKnifeAtTarget, autoKnife, autoGetGun, killAura = false, false, false, false, false
		local timerOn, timerLabel = false, nil

		local esp = ESP.new()
		table.insert(cleanups, function() esp:Destroy() end)

		-- --------------------------------------------------------------------
		-- Prediccion de posicion
		-- Reemplaza al motor "AI" de YARHM (llamaba a una red externa que no existe) por un predictor propio:
		--   1) historial por jugador (Heartbeat)      2) velocidad filtrada (EMA) + aceleracion medida
		--   3) compensacion de latencia               4) saltos / gravedad
		--   5) comprobacion de paredes (raycast)      +) "intencion": hacia donde empuja MoveDirection
		-- Si el predictor esta apagado o aun no tiene datos del objetivo, se usa la formula lineal original.
		-- --------------------------------------------------------------------
		local SP = {
			on = true, mode = "Exact", autocal = false, influence = 0.7,
			window = 0.5, smoothing = 0.7, accelW = 0, intentW = 1,
			latencyW = 1, refPing = 80, jumpW = 1, wallCheck = true, wallMargin = 1.5,
		}
		local SP_DEFAULTS = table.clone(SP)
		local MIN_SAMPLES = 40 -- evaluaciones necesarias para fiarse de lo aprendido
		local TAU = 0.08 -- constante de tiempo con la que un personaje alcanza la velocidad que pide MoveDirection

		-- Controles de la interfaz que el motor actualiza (se asignan al construir la interfaz)
		local autocalToggle, calStatus, learnStatus, shotStatus, sliderRefs, aimStatus, knifeModeText
		local KP -- (v2) declarado aqui para que la tarea de historial lea KP.on; se rellena mas abajo (opciones del cuchillo)

		-- Aprendizaje (auto-calibracion): window y accel "aprendidos". Se guardan entre sesiones.
		local learnedSaved = QBH.Settings:get("mm2Learned")
		if type(learnedSaved) ~= "table" then learnedSaved = {} end
		local cal = {
			window = tonumber(learnedSaved.window) or SP.window,
			accel = tonumber(learnedSaved.accel) or SP.accelW,
			n = tonumber(learnedSaved.n) or 0,
			bestErr = nil, sliderErr = nil, dirty = false,
		}
		local WINDOWS = {0.2, 0.35, 0.5, 0.75, 1.0}
		local ACCELS = {0, 0.25, 0.5, 0.75, 1.0, 1.25}
		local scores, pending, lastSnap = {}, {}, 0

		local function resetScores()
			scores = {}
			for wi = 1, #WINDOWS do
				for ai = 1, #ACCELS do scores[(wi - 1) * #ACCELS + ai] = {err = 0, n = 0} end
			end
			scores.slider = {err = 0, n = 0}
			cal.bestErr, cal.sliderErr = nil, nil
		end
		resetScores()
		local function isReady() return cal.n >= MIN_SAMPLES end

		-- Historial por jugador -----------------------------------------------------------------------
		local trackers = {}
		QBH.Perf.Add("QBH.MM2.Track", function()
			-- v2: si ninguna funcion que usa prediccion esta activa no se registra nada (antes corria siempre)
			if not (SP.on or SP.autocal or (KP and KP.on)) then
				if next(trackers) ~= nil then table.clear(trackers) end
				return
			end
			local now = os.clock()
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= localplayer then
					local root = rootOf(p)
					if root then
						local tr = trackers[p]
						if not tr then
							tr = {samples = {}, v = Vector3.zero}
							trackers[p] = tr
						end
						local pos = root.Position
						local last = tr.last
						if last then
							local dt = now - last.t
							if dt > 0.5 or (pos - last.pos).Magnitude > 50 then -- hueco largo o teletransporte: reiniciar
								tr.samples, tr.v, last = {}, Vector3.zero, nil
							elseif dt > 0.001 then
								local alpha = 1 - SP.smoothing ^ (dt * 60)
								tr.v = tr.v + ((pos - last.pos) / dt - tr.v) * alpha
							end
						end
						local sample = {t = now, pos = pos, v = tr.v}
						tr.last = sample
						local list = tr.samples
						list[#list + 1] = sample
						while #list > 2 and now - list[1].t > 2 do table.remove(list, 1) end
					else
						trackers[p] = nil
					end
				end
			end
		end, {event = "Heartbeat"})
		table.insert(cleanups, function() QBH.Perf.Remove("QBH.MM2.Track") end)
		connect(Players.PlayerRemoving, function(p) trackers[p] = nil end)

		-- Aceleracion horizontal medida: (v_ahora - v_hace window/2) / tiempo transcurrido
		local function estimateAccel(tr, now, window)
			local ref
			for i = #tr.samples, 1, -1 do
				if tr.samples[i].t <= now - window * 0.5 then ref = tr.samples[i] break end
			end
			if not ref then return Vector3.zero end
			local span = now - ref.t
			if span < 0.05 then return Vector3.zero end
			local a = (tr.v - ref.v) / span
			a = Vector3.new(a.X, 0, a.Z)
			if a.Magnitude > 100 then a = a.Unit * 100 end
			return a
		end

		-- Foto del estado del objetivo (nil si aun no hay datos fiables)
		local function snapshot(player, window)
			local tr = trackers[player]
			local char = player and player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = rootOf(player)
			if not (tr and tr.last and hum and root and #tr.samples >= 4) then return nil end
			local now = os.clock()
			if now - tr.last.t > 0.25 or now - tr.samples[1].t < 0.12 then return nil end
			local v = tr.v
			local md = hum.MoveDirection
			return {
				tr = tr, now = now, root = root, v = v, vh = Vector3.new(v.X, 0, v.Z),
				a = estimateAccel(tr, now, window), air = hum.FloorMaterial == Enum.Material.Air,
				md = Vector3.new(md.X, 0, md.Z), walk = hum.WalkSpeed,
			}
		end

		-- Desplazamiento esperado tras T segundos
		local function displacement(s, a, T, accelW, intentW, jumpW)
			local vh = s.vh
			local t = T
			local acc = a * accelW
			if acc.Magnitude > 0.01 and vh.Magnitude > 0.1 then
				local apar = acc:Dot(vh.Unit)
				if apar < -0.01 then t = math.min(T, vh.Magnitude / -apar) end -- frenando: se detiene, no retrocede
			end
			local d = vh * t + acc * (0.5 * t * t)
			if intentW > 0 and s.walk > 0 then
				d = d + (s.md * s.walk - vh) * (intentW * (T - TAU * (1 - math.exp(-T / TAU))))
			end
			local maxD = math.max(s.walk, 16) * 1.5 * T + 1
			if d.Magnitude > maxD then d = d.Unit * maxD end
			local dy = 0
			if s.air then dy = math.max((s.v.Y * T - 0.5 * workspace.Gravity * T * T) * jumpW, -6) end
			return d + Vector3.new(0, dy, 0)
		end

		-- Horizonte de prediccion: offset/9 s (equivale al avance lineal original a 16 studs/s) +- latencia
		local function horizon(offset)
			local T = offset / 9 + SP.latencyW * (localplayer:GetNetworkPing() - SP.refPing / 1000)
			return math.clamp(T, 0.02, 1)
		end

		local function wallClamp(origin, predicted)
			if not SP.wallCheck then return predicted end
			local dir = predicted - origin
			local dist = dir.Magnitude
			if dist < 0.1 then return predicted end
			local exclude = {}
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Character then exclude[#exclude + 1] = p.Character end
			end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = exclude
			params.RespectCanCollide = true
			local hit = workspace:Raycast(origin, dir, params)
			if not hit then return predicted end
			return origin + dir.Unit * math.max(0, hit.Distance - SP.wallMargin)
		end

		-- Parametros efectivos. Exact: exactamente los sliders. Guided: los sliders se acercan a lo aprendido
		-- (influencia 0 = sliders, 1 = aprendido); sin datos aprendidos equivale a Exact.
		local function effectiveParams()
			local w, a = SP.window, SP.accelW
			if SP.mode == "Guided" and isReady() then
				w = w + (cal.window - w) * SP.influence
				a = a + (cal.accel - a) * SP.influence
			end
			return w, a
		end

		local function basicPosition(target, offset)
			local char = target and target.Character
			local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart"))
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not torso or not hum then return nil end
			local pingMs = localplayer:GetNetworkPing() * 1000
			local scaled = offset * (1 + pingMs * (pingMult - 1) * 0.01)
			return torso.Position + (torso.AssemblyLinearVelocity * Vector3.new(0.75, 0.5, 0.75)) * (scaled / 15) + hum.MoveDirection * scaled
		end

		local function smartPosition(target, offset)
			local w, a = effectiveParams()
			local s = snapshot(target, w)
			if not s then return nil end
			local char = target.Character
			local torso = char:FindFirstChild("UpperTorso") or s.root
			local origin = torso.Position
			local d = displacement(s, s.a, horizon(offset), a, SP.intentW, SP.jumpW)
			return wallClamp(origin, origin + d)
		end

		local function predictedPosition(target, offset)
			if SP.on then
				local ok, p = pcall(smartPosition, target, offset)
				if ok and p then return p end
			end
			return basicPosition(target, offset)
		end

		-- Auto-calibracion: backtesting continuo -------------------------------------------------------
		-- Cada 0.1 s se guarda una foto del objetivo en movimiento; T segundos despues se compara cada combinacion
		-- (ventana x peso de aceleracion) con donde esta de verdad. Solo aprende window y accel: el avance
		-- (offset) no es observable desde aqui (depende del retraso real del servidor), asi que sigue siendo manual.
		local function positionAt(tr, t)
			local list = tr.samples
			if #list < 2 or t < list[1].t or t > list[#list].t then return nil end
			for i = #list, 2, -1 do
				local b, a = list[i], list[i - 1]
				if a.t <= t then
					local f = (t - a.t) / math.max(b.t - a.t, 1e-4)
					return a.pos:Lerp(b.pos, f)
				end
			end
			return nil
		end

		local function calibrationTarget()
			local m = findMurderer()
			if m and m ~= localplayer and rootOf(m) then return m end
			return findNearestPlayer()
		end

		local function ewma(entry, err)
			if entry.n == 0 then entry.err = err else entry.err = entry.err + (err - entry.err) * 0.03 end
			entry.n = entry.n + 1
		end

		local function scorePending(now)
			local i = 1
			while i <= #pending do
				local rec = pending[i]
				if now >= rec.due then
					table.remove(pending, i)
					local tr = trackers[rec.player]
					local actual = tr and positionAt(tr, rec.due)
					if actual then
						for wi = 1, #WINDOWS do
							for ai = 1, #ACCELS do
								local p = rec.base + displacement(rec.s, rec.accs[wi], rec.T, ACCELS[ai], SP.intentW, SP.jumpW)
								ewma(scores[(wi - 1) * #ACCELS + ai], (p - actual).Magnitude)
							end
						end
						local p = rec.base + displacement(rec.s, rec.accSlider, rec.T, SP.accelW, SP.intentW, SP.jumpW)
						ewma(scores.slider, (p - actual).Magnitude)
						cal.n = cal.n + 1
						cal.dirty = true
					end
				else
					i = i + 1
				end
			end
			-- mejor candidato -> mover lo aprendido hacia el
			if cal.n >= 5 then
				local bestIdx, bestErr
				for idx = 1, #WINDOWS * #ACCELS do
					local e = scores[idx]
					if e.n >= MIN_SAMPLES and (not bestErr or e.err < bestErr) then bestIdx, bestErr = idx, e.err end
				end
				if bestIdx then
					local wi, ai = math.floor((bestIdx - 1) / #ACCELS) + 1, (bestIdx - 1) % #ACCELS + 1
					cal.window = cal.window + (WINDOWS[wi] - cal.window) * 0.15
					cal.accel = cal.accel + (ACCELS[ai] - cal.accel) * 0.15
					cal.bestErr = bestErr
					cal.sliderErr = scores.slider.n >= MIN_SAMPLES and scores.slider.err or nil
				end
			end
		end

		local function calibrateStep()
			local now = os.clock()
			scorePending(now)
			if now - lastSnap < 0.1 or #pending >= 20 then return end
			local target = calibrationTarget()
			if not target then return end
			local s = snapshot(target, SP.window)
			if not s or s.vh.Magnitude < 3 then return end
			lastSnap = now
			local T = horizon(shootOffset)
			local accs = {}
			for wi, w in ipairs(WINDOWS) do accs[wi] = estimateAccel(s.tr, now, w) end
			pending[#pending + 1] = {
				player = target, s = s, T = T, due = now + T, accs = accs, accSlider = s.a,
				base = (target.Character:FindFirstChild("UpperTorso") or s.root).Position,
			}
		end

		local function saveLearned()
			if not cal.dirty then return end
			cal.dirty = false
			QBH.Settings:set("mm2Learned", {window = cal.window, accel = cal.accel, n = math.min(cal.n, 100000)})
		end
		table.insert(cleanups, saveLearned)

		-- Estadisticas de disparos (solo informativas): un disparo cuenta como baja si el objetivo muere o desaparece en 1.2 s
		local shots = {total = 0, kills = 0, open = {}}
		local function logShot(target)
			if not target then return end
			shots.total = shots.total + 1
			shots.open[#shots.open + 1] = {player = target, t = os.clock()}
		end
		local function resolveShots(now)
			for i = #shots.open, 1, -1 do
				local rec = shots.open[i]
				local hum = rec.player.Character and rec.player.Character:FindFirstChildOfClass("Humanoid")
				local dead = (not hum) or hum.Health <= 0 or rec.player.Parent == nil
				if dead then
					shots.kills = shots.kills + 1
					table.remove(shots.open, i)
				elseif now - rec.t > 1.2 then
					table.remove(shots.open, i)
				end
			end
		end

		local function refreshStatus()
			if calStatus then
				local text, kind
				if not SP.autocal then text, kind = "Off", "info"
				elseif isReady() then text, kind = ("Ready (%d tests)"):format(cal.n), "ok"
				else text, kind = ("Learning %d/%d"):format(cal.n, MIN_SAMPLES), "warn" end
				calStatus:SetValue(text, kind)
			end
			if learnStatus then
				if cal.n == 0 then
					learnStatus:SetValue("No data yet", "info")
				else
					local text = ("window %.2f  accel %.2f"):format(cal.window, cal.accel)
					if cal.bestErr and cal.sliderErr then
						text = text .. ("  |  err %.2f vs %.2f"):format(cal.bestErr, cal.sliderErr)
					end
					learnStatus:SetValue(text, isReady() and "ok" or "info")
				end
			end
			if shotStatus then
				shotStatus:SetValue(("%d kills / %d shots"):format(shots.kills, shots.total), "info")
			end
			if aimStatus and knifeModeText then
				local text, kind = knifeModeText()
				aimStatus:SetValue(text, kind)
			end
		end

		do
			local fails, statusAt, saveAt = 0, 0, os.clock()
			task.spawn(function()
				while alive do
					task.wait(0.1)
					local now = os.clock()
					if SP.autocal then
						local ok, err = pcall(calibrateStep)
						if ok then
							fails = 0
						else
							fails = fails + 1
							warn("[QBH] MM2 calibration:", err)
							if fails >= 3 then
								SP.autocal = false
								if autocalToggle then autocalToggle:SetValue(false) end
								say("Auto-calibration disabled after repeated errors (see console).", RED, "x")
							end
						end
					end
					pcall(resolveShots, now)
					if now - statusAt >= 0.5 and QBH.Perf.UiActive then statusAt = now pcall(refreshStatus) end
					if now - saveAt >= 10 then saveAt = now pcall(saveLearned) end
				end
			end)
		end

		-- --------------------------------------------------------------------
		-- Opciones de Gun / Knife: wall check, jugadores como obstaculo, FOV "closest to aim", prediccion del cuchillo
		-- --------------------------------------------------------------------
		local UIS = game:GetService("UserInputService")
		local TweenService = game:GetService("TweenService")

		-- GO = opciones de la pistola | KP = opciones del cuchillo
		local GO = {quick = false, holster = 40, wall = false, players = false}
		KP = {
			on = true, speed = 100, boostOn = false, boost = 25, straight = true,
			wall = false, players = false, aim = false, fov = 150, show = false, frozen = false,
		}

		local function headPosition()
			local char = localplayer.Character
			local head = char and char:FindFirstChild("Head")
			return head and head.Position
		end

		-- ¿Hay algo entre `from` y `to`? Devuelve (bloqueado, "wall" | "player").
		-- wallOn: cuentan las paredes. playersOn: tambien cuentan los demas jugadores (el objetivo y tu personaje nunca bloquean).
		-- Sin playersOn el rayo ignora a todos los personajes, asi un jugador no tapa una pared que haya detras.
		local function lineBlocked(from, to, targetChar, wallOn, playersOn)
			if not (wallOn or playersOn) then return false end
			local dir = to - from
			if dir.Magnitude < 0.5 then return false end
			local mine = localplayer.Character
			local exclude = {}
			if mine then exclude[#exclude + 1] = mine end
			if targetChar then exclude[#exclude + 1] = targetChar end
			if not playersOn then
				for _, p in ipairs(Players:GetPlayers()) do
					local c = p.Character
					if c and c ~= mine and c ~= targetChar then exclude[#exclude + 1] = c end
				end
			end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = exclude
			params.RespectCanCollide = true
			local hit = workspace:Raycast(from, dir, params)
			if not hit then return false end
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then return playersOn, "player" end
			return wallOn, "wall"
		end

		-- Shift lock: raton bloqueado al centro (PC) o rotacion relativa a la camara (boton de shift lock en movil).
		-- En primera persona el raton tambien se bloquea, por eso se exige que la camara este separada de la cabeza.
		local function isShiftlock()
			local cam = workspace.CurrentCamera
			local char = localplayer.Character
			local head = char and char:FindFirstChild("Head")
			if not (cam and head) then return false end
			local locked = UIS.MouseBehavior == Enum.MouseBehavior.LockCenter
			if not locked then
				local ok, rot = pcall(function() return UserSettings():GetService("UserGameSettings").RotationType end)
				locked = ok and rot == Enum.RotationType.CameraRelative
			end
			if not locked then return false end
			return (cam.CFrame.Position - head.Position).Magnitude > 1.2
		end

		-- Objetivo del cuchillo.
		--  "closest to aim" apagado: el jugador mas cercano (comportamiento original).
		--  Encendido: solo jugadores vivos dentro del FOV (circulo centrado en la pantalla). Con shift lock se elige el mas
		--  cercano a la mira (distancia en pantalla); sin shift lock, el mas cercano a ti dentro del FOV.
		-- requireFov = true fuerza el modo FOV (lo usa el circulo de vista previa).
		local function pickKnifeTarget(requireFov)
			if not (KP.aim or requireFov) then return findNearestPlayer() end
			local cam = workspace.CurrentCamera
			local mine = rootOf(localplayer)
			if not (cam and mine) then return nil end
			local center = cam.ViewportSize / 2
			local shift = isShiftlock()
			local origin = headPosition() or mine.Position
			local best, bestScore
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= localplayer then
					local root = rootOf(p)
					local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					if root and hum and hum.Health > 0 then
						local v = cam:WorldToViewportPoint(root.Position)
						if v.Z > 0 then
							local screenDist = (Vector2.new(v.X, v.Y) - center).Magnitude
							if screenDist <= KP.fov then
								local score = shift and screenDist or (root.Position - mine.Position).Magnitude
								if (not bestScore or score < bestScore)
									and not lineBlocked(origin, root.Position, p.Character, KP.wall, KP.players) then
									best, bestScore = p, score
								end
							end
						end
					end
				end
			end
			return best
		end

		-- 1.0 si el objetivo corre en linea recta; baja hacia 0 si cambio de rumbo en los ultimos 0.4 s
		local function straightness(s)
			local list = s.tr.samples
			local ref
			for i = #list, 1, -1 do
				if list[i].t <= s.now - 0.4 then ref = list[i] break end
			end
			if not ref then return 1 end
			local v0 = Vector3.new(ref.v.X, 0, ref.v.Z)
			if v0.Magnitude < 3 or s.vh.Magnitude < 3 then return 1 end
			return math.max(v0.Unit:Dot(s.vh.Unit), 0)
		end

		-- Punto de apuntado del cuchillo. A diferencia de la pistola (instantanea) el proyectil tarda distancia/velocidad en llegar
		-- (~100 studs/s: unas 6 veces mas rapido que caminar a 16), asi que el tiempo de vuelo depende de la distancia al punto
		-- donde estara el objetivo; se resuelve iterando. Devuelve el punto y el tiempo de vuelo; nil si no hay datos.
		local function knifeAim(target, from)
			local fallback = function() return predictedPosition(target, shootOffset + 1) end
			if not KP.on then return fallback() end
			local w, a = effectiveParams()
			local s = snapshot(target, w)
			if not s then return fallback() end
			local torso = target.Character:FindFirstChild("UpperTorso") or s.root
			local origin = torso.Position
			local speed = math.max(KP.speed, 20)
			local latency = math.clamp(SP.latencyW * (localplayer:GetNetworkPing() - SP.refPing / 1000), -0.1, 0.5)
			local k = 1
			if KP.boostOn then k = k * (1 + KP.boost / 100) end
			if KP.straight then k = k * (0.6 + 0.4 * straightness(s)) end
			local d, T = Vector3.zero, 0
			for _ = 1, 3 do
				T = math.clamp((origin + d - from).Magnitude / speed + latency, 0.02, 1.5)
				d = displacement(s, s.a, T, a, SP.intentW, SP.jumpW)
				d = Vector3.new(d.X * k, d.Y, d.Z * k)
			end
			return wallClamp(origin, origin + d), T
		end

		-- Circulo del FOV (borde dorado animado; el relleno y el punto pasan a verde cuando hay un objetivo valido) -----
		local COLOR_IDLE, COLOR_HIT = Color3.fromRGB(212, 175, 55), Color3.fromRGB(60, 255, 120)
		local GOLD = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 78, 18)),
			ColorSequenceKeypoint.new(0.18, Color3.fromRGB(184, 134, 11)),
			ColorSequenceKeypoint.new(0.34, Color3.fromRGB(232, 190, 70)),
			ColorSequenceKeypoint.new(0.46, Color3.fromRGB(255, 243, 176)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(255, 252, 225)),
			ColorSequenceKeypoint.new(0.60, Color3.fromRGB(226, 178, 56)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(150, 105, 20)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 78, 18)),
		})
		local fov = {nextPick = 0}

		local function applyFovAnimation()
			for _, tw in ipairs({fov.tween, fov.tween2}) do
				if tw then pcall(function() if KP.frozen then tw:Pause() else tw:Play() end end) end
			end
		end

		local function destroyFov()
			for _, tw in ipairs({fov.tween, fov.tween2}) do
				if tw then pcall(function() tw:Cancel() end) end
			end
			if fov.gui then pcall(function() fov.gui:Destroy() end) end
			fov.gui, fov.circle, fov.marker, fov.tween, fov.tween2, fov.target = nil, nil, nil, nil, nil, nil
			QBH.Perf.Suspend("QBH.MM2.FOV")
		end
		table.insert(cleanups, destroyFov)

		local function createFov()
			destroyFov()
			local gui = Instance.new("ScreenGui")
			gui.Name = "QBH_FOV"
			gui.ResetOnSpawn = false
			gui.IgnoreGuiInset = true -- mismo espacio que WorldToViewportPoint
			gui.DisplayOrder = 999
			gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end)

			local circle = Instance.new("Frame")
			circle.Name = "Zone"
			circle.AnchorPoint = Vector2.new(0.5, 0.5)
			circle.Position = UDim2.fromScale(0.5, 0.5)
			circle.Size = UDim2.fromOffset(KP.fov * 2, KP.fov * 2)
			circle.BackgroundColor3 = COLOR_IDLE
			circle.BackgroundTransparency = 0.95
			circle.BorderSizePixel = 0
			circle.Parent = gui
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = circle

			local ring = Instance.new("UIStroke")
			ring.Thickness = 3
			ring.Color = Color3.new(1, 1, 1)
			ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			ring.Parent = circle
			local gradient = Instance.new("UIGradient")
			gradient.Color = GOLD
			gradient.Parent = ring
			fov.tween = TweenService:Create(gradient, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Rotation = 360})

			local inner = Instance.new("Frame")
			inner.AnchorPoint = Vector2.new(0.5, 0.5)
			inner.Position = UDim2.fromScale(0.5, 0.5)
			inner.Size = UDim2.new(1, -16, 1, -16)
			inner.BackgroundTransparency = 1
			inner.BorderSizePixel = 0
			inner.Parent = circle
			local innerCorner = Instance.new("UICorner")
			innerCorner.CornerRadius = UDim.new(1, 0)
			innerCorner.Parent = inner
			local innerStroke = Instance.new("UIStroke")
			innerStroke.Thickness = 1.5
			innerStroke.Color = Color3.new(1, 1, 1)
			innerStroke.Transparency = 0.15
			innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			innerStroke.Parent = inner
			local innerGradient = Instance.new("UIGradient")
			innerGradient.Color = GOLD
			innerGradient.Rotation = 360
			innerGradient.Parent = innerStroke
			fov.tween2 = TweenService:Create(innerGradient, TweenInfo.new(4.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Rotation = 0})

			local marker = Instance.new("Frame")
			marker.AnchorPoint = Vector2.new(0.5, 0.5)
			marker.Size = UDim2.fromOffset(12, 12)
			marker.BackgroundColor3 = COLOR_IDLE
			marker.BorderSizePixel = 0
			marker.Visible = false
			marker.Parent = gui
			local markerCorner = Instance.new("UICorner")
			markerCorner.CornerRadius = UDim.new(1, 0)
			markerCorner.Parent = marker

			local ok = pcall(function() gui.Parent = Root.Parent end)
			if not ok or not gui.Parent then gui.Parent = game:GetService("CoreGui") end
			fov.gui, fov.circle, fov.marker = gui, circle, marker
			QBH.Perf.Resume("QBH.MM2.FOV")
			applyFovAnimation()
		end

		local function setFovSize(value)
			KP.fov = value
			if fov.circle then fov.circle.Size = UDim2.fromOffset(value * 2, value * 2) end
		end

		-- ============================================================================
		-- [QBH v2] PARTE 10b (continuacion del modulo MM2): circulo FOV, ESP, grab gun / Gun aura, Disable coins, Anti-fling,
		-- acciones de combate, fling, bucles de fondo y la interfaz (hasta "Reset smart settings"). Original 7285-8123.
		-- v2: FOV, Gun aura y el Heartbeat del Anti-fling pasan a tareas de Perf (se crean al activar y se quitan al apagar).
		-- ============================================================================

		-- v2: tarea de Perf (RenderStepped) que solo corre mientras existe el circulo (createFov la reanuda, destroyFov la pausa)
		QBH.Perf.Add("QBH.MM2.FOV", function()
			if not fov.gui then QBH.Perf.Suspend("QBH.MM2.FOV") return end
			local now = os.clock()
			if now >= fov.nextPick then
				fov.nextPick = now + 0.1 -- el calculo (con raycasts) corre a 10 Hz; el punto se mueve cada frame
				local ok, picked = pcall(pickKnifeTarget, true)
				fov.target = ok and picked or nil
			end
			local root = rootOf(fov.target)
			local cam = workspace.CurrentCamera
			if root and cam then
				local v = cam:WorldToViewportPoint(root.Position)
				if v.Z > 0 then
					fov.marker.Position = UDim2.fromOffset(v.X, v.Y)
					fov.marker.BackgroundColor3 = COLOR_HIT
					fov.marker.Visible = true
					fov.circle.BackgroundColor3 = COLOR_HIT
					return
				end
			end
			fov.marker.Visible = false
			fov.circle.BackgroundColor3 = COLOR_IDLE
		end, {event = "RenderStepped", suspended = true})
		table.insert(cleanups, function() QBH.Perf.Remove("QBH.MM2.FOV") end)

		knifeModeText = function()
			if not KP.aim then return "Nearest overall", "info" end
			if isShiftlock() then return "Shift lock: closest to aim", "ok" end
			return "Free: nearest in FOV", "warn"
		end

		-- --------------------------------------------------------------------
		-- ESP de jugadores / arma caida / trampas
		-- --------------------------------------------------------------------
		local function reloadESP()
			if not playerESP then return end
			esp:RemoveGroup("players")
			local murderer, sheriff = findMurderer(), findSheriff()
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				if char and not (p == localplayer and hideMyESP) then
					if p == murderer then
						esp:Add(char, {Group = "players", Color = Color3.new(1, 0, 0.0156863), Label = "Murderer", Arrow = true, ArrowSize = 40})
					elseif p == sheriff then
						esp:Add(char, {Group = "players", Color = Color3.new(0, 0.6, 1)})
					else
						esp:Add(char, {Group = "players", Color = Color3.new(0, 1, 0.0313725)})
					end
				end
			end
		end

		local reloadQueued = false
		local function queueReload()
			if reloadQueued then return end
			reloadQueued = true
			task.delay(0.3, function()
				reloadQueued = false
				if alive then reloadESP() end
			end)
		end
		QBH.MM2 = {QueueReload = queueReload}
		table.insert(cleanups, function() QBH.MM2 = nil end)

		local function watchPlayer(p)
			connect(p.CharacterAdded, function() task.delay(1, queueReload) end)
		end
		for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
		connect(Players.PlayerAdded, watchPlayer)

		local function addGunESP(drop)
			esp:Add(drop, {Group = "gun", Color = Color3.new(0.952941, 1, 0.0745098), Label = "Dropped gun!", Arrow = true, ArrowSize = 40})
		end
		local function addTrapESP(trap)
			esp:Add(trap, {Group = "trap", Color = Color3.new(1, 0, 0.0156863), Label = "Trap"})
		end
		local function isTrap(o)
			return o.Name == "Trap" and o:IsA("BasePart") and (o.Parent:IsA("Folder") or o.Parent:IsA("Model"))
		end

		-- Recoge el arma caida y vuelve a donde estabas (espera maximo 3 s a que entre al Backpack)
		local function grabGun(drop)
			local char = localplayer.Character
			local backpack = localplayer:FindFirstChildOfClass("Backpack")
			if not char or not backpack or not drop.Parent then return false end
			local previous = char:GetPivot()
			local got = false
			local c = backpack.ChildAdded:Connect(function() got = true end)
			char:PivotTo(drop:GetPivot())
			local started = tick()
			repeat task.wait() until got or tick() - started > 3
			c:Disconnect()
			char:PivotTo(previous)
			return got
		end

		-- --------------------------------------------------------------------
		-- Grab gun por toque (sistema de NTP, optimizado) + Gun aura
		-- Sin escaneos del workspace: el arma caida se detecta por eventos (DescendantAdded / DescendantRemoving).
		-- --------------------------------------------------------------------
		local fireTouch = type(firetouchinterest) == "function" and firetouchinterest or nil
		local gunDrop = nil -- arma caida actual (nil si no hay ninguna)
		local gunAura, gunAuraRadius = false, 20
		local auraConn, auraNext, grabbing = nil, 0, false

		do -- arma que ya estuviera en el suelo al cargar el modulo (una sola busqueda)
			local existing = workspace:FindFirstChild("GunDrop", true)
			if existing and existing:IsA("BasePart") then gunDrop = existing end
		end

		local function hasGunNow() return hasTool(localplayer, "Gun") end

		local function touchDrop(drop)
			local root = rootOf(localplayer)
			if not (fireTouch and root and drop and drop.Parent) then return false end
			pcall(fireTouch, root, drop, 0)
			pcall(fireTouch, root, drop, 1)
			return true
		end

		-- Toca el GunDrop hasta tener el arma, hasta que desaparezca o hasta agotar el tiempo
		local function grabGunTouch(drop, maxTime)
			if grabbing then return hasGunNow() end
			grabbing = true
			local deadline = os.clock() + (maxTime or 2)
			while alive and drop.Parent and not hasGunNow() and os.clock() < deadline do
				if not touchDrop(drop) then break end
				task.wait(0.1)
			end
			grabbing = false
			return hasGunNow()
		end

		-- Punto de entrada: toque si el ejecutor tiene firetouchinterest; si no, el metodo antiguo por teletransporte
		local function grabDroppedGun(drop)
			drop = drop or gunDrop
			if not (drop and drop.Parent) then return false end
			if hasGunNow() then return true end
			if not fireTouch then return grabGun(drop) end
			return grabGunTouch(drop, 2)
		end

		-- Gun aura: la tarea de Perf solo existe mientras el aura esta activa Y hay un arma en el suelo (coste cero el resto del tiempo)
		local function stopAura()
			if auraConn then QBH.Perf.Remove("QBH.MM2.Aura") auraConn = nil end
		end

		local function startAura()
			if (auraConn and not auraConn.dead) or not (gunAura and gunDrop) then return end
			auraConn = QBH.Perf.Add("QBH.MM2.Aura", function()
				local drop = gunDrop
				if not (gunAura and drop and drop.Parent) then stopAura() return end
				local now = os.clock()
				if now < auraNext or grabbing then return end
				local root = rootOf(localplayer)
				if not root or hasGunNow() then return end
				if (root.Position - drop.Position).Magnitude <= gunAuraRadius then
					auraNext = now + 0.1
					touchDrop(drop)
				end
			end, {event = "Heartbeat", interval = 0.05})
		end
		table.insert(cleanups, stopAura)

		-- --------------------------------------------------------------------
		-- Disable coins (referencia: AFP): elimina las monedas en TU cliente para reducir la carga.
		-- Vacia el CoinContainer del mapa y destruye cualquier moneda nueva en cuanto aparece. No se puede deshacer hasta la proxima ronda.
		-- --------------------------------------------------------------------
		local coinsOff = false
		local coinConns = {} -- [CoinContainer] = conexion ChildAdded

		local function hookCoinContainer(container)
			if coinConns[container] then return end
			container:ClearAllChildren()
			coinConns[container] = container.ChildAdded:Connect(function(coin) coin:Destroy() end)
		end

		local function setCoinsOff(state)
			coinsOff = state
			if state then
				for _, o in ipairs(workspace:GetChildren()) do
					local container = o:FindFirstChild("CoinContainer")
					if container then hookCoinContainer(container) end
				end
			else
				for _, conn in pairs(coinConns) do conn:Disconnect() end
				table.clear(coinConns)
			end
		end
		table.insert(cleanups, function() setCoinsOff(false) end)

		-- --------------------------------------------------------------------
		-- Anti-fling (defensivo, solo afecta a tu propio cliente):
		--  1) Stepped: quita la colision de las piezas de los demas jugadores para que no puedan empujarte fisicamente.
		--  2) Heartbeat: si tu personaje sale con velocidad imposible (empujon / giro enorme), anula la velocidad y te devuelve
		--     a la ultima posicion segura (la de hace ~0.25 s).
		-- Se pausa solo mientras tu propio fling esta activo (detecta el BodyVelocity "QBHFlingVelocity"), para no estorbarlo.
		-- Es una defensa de mejor esfuerzo: no puede garantizar proteccion contra todas las variantes.
		-- v2: el Heartbeat es la tarea de Perf "QBH.MM2.AntiFling"; Stepped sigue siendo una conexion directa (Perf no ofrece Stepped).
		-- --------------------------------------------------------------------
		local AF = {maxSpeed = 100, maxUp = 100, maxSpin = 50}
		local antiFling = false
		local afSteppedConn, afBeatConn
		local afParts, afChanged = {}, {} -- afParts[Player] = {piezas}; afChanged[pieza] = true (colision que quitamos)
		local afSafe, afPrev, afSafeAt, afRoot, afRefreshAt = nil, nil, 0, nil, 0

		local function flingBusy()
			local root = rootOf(localplayer)
			return root ~= nil and root:FindFirstChild("QBHFlingVelocity") ~= nil
		end

		local function afRestoreCollisions()
			for part in pairs(afChanged) do
				if part.Parent then part.CanCollide = true end
			end
			table.clear(afChanged)
		end

		local function afRefresh()
			for part in pairs(afChanged) do
				if not part.Parent then afChanged[part] = nil end
			end
			table.clear(afParts)
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p ~= localplayer and p.Character
				if char then
					local list = {}
					for _, part in ipairs(char:GetChildren()) do
						if part:IsA("BasePart") then list[#list + 1] = part end
					end
					afParts[p] = list
				end
			end
		end

		local function afStepped()
			if flingBusy() then
				if next(afChanged) then afRestoreCollisions() end
				return
			end
			for _, list in pairs(afParts) do
				for i = 1, #list do
					local part = list[i]
					if part.CanCollide then
						part.CanCollide = false
						afChanged[part] = true
					end
				end
			end
		end

		local function afBeat()
			local now = os.clock()
			if now >= afRefreshAt then
				afRefreshAt = now + 0.5
				afRefresh()
			end
			local char = localplayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root then afRoot = nil return end
			if root ~= afRoot then afRoot, afSafe, afPrev = root, nil, nil end
			if flingBusy() then return end
			local v = root.AssemblyLinearVelocity
			local horizontal = math.sqrt(v.X * v.X + v.Z * v.Z)
			if horizontal > AF.maxSpeed or v.Y > AF.maxUp or root.AssemblyAngularVelocity.Magnitude > AF.maxSpin then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				local back = afPrev or afSafe
				if back then root.CFrame = back end
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.PlatformStand = false
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			elseif now - afSafeAt >= 0.25 then
				afSafeAt, afPrev, afSafe = now, afSafe, root.CFrame
			end
		end

		local function setAntiFling(state)
			antiFling = state
			if afSteppedConn then afSteppedConn:Disconnect() afSteppedConn = nil end
			if afBeatConn then QBH.Perf.Remove("QBH.MM2.AntiFling") afBeatConn = nil end
			if state then
				afRefreshAt = 0
				afSteppedConn = RunService.Stepped:Connect(afStepped)
				afBeatConn = QBH.Perf.Add("QBH.MM2.AntiFling", afBeat, {event = "Heartbeat"})
			else
				afRestoreCollisions()
				table.clear(afParts)
			end
		end
		table.insert(cleanups, function() setAntiFling(false) end)

		connect(workspace.ChildAdded, function(ch)
			if playerESP and isMap(ch) then
				say("Map has loaded, waiting for roles...")
				local started = tick()
				repeat task.wait(1) until not alive or findMurderer() or tick() - started > 60
				if alive then
					reloadESP()
					say("Player ESP reloaded.")
				end
			end
		end)

		connect(workspace.ChildRemoved, function(ch)
			if playerESP and isMap(ch) then
				say("Game ended, removing Player ESPs.")
				playerData = {}
				esp:Clear()
			end
		end)

		connect(workspace.DescendantAdded, function(ch)
			local name = ch.Name
			if name == "GunDrop" then
				if ch:IsA("BasePart") then
					gunDrop = ch
					startAura()
					if autoGetGun then
						task.spawn(function()
							if grabDroppedGun(ch) then say("Gun grabbed.") end
						end)
					end
				end
				if gunESP then
					addGunESP(ch)
					say("Gun has been dropped! Find a yellow highlight.")
				end
			elseif name == "CoinContainer" then
				if coinsOff then hookCoinContainer(ch) end
			elseif trapESP and isTrap(ch) then
				ch.Transparency = 0
				addTrapESP(ch)
				say("Murderer has placed a trap!")
			end
		end)

		connect(workspace.DescendantRemoving, function(ch)
			local name = ch.Name
			if name == "GunDrop" then
				if ch == gunDrop then
					gunDrop = nil
					stopAura()
				end
				if gunESP then
					esp:RemoveGroup("gun")
					say("Someone has taken the dropped gun.")
					task.spawn(function()
						task.wait(1)
						local hero = findSheriff()
						if hero then say("The hero is " .. hero.DisplayName .. ".") end
						queueReload()
					end)
				end
			elseif name == "CoinContainer" then
				local conn = coinConns[ch]
				if conn then
					conn:Disconnect()
					coinConns[ch] = nil
				end
			end
		end)

		-- --------------------------------------------------------------------
		-- Acciones de combate
		-- --------------------------------------------------------------------
		-- Guarda el arma (modo "quick draw"): solo si la sacamos nosotros
		local function holster(tool)
			local char = localplayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and tool and tool.Parent == char then pcall(function() hum:UnequipTools() end) end
		end

		local function shootTarget()
			if findSheriff() ~= localplayer then say("You're not sheriff/hero.") return end
			local target = findMurderer() or findSheriffNotMe()
			if not target then say("No murderer (or sheriff) to shoot.") return end
			local hrp = rootOf(target)
			if not hrp then say("Could not find the murderer's HumanoidRootPart.") return end
			local from = handPosition()
			if not from then say("Your character is not ready.") return end

			-- 1) calcular el disparo (prediccion sin cambios) 2) wall check 3) sacar, disparar y (opcional) guardar
			local args, aimPoint
			if instakill then
				aimPoint = hrp.Position
				args = {CFrame.new(hrp.Position + Vector3.new(0, 1, 0)), CFrame.new(hrp.Position)}
			else
				local aim = predictedPosition(target, shootOffset)
				if not aim then say("Could not predict the murderer's position.") return end
				aimPoint = aim
				args = {CFrame.new(from), CFrame.new(aim)}
			end
			if GO.wall or GO.players then
				local blocked, kind = lineBlocked(headPosition() or from, aimPoint, target.Character, GO.wall, GO.players)
				if blocked then
					say(kind == "player" and "Shot cancelled: another player is in the way." or "Shot cancelled: the target is behind a wall.")
					return
				end
			end

			local char = localplayer.Character
			local wasHeld = char ~= nil and char:FindFirstChild("Gun") ~= nil
			local gun = equip("Gun")
			if not gun then say("You don't have the gun..?") return end
			local shoot = gun:FindFirstChild("Shoot") or gun:WaitForChild("Shoot", 2)
			if not shoot then
				if GO.quick and not wasHeld then holster(gun) end
				say("The gun has no Shoot remote (the game may have changed).", RED, "x")
				return
			end
			shoot:FireServer(unpack(args))
			logShot(target)
			if GO.quick and not wasHeld then
				task.delay(math.max(GO.holster, 0) / 1000, holster, gun) -- el remote ya salio; se guarda unos ms despues
			end
		end

		-- Animaciones del lanzamiento: ThrowCharge (carga, ~1.00 s) -> se lanza -> ThrowKnife (~0.80 s).
		-- Se usan las Animation del propio cuchillo (Knife.KnifeClient) y, si el juego las cambia de sitio, los IDs capturados.
		-- Todo va en la tabla KA (una sola variable local: la funcion run() esta cerca del limite de 200 locales de Lua).
		local KA = {
			on = true, busy = false, cache = setmetatable({}, {__mode = "k"}), -- cache: animator -> {charge = track, throw = track}
			def = {
				charge = {name = "ThrowCharge", id = 81146367372181, length = 1.0034},
				throw = {name = "ThrowKnife", id = 107903992266327, length = 0.7968},
			},
		}

		-- Carga (una vez por Animator) la animacion "charge" o "throw". nil si no se pudo cargar.
		function KA.track(knife, key)
			local char = localplayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local animator = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 1))
			if not animator then return nil end
			local tracks = KA.cache[animator]
			if not tracks then
				tracks = {}
				KA.cache[animator] = tracks
			end
			if tracks[key] then return tracks[key] end
			local def = KA.def[key]
			local own = knife and knife:FindFirstChild(def.name, true)
			local id = (own and own:IsA("Animation") and own.AnimationId ~= "") and own.AnimationId or ("rbxassetid://" .. def.id)
			local anim = Instance.new("Animation")
			anim.AnimationId = id
			local ok, track = pcall(animator.LoadAnimation, animator, anim)
			if not ok or not track then return nil end
			track.Looped = false
			tracks[key] = track
			return track
		end

		-- Reproduce una animacion y devuelve (track, instante de inicio); nil si no esta disponible.
		function KA.play(knife, key, fade)
			local track = KA.track(knife, key)
			if not track then return nil end
			local t0 = os.clock()
			track:Play(fade or 0.1)
			return track, t0
		end

		-- Reproduce la carga y espera lo que dura. Devuelve (true, track) al terminar; (false) si se cancelo
		-- (cuchillo guardado, personaje muerto o modulo descargado). Sin animacion disponible devuelve (true) y se lanza como antes.
		function KA.charge(knife)
			local track, t0 = KA.play(knife, "charge")
			if not track then return true end
			local char = localplayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local len = KA.def.charge.length
			repeat
				task.wait()
				if track.Length > 0 then
					len = track.Length
				elseif os.clock() - t0 > 0.6 then -- la animacion no cargo: no se retrasa el lanzamiento
					track:Stop(0)
					return true
				end
				if not alive or not hum or hum.Health <= 0 or knife.Parent ~= char then
					track:Stop(0.1)
					return false
				end
			until os.clock() - t0 >= len
			return true, track
		end

		table.insert(cleanups, function()
			for _, tracks in pairs(KA.cache) do
				for _, t in pairs(tracks) do pcall(function() t:Stop(0) end) end
			end
		end)

		local function knifeThrow(silent)
			if KA.busy then
				if not silent then say("Already throwing the knife...") end
				return
			end
			KA.busy = true
			local ok, err = pcall(function()
				local function fail(msg) if not silent then say(msg) end end
				if findMurderer() ~= localplayer then fail("You're not murderer.") return end

				-- Objetivo, punto de apuntado y comprobaciones. Con animacion se repite al terminar la carga: el objetivo se movio
				-- durante ese segundo, asi que la prediccion se calcula siempre en el momento exacto del lanzamiento.
				local function plan(prev)
					local target = prev
					local prevRoot = target and rootOf(target)
					local prevHum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
					if not (prevRoot and prevHum and prevHum.Health > 0) then target = pickKnifeTarget() end
					if not target then fail(KP.aim and "No player inside the aim FOV." or "Can't find a player!?") return end
					local targetRoot = rootOf(target)
					if not targetRoot then fail("Can't find a player!?") return end
					local from = handPosition()
					if not from then return end
					local aim = knifeAim(target, from)
					if not aim then fail("Could not predict the player's position.") return end
					if KP.wall or KP.players then
						local blocked, kind = lineBlocked(headPosition() or from, aim, target.Character, KP.wall, KP.players)
						if blocked then
							fail(kind == "player" and "Throw cancelled: another player is in the way." or "Throw cancelled: the target is behind a wall.")
							return
						end
					end
					return target, targetRoot, from, aim
				end

				local target, targetRoot, from, aim = plan(nil)
				if not target then return end
				local knife = equip("Knife")
				if not knife then fail("You don't have the knife..?") return end
				local events = knife:WaitForChild("Events", 2)
				local thrown = events and events:WaitForChild("KnifeThrown", 2)
				if not thrown then fail("The knife has no KnifeThrown remote (the game may have changed).") return end

				-- 1) animacion de carga: el cuchillo no sale hasta que termina
				local chargeTrack
				if KA.on then
					local done
					done, chargeTrack = KA.charge(knife)
					if not done then fail("Throw cancelled: the knife was put away.") return end
					if findMurderer() ~= localplayer then
						if chargeTrack then chargeTrack:Stop(0.1) end
						fail("You're not murderer.")
						return
					end
					target, targetRoot, from, aim = plan(target) -- prediccion con los datos de ahora
					if not target then
						if chargeTrack then chargeTrack:Stop(0.1) end
						return
					end
				end

				-- 2) lanzamiento (misma prediccion y mismas opciones de siempre)
				local spawnFrom = CFrame.new(from)
				if spawnKnifeAtTarget then spawnFrom = CFrame.new(targetRoot.Position + targetRoot.CFrame.LookVector * 5) end
				thrown:FireServer(spawnFrom, CFrame.new(aim))

				-- 3) animacion de lanzamiento, en el mismo instante en que sale el cuchillo
				if KA.on then
					if chargeTrack then chargeTrack:Stop(0.05) end
					KA.play(knife, "throw", 0.05)
				end
			end)
			KA.busy = false
			if not ok then error(err, 0) end
		end

		local delayedConn
		local function delayedShoot()
			if findSheriff() ~= localplayer then say("You're not sheriff/hero.") return end
			local target = findMurderer() or findSheriffNotMe()
			if not target then say("No murderer (or sheriff) to shoot.") return end
			if delayedConn then delayedConn:Disconnect() end
			say("Waiting for the murderer to be in view...")
			local started = tick()
			delayedConn = RunService.Stepped:Connect(function()
				if not alive or tick() - started > 60 then
					if delayedConn then delayedConn:Disconnect() delayedConn = nil end
					return
				end
				local char, tchar = localplayer.Character, target.Character
				local root, troot = rootOf(localplayer), rootOf(target)
				if not (char and tchar and root and troot) then return end
				local origin = root.Position
				local direction = (Vector3.new(troot.Position.X, origin.Y, troot.Position.Z) - origin).Unit * 1000
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = {char}
				local hit = workspace:Raycast(origin, direction, params)
				if hit and hit.Instance:IsDescendantOf(tchar) then
					delayedConn:Disconnect()
					delayedConn = nil
					task.spawn(QBH.Safe, "MM2 delayed shoot", shootTarget)
				end
			end)
		end
		table.insert(cleanups, function() if delayedConn then delayedConn:Disconnect() end end)

		-- Teletransporta a un jugador frente a ti y lo ancla (como el original)
		local function pullPlayer(player, distance)
			local mine, theirs = rootOf(localplayer), rootOf(player)
			if not (mine and theirs) then return false end
			theirs.Anchored = true
			theirs.CFrame = mine.CFrame + mine.CFrame.LookVector * distance
			return true
		end

		local function stab()
			local knife = localplayer.Character and localplayer.Character:FindFirstChild("Knife")
			local remote = knife and knife:FindFirstChild("Stab")
			if remote then remote:FireServer("Slash") end
		end

		local function killClosest()
			if findMurderer() ~= localplayer then say("You're not murderer.") return end
			if not equip("Knife") then say("You don't have the knife..?") return end
			local nearest = findNearestPlayer()
			if not nearest then say("Can't find a player!?") return end
			if not rootOf(localplayer) then say("You're not a valid character.") return end
			if not pullPlayer(nearest, 2) then say("Can't find the player's pivot.") return end
			task.wait(0.1)
			stab()
		end

		local function killEveryone()
			if findMurderer() ~= localplayer then say("You're not murderer.") return end
			if not equip("Knife") then say("You don't have the knife..?") return end
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= localplayer then pullPlayer(p, 1) end
			end
			stab()
		end

		local function holdEveryoneHostage()
			if findMurderer() ~= localplayer then say("You're not murderer. This is only useful if you're the murderer.") return end
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= localplayer then pullPlayer(p, 5) end
			end
			say("Placed every player at a single point. Kill everyone at once when you decide to.")
		end

		-- --------------------------------------------------------------------
		-- Fling (version legible del miniFling minificado del original)
		-- --------------------------------------------------------------------
		local oldPos
		local function fling(target)
			local lchar = localplayer.Character
			local lhum = lchar and lchar:FindFirstChildOfClass("Humanoid")
			local lroot = lhum and lhum.RootPart
			if not (lchar and lhum and lroot) then say("Your character is not ready.") return end
			local tchar = target and target.Character
			if not tchar then say("No valid character of the target player. It may have died.") return end

			local thum = tchar:FindFirstChildOfClass("Humanoid")
			local troot = thum and thum.RootPart
			local thead = tchar:FindFirstChild("Head")
			local accessory = tchar:FindFirstChildOfClass("Accessory")
			local handle = accessory and accessory:FindFirstChild("Handle")
			local base = (troot and thead and ((troot.Position - thead.Position).Magnitude > 5 and thead or troot)) or troot or thead or handle
			if not base then say("Can't find a proper part of the target player to fling.") return end

			if lroot.Velocity.Magnitude < 50 or not oldPos then oldPos = lroot.CFrame end
			local probe = thead or handle
			if probe and probe.Velocity.Magnitude > 500 then
				if FUNCTIONS.ask("Player flung", "Player is already flung. Fling again?", {"Fling again", "No"}) ~= "Fling again" then return end
			end

			local cam = workspace.CurrentCamera
			cam.CameraSubject = thead or handle or thum
			local fpdh = workspace.FallenPartsDestroyHeight

			local function put(offset, angle)
				local cf = CFrame.new(base.Position) * offset * angle
				lroot.CFrame = cf
				lchar:SetPrimaryPartCFrame(cf)
				lroot.Velocity = Vector3.new(9e7, 9e8, 9e7)
				lroot.RotVelocity = Vector3.new(9e8, 9e8, 9e8)
			end

			local ok, err = pcall(function()
				workspace.FallenPartsDestroyHeight = 0 / 0
				local bv = Instance.new("BodyVelocity")
				bv.Name = "QBHFlingVelocity"
				bv.Velocity = Vector3.new(9e8, 9e8, 9e8)
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.Parent = lroot
				lhum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)

				local started, angle = tick(), 0
				local A0, A90 = CFrame.Angles(0, 0, 0), CFrame.Angles(math.rad(90), 0, 0)
				repeat
					if base.Velocity.Magnitude < 50 then
						angle += 100
						local a = CFrame.Angles(math.rad(angle), 0, 0)
						local drift = thum.MoveDirection * base.Velocity.Magnitude / 1.25
						put(CFrame.new(0, 1.5, 0) + drift, a) task.wait()
						put(CFrame.new(0, -1.5, 0) + drift, a) task.wait()
						put(CFrame.new(2.25, 1.5, -2.25) + drift, a) task.wait()
						put(CFrame.new(-2.25, -1.5, 2.25) + drift, a) task.wait()
						put(CFrame.new(0, 1.5, 0) + thum.MoveDirection, a) task.wait()
						put(CFrame.new(0, -1.5, 0) + thum.MoveDirection, a) task.wait()
					else
						local walk = thum.WalkSpeed
						local speed = (troot and troot.Velocity.Magnitude or 0) / 1.25
						put(CFrame.new(0, 1.5, walk), A90) task.wait()
						put(CFrame.new(0, -1.5, -walk), A0) task.wait()
						put(CFrame.new(0, 1.5, walk), A90) task.wait()
						put(CFrame.new(0, 1.5, speed), A90) task.wait()
						put(CFrame.new(0, -1.5, -speed), A0) task.wait()
						put(CFrame.new(0, 1.5, speed), A90) task.wait()
						put(CFrame.new(0, -1.5, 0), A90) task.wait()
						put(CFrame.new(0, -1.5, 0), A0) task.wait()
						put(CFrame.new(0, -1.5, 0), CFrame.Angles(math.rad(-90), 0, 0)) task.wait()
						put(CFrame.new(0, -1.5, 0), A0) task.wait()
					end
				until base.Velocity.Magnitude > 500 or not base:IsDescendantOf(tchar) or target.Parent ~= Players
					or target.Character ~= tchar or thum.Sit or lhum.Health <= 0 or tick() > started + 2

				bv:Destroy()
				lhum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
			end)
			if not ok then Log.warn("MM2 fling: " .. tostring(err)) end

			-- Volver a la posicion anterior y restaurar la fisica
			cam.CameraSubject = lhum
			local returning = tick()
			repeat
				lroot.CFrame = oldPos * CFrame.new(0, 0.5, 0)
				lchar:SetPrimaryPartCFrame(oldPos * CFrame.new(0, 0.5, 0))
				lhum:ChangeState(Enum.HumanoidStateType.GettingUp)
				for _, part in ipairs(lchar:GetChildren()) do
					if part:IsA("BasePart") then part.Velocity, part.RotVelocity = Vector3.zero, Vector3.zero end
				end
				task.wait()
			until (lroot.Position - oldPos.Position).Magnitude < 25 or tick() - returning > 5
			workspace.FallenPartsDestroyHeight = fpdh
		end

		-- God mode (Infinite Yield, credito a EdgeIY): muy inestable
		local function godMode()
			local cam = workspace.CurrentCamera
			local pos, char = cam.CFrame, localplayer.Character
			local human = char and char:FindFirstChildWhichIsA("Humanoid")
			if not human then say("Your character is not ready.") return end
			local newHuman = human:Clone()
			newHuman.Parent = char
			localplayer.Character = nil
			newHuman:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
			newHuman:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			newHuman:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			newHuman.BreakJointsOnDeath = true
			human:Destroy()
			localplayer.Character = char
			cam.CameraSubject = newHuman
			task.wait()
			cam.CFrame = pos
			newHuman.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local animate = char:FindFirstChild("Animate")
			if animate then
				animate.Disabled = true
				task.wait()
				animate.Disabled = false
			end
			newHuman.Health = newHuman.MaxHealth
		end

		-- --------------------------------------------------------------------
		-- Bucles de fondo (se detienen al descargar el modulo)
		-- --------------------------------------------------------------------
		task.spawn(function() -- lanzamiento automatico de cuchillo
			while alive do
				task.wait(1.5)
				if autoKnife then task.spawn(QBH.Safe, "MM2 auto knife", knifeThrow, true) end -- en su propio hilo: la carga no frena el ritmo de 1.5 s
			end
		end)

		task.spawn(function() -- kill aura (el original tenia el interruptor invertido)
			while alive do
				task.wait(0.1)
				if killAura and findMurderer() == localplayer then
					local mine = rootOf(localplayer)
					if mine and equip("Knife") then
						for _, p in ipairs(Players:GetPlayers()) do
							local r = p ~= localplayer and rootOf(p)
							if r and (r.Position - mine.Position).Magnitude < 7 then
								pullPlayer(p, 2)
								task.wait(0.1)
								stab()
								break
							end
						end
					end
				end
			end
		end)

		local function clock(seconds)
			if type(seconds) ~= "number" or seconds < 0 then return "" end
			seconds = math.floor(seconds)
			return string.format("%dm %ds", seconds // 60, seconds % 60)
		end
		task.spawn(function() -- temporizador de ronda
			while alive do
				task.wait(0.5)
				if timerOn and timerLabel then
					local part = workspace:FindFirstChild("RoundTimerPart")
					timerLabel.Text = clock(part and part:GetAttribute("Time"))
				end
			end
		end)
		table.insert(cleanups, function() if timerLabel then timerLabel:Destroy() timerLabel = nil end end)

		local function setTimer(state)
			timerOn = state
			if state and not timerLabel then
				timerLabel = Instance.new("TextLabel")
				timerLabel.BackgroundTransparency = 1
				timerLabel.TextColor3 = Color3.new(1, 1, 1)
				timerLabel.TextStrokeTransparency = 0.5
				timerLabel.TextScaled = true
				timerLabel.Font = Enum.Font.Montserrat
				timerLabel.AnchorPoint = Vector2.new(0.5, 0.5)
				timerLabel.Position = UDim2.fromScale(0.5, 0.15)
				timerLabel.Size = UDim2.fromOffset(200, 35)
				timerLabel.Parent = Root
			elseif not state and timerLabel then
				timerLabel:Destroy()
				timerLabel = nil
			end
		end

		-- --------------------------------------------------------------------
		-- Interfaz (misma API publica que cualquier modulo de ODH)
		-- --------------------------------------------------------------------
		local tab = API.CreateTab("Murder Mystery 2")

		local espSec = tab:AddSection("ESP", "Roles, dropped gun and traps")
		espSec:AddToggle("Player ESP", act("player esp", function(state)
			playerESP = state
			if not state then esp:RemoveGroup("players") return end
			if not findMurderer() and not findSheriff() then
				say("No roles yet. Waiting for roles...")
				local started = tick()
				repeat task.wait(1) until not alive or not playerESP or findMurderer() or findSheriff() or tick() - started > 60
			end
			reloadESP()
		end))
		espSec:AddToggle("Dropped gun ESP", act("gun esp", function(state)
			gunESP = state
			if not state then esp:RemoveGroup("gun") return end
			local map = getMap()
			local drop = map and map:FindFirstChild("GunDrop")
			if drop then
				addGunESP(drop)
				say("Gun has been dropped! Find a yellow highlight.")
			end
		end))
		espSec:AddToggle("Trap ESP", act("trap esp", function(state)
			trapESP = state
			if not state then esp:RemoveGroup("trap") return end
			for _, v in ipairs(workspace:GetDescendants()) do
				if isTrap(v) then
					v.Transparency = 0
					addTrapESP(v)
				end
			end
		end))
		espSec:AddToggle("Hide my own ESP", act("hide my esp", function(state)
			hideMyESP = state
			reloadESP()
		end))

		local toolsSec = tab:AddSection("Tools", "Sheriff and murderer helpers")
		toolsSec:AddButton("Shoot murderer", act("shoot", shootTarget))
		toolsSec:AddButton("Delayed shoot murderer", act("delayed shoot", delayedShoot))
		toolsSec:AddButton("Knife throw to closest", act("knife throw", function() knifeThrow(false) end))
		toolsSec:AddToggle("Auto knife throw", function(state) autoKnife = state end)
		local offsetSlider = toolsSec:AddSlider("Shoot position offset", 0, 5, 2.8, function(v) shootOffset = v end)
		shootOffset = offsetSlider.Value
		local pingSlider = toolsSec:AddSlider("Offset-to-ping multiplier", 0, 5, 1, function(v) pingMult = v end)
		pingMult = pingSlider.Value
		toolsSec:AddParagraph("Shoot offset", "Re-aims the gun / knife to the target's predicted position. Recommended: 2.8. Above 5 it may miss; below 0 it shoots behind the walking direction. With Smart prediction on, it sets the base look-ahead time (offset / 9 seconds).")
		toolsSec:AddParagraph("Offset-to-ping multiplier", "Makes the offset grow with your latency. 1 means no adjustment (default). Only used by the original formula (Smart prediction off or without data); Smart prediction uses Latency compensation instead.")
		toolsSec:AddToggle("Round timer", act("round timer", setTimer))

		-- Prediccion inteligente (ver el motor mas arriba) -------------------------------------------------
		local spSec = tab:AddSection("Smart prediction", "Better aim for the gun and the knife")
		local smartToggle = spSec:AddToggle("Smart prediction", act("smart prediction", function(state) SP.on = state end), true)
		SP.on = smartToggle.Value
		spSec:AddParagraph("Smart prediction", "Tracks every player's movement (position history, filtered velocity, where they are steering, jumps, walls) and aims where they will be. Off = the original linear formula. Until it has about 0.15 s of data on a target it also falls back to the original formula.")

		local modeDd = spSec:AddDropdown("Settings mode", {"Exact", "Guided"}, function(v) SP.mode = v end)
		SP.mode = modeDd:GetValue() or "Exact"
		spSec:AddParagraph("Settings mode", "Exact: uses your sliders exactly as set; auto-calibration only measures and suggests. Guided: your sliders are the starting point and the prediction is pulled toward the learned values by 'Guided influence' (needs learned data, otherwise it equals Exact).")
		local influenceSlider = spSec:AddSlider("Guided influence", 0, 1, 0.7, function(v) SP.influence = v end)
		SP.influence = influenceSlider.Value

		autocalToggle = spSec:AddToggle("Auto-calibration", act("auto calibration", function(state)
			SP.autocal = state
			if not state then pending = {} end
			saveLearned()
			pcall(refreshStatus)
		end), false)
		SP.autocal = autocalToggle.Value
		spSec:AddParagraph("Auto-calibration", "While ON it watches a moving target (the murderer, or the nearest player), compares each prediction with where the player really ended up, and learns the best history window and acceleration weight. It does NOT learn the lead (offset): that depends on the server's real delay and cannot be measured from here, so adjust it by hand and watch the kills/shots counter.")
		calStatus = spSec:AddStatus("Calibration", "Off", "info")
		learnStatus = spSec:AddStatus("Learned", "No data yet", "info")
		shotStatus = spSec:AddStatus("Shots", "0 kills / 0 shots", "info")

		sliderRefs = {}
		sliderRefs.window = spSec:AddSlider("History window (s)", 0.2, 1.5, 0.5, function(v) SP.window = v end)
		SP.window = sliderRefs.window.Value
		local smoothSlider = spSec:AddSlider("Velocity smoothing", 0, 0.9, 0.7, function(v) SP.smoothing = v end)
		SP.smoothing = smoothSlider.Value
		sliderRefs.accel = spSec:AddSlider("Acceleration weight", 0, 1.5, 0, function(v) SP.accelW = v end)
		SP.accelW = sliderRefs.accel.Value
		local intentSlider = spSec:AddSlider("Move-intent weight", 0, 1.5, 1, function(v) SP.intentW = v end)
		SP.intentW = intentSlider.Value
		local latencySlider = spSec:AddSlider("Latency compensation", 0, 2, 1, function(v) SP.latencyW = v end)
		SP.latencyW = latencySlider.Value
		local refPingSlider = spSec:AddSlider("Reference ping (ms)", 0, 300, 80, function(v) SP.refPing = v end)
		SP.refPing = refPingSlider.Value
		local jumpSlider = spSec:AddSlider("Jump / gravity weight", 0, 1.5, 1, function(v) SP.jumpW = v end)
		SP.jumpW = jumpSlider.Value
		local wallToggle = spSec:AddToggle("Avoid walls", function(state) SP.wallCheck = state end, true)
		SP.wallCheck = wallToggle.Value
		local marginSlider = spSec:AddSlider("Wall margin (studs)", 0, 5, 1.5, function(v) SP.wallMargin = v end)
		SP.wallMargin = marginSlider.Value
		spSec:AddParagraph("Manual tuning", "History window + Velocity smoothing: how much past movement is used (more smoothing = steadier but slower to react). Acceleration weight: extrapolates speeding up / braking; in testing it hurts against instant direction changes, so 0-0.25 is safer. Move-intent weight: how much the aim follows where the player is steering (best single improvement in testing). Latency compensation: lengthens the lead when your ping is above 'Reference ping'. Jump weight: scales the predicted arc while airborne. Avoid walls: stops the aim before walls and floors.")

		spSec:AddButton("Apply learned values to sliders", act("apply learned", function()
			if not isReady() then say("Not enough calibration data yet (" .. cal.n .. "/" .. MIN_SAMPLES .. ").") return end
			sliderRefs.window:SetValue(math.clamp(cal.window, 0.2, 1.5))
			sliderRefs.accel:SetValue(math.clamp(cal.accel, 0, 1.5))
			say(("Sliders set to window %.2f, acceleration %.2f."):format(cal.window, cal.accel))
		end))
		spSec:AddButton("Reset learning", act("reset learning", function()
			cal.window, cal.accel, cal.n, cal.dirty = SP.window, SP.accelW, 0, false
			pending = {}
			resetScores()
			QBH.Settings:remove("mm2Learned")
			pcall(refreshStatus)
			say("Calibration data cleared.")
		end))
		spSec:AddButton("Reset smart settings", act("reset smart", function()
			smartToggle:SetValue(SP_DEFAULTS.on)
			modeDd:Select(SP_DEFAULTS.mode)
			influenceSlider:SetValue(SP_DEFAULTS.influence)
			sliderRefs.window:SetValue(SP_DEFAULTS.window)
			smoothSlider:SetValue(SP_DEFAULTS.smoothing)
			sliderRefs.accel:SetValue(SP_DEFAULTS.accelW)
			intentSlider:SetValue(SP_DEFAULTS.intentW)
			latencySlider:SetValue(SP_DEFAULTS.latencyW)
			refPingSlider:SetValue(SP_DEFAULTS.refPing)
			jumpSlider:SetValue(SP_DEFAULTS.jumpW)
			wallToggle:SetValue(SP_DEFAULTS.wallCheck)
			marginSlider:SetValue(SP_DEFAULTS.wallMargin)
			say("Smart prediction settings restored.")
		end))


		-- Opciones de la pistola ---------------------------------------------------------------------------------------
		local gunSec = tab:AddSection("Gun options", "Applies to Shoot murderer and Delayed shoot")
		local quickToggle = gunSec:AddToggle("Quick draw (equip, shoot, holster)", function(state) GO.quick = state end)
		GO.quick = quickToggle.Value
		local holsterSlider = gunSec:AddSlider("Holster delay (ms)", 0, 300, 40, function(v) GO.holster = v end)
		GO.holster = holsterSlider.Value
		gunSec:AddParagraph("Quick draw", "Takes the gun out, fires and puts it away a few milliseconds later (only if you weren't already holding it). The aim is calculated exactly as before. If shots stop registering, raise the holster delay.")
		local gunWallToggle = gunSec:AddToggle("Gun wall check", function(state) GO.wall = state end)
		GO.wall = gunWallToggle.Value
		local gunPlayersToggle = gunSec:AddToggle("Gun: players block shots", function(state) GO.players = state end)
		GO.players = gunPlayersToggle.Value
		gunSec:AddParagraph("Wall check", "Cancels the shot when there is a wall between you and the target. 'Players block shots' also cancels it when another player is in the line of fire.")

		-- Opciones del cuchillo --------------------------------------------------------------------------------------------
		local knifeSec = tab:AddSection("Knife options", "Applies to Knife throw to closest and Auto knife throw")
		aimStatus = knifeSec:AddStatus("Aim mode", "Nearest overall", "info")
		local knifePredToggle = knifeSec:AddToggle("Smart knife prediction", function(state) KP.on = state end, true)
		KP.on = knifePredToggle.Value
		local knifeSpeedSlider = knifeSec:AddSlider("Knife speed (studs/s)", 40, 200, 100, function(v) KP.speed = v end)
		KP.speed = knifeSpeedSlider.Value
		local boostToggle = knifeSec:AddToggle("Speed compensation", function(state) KP.boostOn = state end)
		KP.boostOn = boostToggle.Value
		local boostSlider = knifeSec:AddSlider("Speed compensation boost (%)", 25, 50, 25, function(v) KP.boost = v end)
		KP.boost = boostSlider.Value
		local straightToggle = knifeSec:AddToggle("Reduce lead when zig-zagging", function(state) KP.straight = state end, true)
		KP.straight = straightToggle.Value
		knifeSec:AddParagraph("Knife prediction", "The knife flies at about 100 studs/s (80-120), roughly 6 times faster than a player walking at 16. Flight time = distance / speed, so the lead grows with distance: about 1-2 studs at 10-20 studs away, 6 at 40 and 11 at 70. It uses the same tracking as the gun (filtered velocity, steering intent, jumps, latency, walls) and solves the flight time iteratively, because it depends on where the target will be. Calibrate 'Knife speed' if you keep missing in one direction: lower it to lead more, raise it to lead less.")
		knifeSec:AddParagraph("Speed compensation", "Adds 25-50% to the lead (set by the boost slider) for targets that are faster than normal. 'Reduce lead when zig-zagging' scales the lead down (to 60%) when the target changed direction in the last 0.4 s, since a long lead only pays off on straight runs. With Smart knife prediction off the old formula is used (Shoot position offset + 1).")

		local knifeAnimToggle = knifeSec:AddToggle("Throw animations (charge + throw)", function(state) KA.on = state end, true)
		KA.on = knifeAnimToggle.Value
		knifeSec:AddParagraph("Throw animations", "Before the knife leaves, your character plays the knife's charge animation (about 1 second) and the knife is thrown when it ends, using the prediction and every knife option above calculated at that exact moment. Right when it is thrown, the throw animation plays. If the knife is put away or you die during the charge, nothing is thrown. Turn this off to throw instantly like before. Auto knife throw uses it too.")

		local knifeWallToggle = knifeSec:AddToggle("Knife wall check", function(state) KP.wall = state end)
		KP.wall = knifeWallToggle.Value
		local knifePlayersToggle = knifeSec:AddToggle("Knife: players block throws", function(state) KP.players = state end)
		KP.players = knifePlayersToggle.Value

		local aimToggle = knifeSec:AddToggle("Closest to aim (FOV)", function(state) KP.aim = state end)
		KP.aim = aimToggle.Value
		local fovSlider = knifeSec:AddSlider("Aim FOV size (px)", 20, 500, 150, function(v) setFovSize(v) end)
		setFovSize(fovSlider.Value)
		local showFovToggle = knifeSec:AddToggle("Show FOV circle", function(state)
			KP.show = state
			if state then createFov() else destroyFov() end
		end)
		KP.show = showFovToggle.Value
		local freezeToggle = knifeSec:AddToggle("Freeze FOV border", function(state)
			KP.frozen = state
			applyFovAnimation()
		end)
		KP.frozen = freezeToggle.Value
		knifeSec:AddParagraph("Closest to aim", "Only players inside the circle (centered on the screen, size set by the slider) can be targeted. With shift lock ON it throws at the one closest to your crosshair; with shift lock OFF it throws at the nearest to you inside the circle. If nobody is inside, nothing is thrown. The circle turns green with a dot on the player it would hit. 'Aim mode' shows which rule is active. Wall check / players-block also decide which players count as visible.")

		local utilSec = tab:AddSection("Teleport and info")
		utilSec:AddButton("Teleport to lobby", act("tp lobby", function()
			local lobby = workspace:FindFirstChild("Lobby")
			local spawnPoint = lobby and lobby:FindFirstChild("Spawns") and lobby.Spawns:FindFirstChildWhichIsA("SpawnLocation")
			if spawnPoint and localplayer.Character then
				localplayer.Character:MoveTo(spawnPoint.Position)
			else
				say("No lobby to teleport to.")
			end
		end))
		utilSec:AddButton("Teleport to map", act("tp map", function()
			local map = getMap()
			local spawns = map and map:FindFirstChild("Spawns") and map.Spawns:GetChildren()
			if spawns and #spawns > 0 and localplayer.Character then
				localplayer.Character:MoveTo(spawns[math.random(1, #spawns)].Position)
			else
				say("No map to teleport to.")
			end
		end))
		utilSec:AddButton("Teleport to dropped gun", act("tp gun", function()
			local map = getMap()
			local drop = map and map:FindFirstChild("GunDrop")
			if not drop then say("No dropped gun to be teleported to.") return end
			grabGun(drop)
		end))
		utilSec:AddButton("Grab dropped gun", act("grab gun", function()
			local drop = gunDrop
			if not (drop and drop.Parent) then say("No dropped gun to grab.") return end
			if hasGunNow() then say("You already have a gun.") return end
			say(grabDroppedGun(drop) and "Gun grabbed." or "Could not grab the gun.")
		end))
		utilSec:AddToggle("Auto grab gun on drop", act("auto grab gun", function(state)
			autoGetGun = state
			if state and gunDrop and not hasGunNow() then grabDroppedGun(gunDrop) end
		end))
		utilSec:AddToggle("Gun aura", act("gun aura", function(state)
			gunAura = state
			if not state then stopAura() return end
			if not fireTouch then say("Gun aura needs firetouchinterest, which your executor does not support.", RED, "x") end
			startAura()
		end))
		local auraSlider = utilSec:AddSlider("Gun aura radius (studs)", 1, 100, 20, function(v) gunAuraRadius = v end)
		gunAuraRadius = auraSlider.Value
		utilSec:AddParagraph("Grab gun / Gun aura", "Grab dropped gun and Auto grab gun touch the dropped gun directly (same method as NTP) instead of teleporting you; without firetouchinterest they fall back to the old teleport. Gun aura grabs the gun automatically whenever it is within the radius. If the server ignores the grab from far away, lower the radius.")
		local function copyName(role, finder)
			return act("copy " .. role, function()
				local p = finder()
				if not p then say("No " .. role .. " to copy.") return end
				if type(setclipboard) == "function" then
					setclipboard(p.Name)
					say("Copied to the clipboard.")
				else
					say(role .. ": " .. p.Name .. " (setclipboard is unavailable)")
				end
			end)
		end
		utilSec:AddButton("Copy murderer username", copyName("murderer", findMurderer))
		utilSec:AddButton("Copy sheriff username", copyName("sheriff", findSheriff))

		local perfSec = tab:AddSection("Performance and protection")
		perfSec:AddToggle("Disable coins", act("disable coins", setCoinsOff))
		perfSec:AddParagraph("Disable coins", "Deletes the coins on your client to reduce load, and deletes new ones as they appear. Only affects what you see; it cannot be undone until the next round.")
		perfSec:AddToggle("Anti-fling", act("anti fling", setAntiFling))
		perfSec:AddParagraph("Anti-fling", "Players can no longer push you physically (their body parts stop colliding with you) and any impossible launch speed is cancelled and rolled back to your last safe position. It pauses by itself while your own fling is running. It is a best-effort defense, not a guarantee.")

		local riskSec = tab:AddSection("Detectable", "These can get you reported or kicked")
		riskSec:AddToggle("Instakill murderer as sheriff", function(state) instakill = state end)
		riskSec:AddToggle("Spawn knife throw near player", function(state) spawnKnifeAtTarget = state end)
		riskSec:AddButton("Send Sheriff and Murderer names into chat", act("chat roles", function()
			local channels = game:GetService("TextChatService"):WaitForChild("TextChannels", 3)
			if not channels then say("Text chat channels are unavailable.") return end
			local murderer, sheriff = findMurderer(), findSheriff()
			local message = ("Murderer: %s | Sheriff: %s | <<QueenBee H>>"):format(murderer and murderer.Name or "-", sheriff and sheriff.Name or "-")
			for _, channel in ipairs(channels:GetChildren()) do
				if channel.Name ~= "RBXSystem" and channel:IsA("TextChannel") then channel:SendAsync(message) end
			end
		end))
		riskSec:AddButton("Fling sheriff", act("fling sheriff", function()
			local p = findSheriff()
			if not p then say("No sheriff/hero to fling.") return end
			fling(p)
		end))
		riskSec:AddButton("Fling murderer", act("fling murderer", function()
			local p = findMurderer()
			if not p then say("No murderer to fling.") return end
			fling(p)
		end))
		riskSec:AddButton("God mode (very unstable)", act("god mode", godMode))
		riskSec:AddButton("Kill closest player as murderer", act("kill closest", killClosest))
		riskSec:AddToggle("Murderer kill aura", function(state) killAura = state end)
		riskSec:AddButton("Kill EVERYONE as murderer", act("kill everyone", killEveryone))

		local funSec = tab:AddSection("Fun")
		funSec:AddButton("Hold everyone hostage", act("hostage", holdEveryoneHostage))
	end

	MM.RegisterBuiltin({
		ModuleId = "builtin/mm2",
		Name = "Murder Mystery 2",
		Author = "QueenBee H",
		Description = "ESP for roles, dropped gun and traps; sheriff/murderer tools, teleports and more.",
		Version = QBH.Version,
	}, run)
end

-- ============================================================================
-- [QBH v2] PARTE 10c: cierre del modulo MM2, registro y ARRANQUE (equivale al Init original).
-- Storage, la migracion automatica y Config ya se ejecutaron al final de la Parte 4 (antes de crear controles).
-- Orden: capacidades (Parte 1) -> Core / Performance Manager / Storage / Config (Parte 4) -> UI Engine (Partes 2-9) -> ODH Bridge (adaptador) -> Module Manager
--        -> modulos locales/importados -> fuentes GitHub -> mostrar UI.  Si algo falla se informa y se continua.
-- ============================================================================
do
	local MM, GH = QBH.ModuleManager, QBH.GitHub
	local RED = Color3.fromRGB(235, 70, 70)

	local function step(name, fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then
			Log.error("Boot step '" .. name .. "' failed: " .. tostring(err))
			QBH.Notify(name .. " failed: " .. tostring(err), RED, "x", 8)
		end
		return ok
	end

	-- 1) Dependencias faltantes: se informa y se continua con lo disponible
	if not QBH.Capabilities.Persistent then
		QBH.Notify("Saving is unavailable (missing: " .. table.concat(QBH.Missing, ", ") .. "). Nothing will be remembered.", RED, "x", 9)
	end
	if not QBH.Capabilities.Loadstring then
		QBH.Notify("loadstring is unavailable: local and GitHub modules cannot run. Built-in modules still work.", RED, "x", 9)
	end
	if not QBH.Capabilities.Http then
		QBH.Notify("HTTP requests are unavailable: the GitHub Manager cannot reach GitHub.", RED, "x", 9)
	end

	-- 2) Tema inicial sobre todos los elementos ya creados (los colores guardados los restauran los selectores de Settings)
	step("Theme", function() Theme.apply(table.clone(Theme.colors)) end)

	-- 3) Adaptador ODH: shared.CreateTab / shared.Notify disponibles para los modulos
	step("ODH Adapter", Adapter.Publish)

	-- 4) Module Manager: detectar modulos locales e importados, y cargar los activados (incluye Murder Mystery 2)
	step("Module Manager", MM.Init)
	step("Load modules", MM.LoadAll)

	-- 5) Resultado de la migracion automatica: solo se avisa la primera vez (el marcador Settings/Migration.json evita repetirlo);
	--    si algun archivo fallo se avisa en cada arranque hasta que se complete. Los detalles estan en Settings > System.
	step("Migration notice", function()
		local mg = Storage.Migration
		if not (mg and mg.Found) or mg.Already then return end
		if mg.Failed > 0 then
			QBH.Notify(("Previous data: %d copied, %d could not be copied. Details in Settings > System."):format(mg.Copied, mg.Failed), RED, "x", 9)
		elseif mg.Copied > 0 then
			QBH.Notify(("Previous data imported (%d files). The old folder was left untouched."):format(mg.Copied), nil, "check", 7)
		end
	end)

	-- 6) Botones flotantes guardados, y mostrar la ventana
	step("Floating buttons", FUNCTIONS.loadFloatingButtons)
	QBH.Menu.Show()
	QBH.Notify("QueenBee H v" .. QBH.Version .. " ready", nil, "check", 4)

	-- 7) Consultar fuentes de GitHub en segundo plano (no bloquea la UI)
	if QBH.Capabilities.Http then
		task.spawn(function()
			task.wait(2)
			step("GitHub update check", function()
				local found = GH.CheckUpdates()
				if #found > 0 then QBH.Notify(#found .. " module update(s) available. Open the Modules tab.", nil, "info", 7) end
			end)
		end)
	end
end

--[[
	GROSS HUB UI Library
	Pro of AI
]]

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

-- Executor globals (names differ between executors) -----------------
local setClipboard = setclipboard or toclipboard or writeclipboard or write_clipboard
	or (syn and syn.write_clipboard) or (Clipboard and Clipboard.set)
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

----------------------------------------------------------------------
-- Theme
----------------------------------------------------------------------
local Theme = {
	Background = Color3.fromRGB(28, 32, 42),
	Secondary  = Color3.fromRGB(45, 52, 67),
	Element    = Color3.fromRGB(58, 68, 86),
	ElementHover = Color3.fromRGB(76, 90, 113),
	Off        = Color3.fromRGB(92, 106, 130),
	Stroke     = Color3.fromRGB(205, 216, 235),
	Text       = Color3.fromRGB(255, 255, 255),
	SubText    = Color3.fromRGB(210, 218, 232),
	Warning    = Color3.fromRGB(255, 190, 70),
	Accent     = Color3.fromRGB(100, 160, 255),
}

local BUILDER_ICONS = "rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json"
local KEYBOARD_IMAGE = "rbxassetid://121332782788896"
local FONT_TITLE = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Bold)
local FONT_MAIN  = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Medium)

local TI    = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TI_S  = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

local STROKE_T = 0.62 -- contraste maior para elementos e bordas

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function create(class, props, children)
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then inst[k] = v end
	end
	if children then
		for _, c in children do c.Parent = inst end
	end
	if props.Parent then inst.Parent = props.Parent end
	return inst
end

local function corner(parent, r)
	return create("UICorner", { CornerRadius = UDim.new(0, r or 6), Parent = parent })
end

local function stroke(parent, color, trans, thick)
	return create("UIStroke", {
		Color = color or Theme.Stroke,
		Transparency = trans or 0.5,
		Thickness = thick or 1,
		Parent = parent,
	})
end

local function addShadow(parent, blur, trans)
	local ok, shadow = pcall(function()
		return create("UIShadow", {
			BlurRadius = UDim.new(0, blur or 16),
			Transparency = trans or 0.5,
			Parent = parent,
		})
	end)
	return ok and shadow or nil
end

local function addAnimatedGradientBorder(parent, cfg)
	cfg = cfg or {}
	local holder = create("Frame", {
		Name = "AnimatedGradientBorder",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BorderSizePixel = 0,
		ZIndex = cfg.ZIndex or 3,
		Active = false,
		Parent = parent,
	})
	corner(holder, cfg.CornerRadius or 10)

	local colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(92, 178, 255)),
		ColorSequenceKeypoint.new(0.24, Color3.fromRGB(134, 112, 255)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 124, 210)),
		ColorSequenceKeypoint.new(0.76, Color3.fromRGB(111, 235, 224)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(92, 178, 255)),
	})
	local layers = {}
	local function addLayer(name, thickness, transparency)
		local outline = create("UIStroke", {
			Name = name,
			Color = Color3.new(1, 1, 1),
			Thickness = thickness,
			Transparency = transparency,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = holder,
		})
		local gradient = create("UIGradient", {
			Color = colors,
			Rotation = 0,
			Parent = outline,
		})
		table.insert(layers, gradient)
	end

	-- Falloff: o brilho mais forte fica no contorno e desaparece para fora.
	addLayer("OuterBloomFar", 11, 0.93)
	addLayer("OuterBloom", 7, 0.80)
	addLayer("SoftGlow", 4, 0.52)
	addLayer("GradientCore", 2, 0.05)

	local speed = tonumber(cfg.Speed) or 34
	local elapsed = 0
	local connection
	connection = RunService.RenderStepped:Connect(function(delta)
		if not holder.Parent then
			if connection then connection:Disconnect() end
			return
		end
		elapsed = (elapsed + delta * speed) % 360
		for _, gradient in ipairs(layers) do
			gradient.Rotation = elapsed
		end
	end)
	parent.AncestryChanged:Connect(function(_, newParent)
		if not newParent and connection then connection:Disconnect() end
	end)
	return holder
end

local function tween(obj, info, props)
	local t = TweenService:Create(obj, info or TI, props)
	t:Play()
	return t
end

local function icon(name, size, filled, color)
	return create("TextLabel", {
		BackgroundTransparency = 1,
		Text = name or "",
		FontFace = Font.new(BUILDER_ICONS, filled and Enum.FontWeight.Bold or Enum.FontWeight.Regular),
		TextColor3 = color or Theme.Text,
		TextScaled = true,
		Size = UDim2.fromOffset(size or 18, size or 18),
	})
end

local function makeDraggable(frame, handle)
	local dragging, dragInput, startPos, startFramePos
	handle.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startPos = inp.Position
			startFramePos = frame.Position
			inp.Changed:Connect(function()
				if inp.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	handle.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			dragInput = inp
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if inp == dragInput and dragging then
			local delta = inp.Position - startPos
			frame.Position = UDim2.new(
				startFramePos.X.Scale, startFramePos.X.Offset + delta.X,
				startFramePos.Y.Scale, startFramePos.Y.Offset + delta.Y)
		end
	end)
end

local function bindDrag(region, onUpdate)
	local dragging = false
	local function upd(inp)
		local ap, sz = region.AbsolutePosition, region.AbsoluteSize
		local ax = math.clamp((inp.Position.X - ap.X) / sz.X, 0, 1)
		local ay = math.clamp((inp.Position.Y - ap.Y) / sz.Y, 0, 1)
		onUpdate(ax, ay)
	end
	region.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true; upd(inp)
		end
	end)
	region.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			upd(inp)
		end
	end)
end

local function getGuiParent()
	if gethui then return gethui() end
	local ok, cg = pcall(function()
		return (cloneref and cloneref(game:GetService("CoreGui"))) or game:GetService("CoreGui")
	end)
	return ok and cg or game:GetService("CoreGui")
end

local function copyToClipboard(str)
	if not setClipboard then return false end
	return pcall(setClipboard, str)
end

local function openDiscordInvite(code)
	if not httpRequest then return false end
	return pcall(function()
		httpRequest({
			Url = "http://127.0.0.1:6463/rpc?v=1",
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json", Origin = "https://discord.com" },
			Body = HttpService:JSONEncode({
				cmd = "INVITE_BROWSER",
				nonce = HttpService:GenerateGUID(false),
				args = { code = code },
			}),
		})
	end)
end

----------------------------------------------------------------------
-- Library root
----------------------------------------------------------------------
local Library = {}
Library.__index = Library
Library._controls = {}
Library.ConfigFolder = "GrossHubSettings"
local function configPath(name) return Library.ConfigFolder .. "/" .. tostring(name or "default"):gsub("[^%w_%-]", "_") .. ".json" end
local function ensureConfigFolder() if type(isfolder)=="function" and type(makefolder)=="function" and not isfolder(Library.ConfigFolder) then pcall(makefolder, Library.ConfigFolder) end end
local function registerControl(key, control, kind) key=tostring(key or ""); if key~="" then control.ConfigType=kind; Library._controls[key]=control end end

local ScreenGui = create("ScreenGui", {
	Name = "GrossHubUI",
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(ScreenGui) end end)
ScreenGui.Parent = getGuiParent()

-- Notification stack (top-left)
local NotifHolder = create("Frame", {
	Name = "Notifications",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.new(0, 16, 0, 54),
	Size = UDim2.new(0, 260, 1, -70),
	Parent = ScreenGui,
}, {
	create("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

function Library:Notify(cfg)
	cfg = cfg or {}
	local dur = cfg.Duration or 4

	local card = create("Frame", {
		BackgroundColor3 = Theme.Secondary,
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 260, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Parent = NotifHolder,
	})
	corner(card, 8)
	local st = stroke(card, Theme.Stroke, 1)

	local accent = create("Frame", {
		BackgroundColor3 = Theme.Accent, BackgroundTransparency = 1,
		Size = UDim2.new(0, 3, 1, 0), BorderSizePixel = 0, Parent = card,
	})

	local content = create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -24, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = card,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 11), PaddingBottom = UDim.new(0, 11) }),
	})

	local titleLbl = create("TextLabel", {
		BackgroundTransparency = 1, Text = cfg.Title or "Notification", TextTransparency = 1,
		FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1, Parent = content,
	})
	local bodyLbl
	if cfg.Content then
		bodyLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = cfg.Content, TextTransparency = 1,
			FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2, Parent = content,
		})
	end

	card.Position = UDim2.new(0, -26, 0, 0)
	tween(card, TI_S, { BackgroundTransparency = 0, Position = UDim2.new(0, 0, 0, 0) })
	tween(st, TI_S, { Transparency = STROKE_T })
	tween(accent, TI_S, { BackgroundTransparency = 0 })
	tween(titleLbl, TI_S, { TextTransparency = 0 })
	if bodyLbl then tween(bodyLbl, TI_S, { TextTransparency = 0 }) end

	task.delay(dur, function()
		tween(card, TI, { BackgroundTransparency = 1, Position = UDim2.new(0, -26, 0, 0) })
		tween(st, TI, { Transparency = 1 })
		tween(accent, TI, { BackgroundTransparency = 1 })
		tween(titleLbl, TI, { TextTransparency = 1 })
		if bodyLbl then tween(bodyLbl, TI, { TextTransparency = 1 }) end
		task.wait(0.2)
		card:Destroy()
	end)
end

function Library:SaveConfig(name)
	if type(writefile)~="function" then return false,"writefile unavailable" end
	ensureConfigFolder(); local data={}
	for key,control in pairs(self._controls) do local ok,v=pcall(function() return control:Get() end); if ok then if control.ConfigType=="ColorPicker" and typeof(v)=="Color3" then v=v:ToHex() end; data[key]={Type=control.ConfigType,Value=v} end end
	local ok,encoded=pcall(HttpService.JSONEncode,HttpService,data); if not ok then return false,"encode failed" end
	return pcall(writefile,configPath(name),encoded)
end
function Library:LoadConfig(name)
	if type(readfile)~="function" or type(isfile)~="function" then return false,"file API unavailable" end
	local path=configPath(name); if not isfile(path) then return false,"config not found" end
	local ok,data=pcall(HttpService.JSONDecode,HttpService,readfile(path)); if not ok or type(data)~="table" then return false,"decode failed" end
	for key,entry in pairs(data) do local c=self._controls[key]; if c and type(entry)=="table" then local v=entry.Value; if entry.Type=="ColorPicker" and type(v)=="string" then local cok,col=pcall(Color3.fromHex,v); if cok then v=col end end; pcall(function() c:Set(v) end) end end
	return true
end
function Library:DeleteConfig(name) if type(delfile)~="function" or type(isfile)~="function" then return false,"file API unavailable" end; local path=configPath(name); if not isfile(path) then return false,"config not found" end; return pcall(delfile,path) end
function Library:ListConfigs() if type(listfiles)~="function" then return {} end; ensureConfigFolder(); local out={}; for _,path in ipairs(listfiles(self.ConfigFolder)) do local n=tostring(path):match("([^/\\]+)%.json$"); if n then table.insert(out,n) end end; table.sort(out); return out end
function Library:SetAutoLoad(name) if type(writefile)~="function" then return false,"writefile unavailable" end; ensureConfigFolder(); return pcall(writefile,self.ConfigFolder.."/autoload.txt",tostring(name or "default")) end
function Library:AutoLoad(name) if not name and type(isfile)=="function" and type(readfile)=="function" then local q=self.ConfigFolder.."/autoload.txt"; if isfile(q) then name=readfile(q) end end; if not name or name=="" then return false,"no autoload config" end; return self:LoadConfig(name) end

----------------------------------------------------------------------
-- Element Factory (Shared by Tabs and SubTabs)
----------------------------------------------------------------------
local function attachElements(api, page)
	api._order = 0

	local function newRow(height)
		api._order += 1
		local row = create("Frame", {
			BackgroundColor3 = Theme.Element, Size = UDim2.new(1, 0, 0, height or 34),
			LayoutOrder = api._order, BorderSizePixel = 0, Parent = page,
		})
		corner(row, 6)
		stroke(row, Theme.Stroke, STROKE_T)
		return row
	end

	
local function addInfoButton(row, description, title)
if type(description) ~= "string" or description == "" then return nil end
local info = create("ImageButton", { Name = "InfoButton", Image = "", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(12, 12), AutoButtonColor = false, ZIndex = 6, Parent = row })
local infoCircle = create("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), ZIndex = 7, Parent = info })
corner(infoCircle, 5)
local infoStroke = stroke(infoCircle, Theme.SubText, 0, 1.5)
local infoDot = create("Frame", { BackgroundColor3 = Theme.SubText, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 1.75), Size = UDim2.fromOffset(1.75, 1.75), BorderSizePixel = 0, ZIndex = 8, Parent = infoCircle })
corner(infoDot, 0.875)
local infoBar = create("Frame", { BackgroundColor3 = Theme.SubText, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4.25), Size = UDim2.fromOffset(1.75, 4.5), BorderSizePixel = 0, ZIndex = 8, Parent = infoCircle })
corner(infoBar, 0.875)
local popup
info.MouseEnter:Connect(function() tween(infoStroke, TI, { Color = Theme.Accent }); tween(infoDot, TI, { BackgroundColor3 = Theme.Accent }); tween(infoBar, TI, { BackgroundColor3 = Theme.Accent }) end)
info.MouseLeave:Connect(function() if not popup then tween(infoStroke, TI, { Color = Theme.SubText }); tween(infoDot, TI, { BackgroundColor3 = Theme.SubText }); tween(infoBar, TI, { BackgroundColor3 = Theme.SubText }) end end)
info.Activated:Connect(function()
if popup then popup:Destroy(); popup = nil; tween(infoStroke, TI, { Color = Theme.SubText }); tween(infoDot, TI, { BackgroundColor3 = Theme.SubText }); tween(infoBar, TI, { BackgroundColor3 = Theme.SubText }); return end
local width = 250
popup = create("Frame", { Name = "InfoPopup", BackgroundColor3 = Theme.Secondary, BackgroundTransparency = 0.03, Size = UDim2.fromOffset(width, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 100, Parent = ScreenGui })
corner(popup, 8); stroke(popup, Theme.Stroke, 0.25)
create("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = popup })
create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = popup })
create("TextLabel", { BackgroundTransparency = 1, Text = title or "Ajuda", FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1, ZIndex = 101, Parent = popup })
create("TextLabel", { BackgroundTransparency = 1, Text = description, FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, ZIndex = 101, Parent = popup })
task.defer(function()
if not popup or not popup.Parent then return end
local pos, size = row.AbsolutePosition, row.AbsoluteSize
local x = pos.X + size.X + 8
if x + width > ScreenGui.AbsoluteSize.X then x = math.max(8, pos.X - width - 8) end
local y = math.clamp(pos.Y, 8, math.max(8, ScreenGui.AbsoluteSize.Y - 120))
popup.Position = UDim2.fromOffset(x, y)
end)
tween(infoStroke, TI, { Color = Theme.Accent }); tween(infoDot, TI, { BackgroundColor3 = Theme.Accent }); tween(infoBar, TI, { BackgroundColor3 = Theme.Accent })
end)
row.AncestryChanged:Connect(function(_, parent) if not parent and popup then popup:Destroy() end end)
return info
end

function api:CreateLabel(text)
		api._order += 1
		local row = create("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = api._order,
			BorderSizePixel = 0, Parent = page,
		})
		local lbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = text or "Label",
			FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -8, 0, 0),
			Position = UDim2.new(0, 4, 0, 0), Parent = row,
		})
		create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = row })
		return { Set = function(_, t) lbl.Text = t end, Instance = row }
	end

	function api:CreateWarning(text)
		local row = newRow(0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.BackgroundColor3 = Color3.fromRGB(40, 34, 20)
		for _, s in row:GetChildren() do if s:IsA("UIStroke") then s.Color = Theme.Warning; s.Transparency = 0.5 end end
		create("UIPadding", {
			PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
			PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = row,
		})
		local ico = icon("triangle-exclamation", 18, false, Theme.Warning)
		ico.AnchorPoint = Vector2.new(0, 0.5)
		ico.Position = UDim2.new(0, 0, 0.5, 0)
		ico.Parent = row
		local lbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = text or "Warning",
			FontFace = FONT_MAIN, TextColor3 = Theme.Warning, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
			TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, -28, 0, 0), Position = UDim2.new(0, 28, 0, 0), Parent = row,
		})
		return { Set = function(_, t) lbl.Text = t end, Instance = row }
	end

	function api:CreateButton(bcfg)
		bcfg = bcfg or {}
		api._order += 1
		local btnEl = create("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
			Size = UDim2.new(1, 0, 0, 36), LayoutOrder = api._order, BorderSizePixel = 0, Parent = page,
		})
		corner(btnEl, 6); stroke(btnEl, Theme.Stroke, STROKE_T)
		create("TextLabel", {
			BackgroundTransparency = 1, Text = bcfg.Name or "Button",
			FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
			Size = UDim2.new(1, bcfg.Description and -38 or 0, 1, 0), Position = bcfg.Description and UDim2.fromOffset(28, 0) or UDim2.fromOffset(0, 0), Parent = btnEl,
		})
		addInfoButton(btnEl, bcfg.Description, bcfg.Name)
		btnEl.MouseEnter:Connect(function() tween(btnEl, TI, { BackgroundColor3 = Theme.ElementHover }) end)
		btnEl.MouseLeave:Connect(function() tween(btnEl, TI, { BackgroundColor3 = Theme.Element }) end)
		btnEl.Activated:Connect(function()
			tween(btnEl, TI, { BackgroundColor3 = Theme.Accent })
			task.wait(0.12); tween(btnEl, TI, { BackgroundColor3 = Theme.Element })
			if bcfg.Callback then task.spawn(bcfg.Callback) end
		end)
		return { Instance = btnEl }
	end

		function api:CreateToggle(tocfg)
			tocfg = tocfg or {}
			local state = tocfg.Default or false
			local function normalizeKeyCode(value)
				if typeof(value) == "EnumItem" and value.EnumType == Enum.KeyCode and value ~= Enum.KeyCode.Unknown then
					return value
				end
				if type(value) == "string" and value ~= "" then
					local ok, result = pcall(function() return Enum.KeyCode[value] end)
					if ok and result and result ~= Enum.KeyCode.Unknown then return result end
				end
				return nil
			end
			local function formatKeyCode(value)
				if not value then return "_" end
				local aliases = {
					LeftControl = "LCTRL", RightControl = "RCTRL",
					LeftShift = "LSHIFT", RightShift = "RSHIFT",
					LeftAlt = "LALT", RightAlt = "RALT",
					Backspace = "BACK", Return = "ENTER",
				}
				return aliases[value.Name] or string.upper(value.Name)
			end

			local keyCode = normalizeKeyCode(tocfg.Keybind or tocfg.DefaultKeybind or tocfg.Bind)
			local listening = false
			local captureConnection
			local row = newRow(36)
			local btnEl = create("TextButton", {
				Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = row,
			})
			create("TextLabel", {
				BackgroundTransparency = 1, Text = tocfg.Name or "Toggle",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
				Position = tocfg.Description and UDim2.new(0, 36, 0.5, 0) or UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(1, tocfg.Description and -180 or -154, 1, 0), Parent = btnEl,
			})
			addInfoButton(row, tocfg.Description, tocfg.Name)
			local track = create("Frame", {
				BackgroundColor3 = state and Theme.Accent or Theme.Off,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(40, 20), BorderSizePixel = 0, Parent = btnEl,
			})
			corner(track, 10)
			local knob = create("Frame", {
				BackgroundColor3 = Theme.Text, AnchorPoint = Vector2.new(0, 0.5),
				Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
				Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0, Parent = track,
			})
			corner(knob, 8)

			-- Keybind control: the keyboard slides left while waiting for a key.
			local keybindZone = create("Frame", {
				Name = "Keybind", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -56, 0.5, 0), Size = UDim2.fromOffset(84, 26),
				ZIndex = 3, Parent = row,
			})
			local keybindBtn = create("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Secondary,
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
				ZIndex = 3, Parent = keybindZone,
			})
			corner(keybindBtn, 5)
			local keyImage = create("ImageLabel", {
				Name = "KeyboardIcon", Image = tocfg.KeybindImage or KEYBOARD_IMAGE,
				BackgroundTransparency = 1, ImageColor3 = Theme.SubText,
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0),
				Size = UDim2.fromOffset(19, 19), ZIndex = 4, Parent = keybindBtn,
			})
			local captureLabel = create("TextLabel", {
				BackgroundTransparency = 1, Text = "...", FontFace = FONT_TITLE,
				TextColor3 = Theme.Accent, TextSize = 11, TextTransparency = 1,
				TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 25, 0.5, 0), Size = UDim2.fromOffset(24, 18),
				ZIndex = 4, Parent = keybindBtn,
			})
			local keyLabel = create("TextLabel", {
				BackgroundTransparency = 1, Text = formatKeyCode(keyCode), FontFace = FONT_TITLE,
				TextColor3 = keyCode and Theme.Accent or Theme.SubText, TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -3, 0.5, 0), Size = UDim2.fromOffset(48, 18),
				TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4, Parent = keybindBtn,
			})

			local api_obj = {}
			local function refreshKeybindVisual()
				keyLabel.Text = formatKeyCode(keyCode)
				keyLabel.TextColor3 = keyCode and Theme.Accent or Theme.SubText
			end
			local function stopCapture(selectedKey)
				if captureConnection then
					captureConnection:Disconnect()
					captureConnection = nil
				end
				listening = false
				if selectedKey ~= false then keyCode = selectedKey end
				refreshKeybindVisual()
				captureLabel.TextTransparency = 1
				tween(keyImage, TI, { Position = UDim2.new(0, 2, 0.5, 0), ImageColor3 = Theme.SubText })
				tween(keybindBtn, TI, { BackgroundTransparency = 1 })
				if tocfg.KeybindCallback and selectedKey ~= false then
					task.spawn(tocfg.KeybindCallback, keyCode)
				end
			end
			local function beginCapture()
				if listening then
					stopCapture(false)
					return
				end
				listening = true
				keyLabel.Text = ""
				captureLabel.Text = "..."
				captureLabel.TextTransparency = 0
				tween(keyImage, TI, { Position = UDim2.new(0, -4, 0.5, 0), ImageColor3 = Theme.Accent })
				tween(keybindBtn, TI, { BackgroundTransparency = 0.35 })
				captureConnection = UserInputService.InputBegan:Connect(function(input)
					if not listening or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
					if input.KeyCode == Enum.KeyCode.Escape then
						stopCapture(false)
					elseif input.KeyCode ~= Enum.KeyCode.Unknown then
						stopCapture(input.KeyCode)
					end
				end)
			end

			function api_obj:Set(v)
				state = v == true
				tween(track, TI, { BackgroundColor3 = state and Theme.Accent or Theme.Off })
				tween(knob, TI, { Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) })
				if tocfg.Callback then task.spawn(tocfg.Callback, state) end
			end
			function api_obj:Get() return state end
			function api_obj:SetKeybind(v)
				keyCode = normalizeKeyCode(v)
				refreshKeybindVisual()
				if tocfg.KeybindCallback then task.spawn(tocfg.KeybindCallback, keyCode) end
			end
			function api_obj:GetKeybind() return keyCode end
			function api_obj:ClearKeybind() api_obj:SetKeybind(nil) end

			local inputConnection = UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
				if gameProcessedEvent or listening or not keyCode then return end
				if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == keyCode then
					api_obj:Set(not state)
				end
			end)
			row.AncestryChanged:Connect(function(_, parent)
				if not parent then
					inputConnection:Disconnect()
					if captureConnection then captureConnection:Disconnect() end
				end
			end)

			keybindBtn.MouseEnter:Connect(function()
				if not listening then tween(keybindBtn, TI, { BackgroundTransparency = 0.5 }) end
			end)
			keybindBtn.MouseLeave:Connect(function()
				if not listening then tween(keybindBtn, TI, { BackgroundTransparency = 1 }) end
			end)
			keybindBtn.Activated:Connect(beginCapture)
			btnEl.Activated:Connect(function() api_obj:Set(not state) end)
			if state and tocfg.Callback then task.spawn(tocfg.Callback, true) end
			api_obj.Instance = row
			registerControl(tocfg.Flag or tocfg.ConfigKey or tocfg.Name, api_obj, "Toggle")
			return api_obj
		end

	function api:CreateStat(scfg)
		scfg = scfg or {}
		local row = newRow(34)
		create("TextLabel", {
			BackgroundTransparency = 1, Text = scfg.Name or "Stat",
			FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.5, -10, 1, 0), Parent = row,
		})
		local valLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = tostring(scfg.Value or "-"),
			FontFace = FONT_TITLE, TextColor3 = Theme.Accent, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.5, -10, 1, 0), Parent = row,
		})
		return { Set = function(_, v) valLbl.Text = tostring(v) end, Instance = row }
	end

	function api:CreateSlider(slcfg)
		slcfg = slcfg or {}
		local min, max = slcfg.Min or 0, slcfg.Max or 100
		local inc = slcfg.Increment or 1
		local value = math.clamp(slcfg.Default or min, min, max)
		local row = newRow(50)

		create("TextLabel", {
			BackgroundTransparency = 1, Text = slcfg.Name or "Slider",
			FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 10, 0, 6),
			Size = UDim2.new(1, -70, 0, 16), Parent = row,
		})
		local valLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = tostring(value),
			FontFace = FONT_TITLE, TextColor3 = Theme.Accent, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 6), Size = UDim2.new(0, 60, 0, 16), Parent = row,
		})
		local track = create("Frame", {
			BackgroundColor3 = Theme.Off, AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 1, -14), Size = UDim2.new(1, -20, 0, 6),
			BorderSizePixel = 0, Parent = row,
		})
		corner(track, 3)
		local fill = create("Frame", {
			BackgroundColor3 = Theme.Accent, Size = UDim2.new((value - min) / (max - min), 0, 1, 0),
			BorderSizePixel = 0, Parent = track,
		})
		corner(fill, 3)
		local knob = create("Frame", {
			BackgroundColor3 = Theme.Text, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new((value - min) / (max - min), 0, 0.5, 0),
			Size = UDim2.fromOffset(14, 14), BorderSizePixel = 0, ZIndex = 2, Parent = track,
		})
		corner(knob, 7)

		local api_obj = {}
		local function apply(alpha, fire)
			local raw = min + (max - min) * alpha
			value = math.clamp(math.floor(raw / inc + 0.5) * inc, min, max)
			local a = (max - min) == 0 and 0 or (value - min) / (max - min)
			fill.Size = UDim2.new(a, 0, 1, 0)
			knob.Position = UDim2.new(a, 0, 0.5, 0)
			valLbl.Text = tostring(value)
			if fire and slcfg.Callback then task.spawn(slcfg.Callback, value) end
		end
		bindDrag(track, function(ax) apply(ax, true) end)
		function api_obj:Set(v) apply((math.clamp(v, min, max) - min) / (max - min), true) end
		function api_obj:Get() return value end
		api_obj.Instance = row
			registerControl(slcfg.Flag or slcfg.ConfigKey or slcfg.Name, api_obj, "Slider")
		return api_obj
	end

	function api:CreateTextbox(txcfg)
		txcfg = txcfg or {}
		local row = newRow(36)
		create("TextLabel", {
			BackgroundTransparency = 1, Text = txcfg.Name or "Textbox",
			FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.4, -10, 1, 0), Parent = row,
		})
		local boxWrap = create("Frame", {
			BackgroundColor3 = Theme.Secondary, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 0, 0, 24),
			AutomaticSize = Enum.AutomaticSize.X, ClipsDescendants = true,
			BorderSizePixel = 0, Parent = row,
		}, {
			create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
		})
		corner(boxWrap, 5)
		local tbStroke = stroke(boxWrap, Theme.Stroke, STROKE_T)
		local tb = create("TextBox", {
			BackgroundTransparency = 1, Text = txcfg.Default or "",
			PlaceholderText = txcfg.Placeholder or "...", PlaceholderColor3 = Theme.SubText,
			FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 13,
			ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), Parent = boxWrap,
		}, {
			create("UISizeConstraint", {
				MinSize = Vector2.new(txcfg.MinWidth or 56, 0),
				MaxSize = Vector2.new(txcfg.MaxWidth or 180, math.huge),
			}),
		})
		tb.Focused:Connect(function() tween(tbStroke, TI, { Color = Theme.Accent, Transparency = 0.2 }) end)
		tb.FocusLost:Connect(function()
			tween(tbStroke, TI, { Color = Theme.Stroke, Transparency = STROKE_T })
			if txcfg.Callback then task.spawn(txcfg.Callback, tb.Text) end
		end)
		local api_obj = { Set = function(_, t) tb.Text = tostring(t or "") end, Get = function() return tb.Text end, Instance = row }
		registerControl(txcfg.Flag or txcfg.ConfigKey or txcfg.Name, api_obj, "Textbox")
		return api_obj
	end

	function api:CreateColorPicker(ccfg)
		ccfg = ccfg or {}
		local color = ccfg.Default or Color3.fromRGB(255, 0, 0)
		local h, s, v = color:ToHSV()

		local row = newRow(36)
		row.ClipsDescendants = true
		local header = create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), Parent = row })
		create("TextLabel", {
			BackgroundTransparency = 1, Text = ccfg.Name or "Color",
			FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(1, -60, 1, 0), Parent = header,
		})
		local swatch = create("Frame", {
			BackgroundColor3 = color, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(34, 18),
			BorderSizePixel = 0, Parent = header,
		})
		corner(swatch, 4); stroke(swatch, Theme.Stroke, 0.4)

		local body = create("Frame", {
			BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 36),
			Size = UDim2.new(1, 0, 0, 130), Visible = false, Parent = row,
		})
		create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), Parent = body })

		local sv = create("Frame", {
			BackgroundColor3 = Color3.fromHSV(h, 1, 1), Size = UDim2.new(1, -34, 1, 0),
			BorderSizePixel = 0, Parent = body,
		})
		corner(sv, 4)
		create("Frame", { BackgroundColor3 = Color3.new(1,1,1), Size = UDim2.new(1,0,1,0), BorderSizePixel = 0, Parent = sv }, {
			create("UIGradient", { Color = ColorSequence.new(Color3.new(1,1,1)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,0), NumberSequenceKeypoint.new(1,1) }) }),
			create("UICorner", { CornerRadius = UDim.new(0,4) }),
		})
		create("Frame", { BackgroundColor3 = Color3.new(0,0,0), Size = UDim2.new(1,0,1,0), BorderSizePixel = 0, Parent = sv }, {
			create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(0,0,0)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(1,0) }) }),
			create("UICorner", { CornerRadius = UDim.new(0,4) }),
		})
		local svCursor = create("Frame", {
			BackgroundColor3 = Color3.new(1,1,1), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(s, 0, 1 - v, 0), Size = UDim2.fromOffset(8, 8),
			BorderSizePixel = 0, ZIndex = 5, Parent = sv,
		})
		corner(svCursor, 4); stroke(svCursor, Color3.new(0,0,0), 0.2)

		local hue = create("Frame", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, 22, 1, 0), BorderSizePixel = 0, Parent = body,
		}, {
			create("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255,0,0)),
					ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255,255,0)),
					ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0,255,0)),
					ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0,255,255)),
					ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0,0,255)),
					ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255,0,255)),
					ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255,0,0)),
				}),
			}),
			create("UICorner", { CornerRadius = UDim.new(0, 4) }),
		})
		local hueCursor = create("Frame", {
			BackgroundColor3 = Color3.new(1,1,1), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, h, 0), Size = UDim2.new(1, 4, 0, 4),
			BorderSizePixel = 0, ZIndex = 5, Parent = hue,
		})
		corner(hueCursor, 2); stroke(hueCursor, Color3.new(0,0,0), 0.2)

		local function refresh(fire)
			color = Color3.fromHSV(h, s, v)
			sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
			svCursor.Position = UDim2.new(s, 0, 1 - v, 0)
			hueCursor.Position = UDim2.new(0.5, 0, h, 0)
			swatch.BackgroundColor3 = color
			if fire and ccfg.Callback then task.spawn(ccfg.Callback, color) end
		end
		bindDrag(sv, function(ax, ay) s = ax; v = 1 - ay; refresh(true) end)
		bindDrag(hue, function(_, ay) h = ay; refresh(true) end)

		local open = false
		header.Activated:Connect(function()
			open = not open
			if open then body.Visible = true end
			tween(row, TI_S, { Size = UDim2.new(1, 0, 0, open and 172 or 36) })
			if not open then task.delay(0.12, function() if not open then body.Visible = false end end) end
		end)

		local api_obj = {}
		function api_obj:Set(c) h, s, v = c:ToHSV(); refresh(true) end
		function api_obj:Get() return color end
		api_obj.Instance = row
			registerControl(ccfg.Flag or ccfg.ConfigKey or ccfg.Name, api_obj, "ColorPicker")
		return api_obj
	end

	function api:CreateDropdown(dcfg)
		dcfg = dcfg or {}
		local options = dcfg.Options or {}
		local multi = dcfg.Multi or false
		local selected = {}
		if dcfg.Default then
			if type(dcfg.Default) == "table" then
				for _, d in dcfg.Default do selected[d] = true end
			else selected[dcfg.Default] = true end
		end

		local row = newRow(36)
		row.ClipsDescendants = true
		local header = create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), Parent = row })
		create("TextLabel", {
			BackgroundTransparency = 1, Text = dcfg.Name or "Dropdown",
			FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = header,
		})
		local valLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = "",
			FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -32, 0.5, 0),
			Size = UDim2.new(0.5, -8, 1, 0), Parent = header,
		})
		local chev = icon("chevron-down", 16, false, Theme.SubText)
		chev.AnchorPoint = Vector2.new(1, 0.5)
		chev.Position = UDim2.new(1, -10, 0.5, 0)
		chev.Parent = header

		local list = create("Frame", {
			BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 36),
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Visible = false, Parent = row,
		}, {
			create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
			create("UIPadding", { PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8), PaddingBottom = UDim.new(0,8) }),
		})

		local function updateValLabel()
			local picked = {}
			for _, o in options do if selected[o] then table.insert(picked, o) end end
			valLbl.Text = #picked == 0 and "None" or table.concat(picked, ", ")
		end

		local api_obj = {}
		local optionBtns = {}

		local function rebuild()
			for _, b in optionBtns do b.btn:Destroy() end
			table.clear(optionBtns)
			for i, opt in options do
				local ob = create("TextButton", {
					Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Secondary,
					Size = UDim2.new(1, 0, 0, 28), LayoutOrder = i, BorderSizePixel = 0, Parent = list,
				})
				corner(ob, 5)
				local txt = create("TextLabel", {
					BackgroundTransparency = 1, Text = opt, FontFace = FONT_MAIN,
					TextColor3 = selected[opt] and Theme.Accent or Theme.SubText, TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 8, 0, 0),
					Size = UDim2.new(1, -30, 1, 0), Parent = ob,
				})
				local check = icon("check", 14, false, Theme.Accent)
				check.AnchorPoint = Vector2.new(1, 0.5)
				check.Position = UDim2.new(1, -8, 0.5, 0)
				check.Visible = selected[opt] == true
				check.Parent = ob

				ob.MouseEnter:Connect(function() tween(ob, TI, { BackgroundColor3 = Theme.ElementHover }) end)
				ob.MouseLeave:Connect(function() tween(ob, TI, { BackgroundColor3 = Theme.Secondary }) end)
				ob.Activated:Connect(function()
					if multi then
						selected[opt] = not selected[opt]
					else
						table.clear(selected); selected[opt] = true
					end
					for _, b in optionBtns do
						local on = selected[b.opt] == true
						b.check.Visible = on
						tween(b.txt, TI, { TextColor3 = on and Theme.Accent or Theme.SubText })
					end
					updateValLabel()
					if dcfg.Callback then
						if multi then
							local out = {}
							for _, o in options do if selected[o] then table.insert(out, o) end end
							task.spawn(dcfg.Callback, out)
						else
							task.spawn(dcfg.Callback, opt)
						end
					end
					if not multi then
						task.wait(0.05)
						api_obj._toggle(false)
					end
				end)
				table.insert(optionBtns, { btn = ob, opt = opt, txt = txt, check = check })
			end
			updateValLabel()
		end

		local function openHeight()
			local n = #options
			if n == 0 then return 44 end
			return 36 + (n * 28) + ((n - 1) * 2) + 8
		end

		local open = false
		function api_obj._toggle(force)
			if force ~= nil then open = force else open = not open end
			if open then list.Visible = true end
			tween(row, TI_S, { Size = UDim2.new(1, 0, 0, open and openHeight() or 36) })
			tween(chev, TI, { Rotation = open and 180 or 0 })
			if not open then task.delay(0.12, function() if not open then list.Visible = false end end) end
		end
		header.Activated:Connect(function() api_obj._toggle() end)

		function api_obj:Refresh(newOpts)
			options = newOpts or options
			rebuild()
			if open then api_obj._toggle(true) end
		end
		function api_obj:Set(val)
			table.clear(selected)
			if type(val) == "table" then for _, x in val do selected[x] = true end
			else selected[val] = true end
			rebuild()
		end
		function api_obj:Get()
			local out = {}
			for _, o in options do if selected[o] then table.insert(out, o) end end
			return multi and out or out[1]
		end
		api_obj.Instance = row
		rebuild()
			registerControl(dcfg.Flag or dcfg.ConfigKey or dcfg.Name, api_obj, "Dropdown")
		return api_obj
	end
end

----------------------------------------------------------------------
-- Window & Floating Toggle Button
----------------------------------------------------------------------
function Library:CreateWindow(cfg)
	cfg = cfg or {}
	if cfg.Accent then Theme.Accent = cfg.Accent end

	local Window = { Tabs = {}, _current = nil }
	Library.ConfigFolder = cfg.ConfigFolder or Library.ConfigFolder

	-- Main Window Frame
	local BG = create("CanvasGroup", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(720, tonumber(cfg.MinHeight) or 260),
		BackgroundColor3 = Theme.Background,
		BackgroundTransparency = cfg.BackgroundTransparency or 0.06,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = ScreenGui,
	})
	corner(BG, 10)
	stroke(BG, Theme.Stroke, 0.38, 1.2)
	addShadow(BG, 20, 0.5)
	if cfg.AnimatedBorderGlow ~= false then
		addAnimatedGradientBorder(BG, { CornerRadius = 10, Speed = cfg.BorderGlowSpeed or 34, ZIndex = 3 })
	end

	-- Floating Toggle Button
	local ToggleBtn = create("TextButton", {
		Name = "GrossHubToggle",
		BackgroundColor3 = Theme.Secondary,
		Position = UDim2.new(0, 30, 0, 200),
		Size = UDim2.fromOffset(50, 50),
		AutoButtonColor = false,
		Text = "",
		ZIndex = 99,
		Parent = ScreenGui,
	})
	corner(ToggleBtn, 12)
	stroke(ToggleBtn, Theme.Accent, 0.3, 1.5)
	addShadow(ToggleBtn, 12, 0.4)

	local toggleLogo = create("ImageLabel", {
		Name = "Logo",
		Image = "rbxassetid://120694317945692",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0.85, 0, 0.85, 0),
		Parent = ToggleBtn
	})

	makeDraggable(ToggleBtn, ToggleBtn)

	local isOpen = true
	local toggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift
	if type(toggleKey) == "string" then
		local ok, parsed = pcall(function()
			return Enum.KeyCode[toggleKey]
		end)
		if ok and parsed then toggleKey = parsed end
	end

	local function toggleHub()
		isOpen = not isOpen
		BG.Visible = isOpen
		tween(ToggleBtn, TI, { BackgroundColor3 = isOpen and Theme.Accent or Theme.Secondary })
		tween(toggleLogo, TI, { ImageColor3 = isOpen and Theme.Text or Color3.new(1,1,1) })
	end

	ToggleBtn.Activated:Connect(toggleHub)
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == toggleKey then
			toggleHub()
		end
	end)

	-- Top bar
	local TopBar = create("Frame", {
		Name = "TopBar",
		BackgroundColor3 = Theme.Secondary,
		BackgroundTransparency = 0.02,
		Size = UDim2.new(1, 0, 0, 45),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = BG,
	})
	stroke(TopBar, Theme.Stroke, 0.68)
	addShadow(TopBar, 10, 0.86)

	create("TextLabel", {
		Name = "Title", Text = cfg.Title or "GROSS HUB",
		FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.new(0, 210, 0, 22),
		Parent = TopBar,
	})

	local function ctrlBtn(iconName, offsetX, hoverColor)
		local b = create("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offsetX, 0.5, 0), Size = UDim2.fromOffset(26, 26),
			Parent = TopBar,
		})
		corner(b, 6)
		local ic = icon(iconName, 16, false, Theme.SubText)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.new(0.5, 0, 0.5, 0)
		ic.Parent = b
		b.MouseEnter:Connect(function()
			tween(b, TI, { BackgroundTransparency = 0 })
			tween(ic, TI, { TextColor3 = hoverColor or Theme.Text })
		end)
		b.MouseLeave:Connect(function()
			tween(b, TI, { BackgroundTransparency = 1 })
			tween(ic, TI, { TextColor3 = Theme.SubText })
		end)
		return b
	end

	local CloseBtn = ctrlBtn("x", -10, Color3.fromRGB(255, 90, 90))
	local MinBtn   = ctrlBtn("minus", -42, Theme.Text)
	local DcBtn    = ctrlBtn("discord", -74, Color3.fromRGB(88, 101, 242))

	-- Perfil compacto do jogador no cabeçalho. O nome nunca invade os controles.
	local profile = create("Frame", {
		Name = "PlayerProfile", BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.42,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -136, 0.5, 0),
		Size = UDim2.fromOffset(145, 34), BorderSizePixel = 0, ZIndex = 6, Parent = TopBar,
	})
	corner(profile, 8); stroke(profile, Theme.Stroke, 0.78)
	local localPlayer = Players.LocalPlayer
	local userId = localPlayer and localPlayer.UserId or 0
	local avatar = create("ImageLabel", {
		Name = "Avatar", Image = userId > 0 and ("rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=48&h=48") or "",
		BackgroundColor3 = Theme.Off, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(26, 26), ZIndex = 7, Parent = profile,
	})
	corner(avatar, 13); stroke(avatar, Theme.Stroke, 0.4)
	local playerName = localPlayer and localPlayer.DisplayName or "Player"
	local playerUser = localPlayer and localPlayer.Name or "player"
	create("TextLabel", {
		Name = "DisplayName", BackgroundTransparency = 1, Text = playerName, FontFace = FONT_TITLE,
		TextColor3 = Theme.Text, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.new(0, 38, 0, 5),
		Size = UDim2.new(1, -44, 0, 13), ZIndex = 7, Parent = profile,
	})
	create("TextLabel", {
		Name = "Username", BackgroundTransparency = 1, Text = "@" .. playerUser, FontFace = FONT_MAIN,
		TextColor3 = Theme.SubText, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.new(0, 38, 0, 18),
		Size = UDim2.new(1, -44, 0, 11), ZIndex = 7, Parent = profile,
	})

	local SettingsBtn = create("ImageButton", {
		Name = "SettingsButton", Image = "rbxassetid://7059346373", ImageColor3 = Theme.SubText,
		BackgroundColor3 = Theme.Element, BackgroundTransparency = 1, AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -284, 0.5, 0),
		Size = UDim2.fromOffset(26, 26), ZIndex = 8, Parent = TopBar,
	})
	corner(SettingsBtn, 6)
	local settingsRotation = 0
	SettingsBtn.MouseEnter:Connect(function()
		tween(SettingsBtn, TI, { BackgroundTransparency = 0, ImageColor3 = Theme.Accent })
		settingsRotation += 360
		tween(SettingsBtn, TI_S, { Rotation = settingsRotation })
	end)
	SettingsBtn.MouseLeave:Connect(function()
		tween(SettingsBtn, TI, { BackgroundTransparency = 1, ImageColor3 = Theme.SubText })
	end)

	local DC_LINK = cfg.DiscordInvite or "https://discord.gg/grosshub"
	local DC_CODE = cfg.DiscordCode or "grosshub"

	DcBtn.Activated:Connect(function()
		local copied = copyToClipboard(DC_LINK)
		local opened = openDiscordInvite(DC_CODE)
		local msg
		if opened and copied then msg = "Opening invite - link also copied"
		elseif opened then msg = "Opening invite in Discord"
		elseif copied then msg = "Invite link copied to clipboard"
		else msg = "Clipboard unavailable: " .. DC_LINK end
		Library:Notify({ Title = "Discord", Content = msg, Duration = 3 })
	end)

	-- Body
	local Body = create("Frame", {
		Name = "Body", BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 45), Size = UDim2.new(1, 0, 1, -45),
		ClipsDescendants = true,
		Parent = BG,
	})

	-- Tab list (left)
	local TabList = create("ScrollingFrame", {
		Name = "TabList", BackgroundColor3 = Theme.Secondary, BackgroundTransparency = 0.2,
		BorderSizePixel = 0, Size = UDim2.new(0, 140, 1, 0),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke, ScrollBarImageTransparency = 0.5,
		Parent = Body,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
	})

	-- Content (right)
	local Content = create("Frame", {
		Name = "Content", BackgroundTransparency = 1,
		Position = UDim2.new(0, 141, 0, 0), Size = UDim2.new(1, -141, 1, 0),
		Parent = Body,
	})

	create("Frame", {
		Name = "SideDivider", BackgroundColor3 = Theme.Stroke, BackgroundTransparency = STROKE_T,
		BorderSizePixel = 0, Position = UDim2.new(0, 140, 0, 0), Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 2, Parent = Body,
	})

	makeDraggable(BG, TopBar)

	CloseBtn.Activated:Connect(function()
		tween(BG, TI, { GroupTransparency = 1, Size = UDim2.fromOffset(BG.AbsoluteSize.X, 0) })
		task.wait(0.18)
		ScreenGui:Destroy()
	end)

	local minimized = false
	local WINDOW_WIDTH = 720
	local MIN_WINDOW_HEIGHT = math.max(220, tonumber(cfg.MinHeight) or 260)
	local MAX_WINDOW_HEIGHT = math.max(MIN_WINDOW_HEIGHT, tonumber(cfg.MaxHeight) or 720)
	local CONTENT_BOTTOM_PADDING = tonumber(cfg.ContentBottomPadding) or 18
	Window._contentHeight = MIN_WINDOW_HEIGHT
	local function resizeWindowToContent(content, extraHeight)
		if not content or not content.Parent then return end
		local desired = math.ceil(content.AbsoluteSize.Y + 45 + CONTENT_BOTTOM_PADDING + (extraHeight or 0))
		local height = math.clamp(desired, MIN_WINDOW_HEIGHT, MAX_WINDOW_HEIGHT)
		Window._contentHeight = height
		if not minimized then
			tween(BG, TI_S, { Size = UDim2.fromOffset(WINDOW_WIDTH, height) })
		end
	end
	MinBtn.Activated:Connect(function()
		minimized = not minimized
		Body.Visible = not minimized
		tween(BG, TI, { Size = UDim2.fromOffset(WINDOW_WIDTH, minimized and 45 or Window._contentHeight) })
	end)

		function Window:CreateTab(tcfg)
			tcfg = tcfg or {}
			local tabName = tcfg.Name or "Tab"
			local tabIcon = tcfg.Icon or "folder"
			-- Image/ImageId aceita número puro ou URL rbxassetid://.
			local tabImage = tcfg.Image or tcfg.ImageId
			if tabImage ~= nil then
				tabImage = tostring(tabImage)
				if not string.find(tabImage, "://", 1, true) then
					tabImage = "rbxassetid://" .. tabImage
				end
			end

		local Tab = { SubTabs = {}, _currentSub = nil }

		local pageWrap = create("Frame", {
			Name = tabName .. "Page", BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0), Visible = false, Parent = Content,
		})

		-- Sub-tab navigation bar (horizontal at top)
		local subNav = create("ScrollingFrame", {
			Name = "SubNav", BackgroundColor3 = Theme.Secondary, BackgroundTransparency = 0.5,
			BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 32),
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollBarThickness = 0, Visible = false, Parent = pageWrap,
		}, {
			create("UIListLayout", { Padding = UDim.new(0, 0), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		stroke(subNav, Theme.Stroke, STROKE_T, 1)

		-- Main content area (under subNav or full page)
			local mainScroll = create("ScrollingFrame", {
				Name = "MainScroll", BackgroundTransparency = 1,
				Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 1, 0),
				CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.None,
				ScrollingDirection = Enum.ScrollingDirection.Y, ScrollingEnabled = true,
				ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
				ScrollBarImageTransparency = 0.5, ClipsDescendants = true, Parent = pageWrap,
			})
			local mainContent = create("Frame", {
				Name = "MainContent", BackgroundTransparency = 1,
				Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
				Parent = mainScroll,
			}, {
				create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
				create("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
			})
			local mainLayout = mainContent:FindFirstChildOfClass("UIListLayout")
			local mainPadding = mainContent:FindFirstChildOfClass("UIPadding")
			local function updateMainCanvas()
				if not mainLayout or not mainLayout.Parent then return end
				local paddingY = mainPadding and (mainPadding.PaddingTop.Offset + mainPadding.PaddingBottom.Offset) or 0
				mainScroll.CanvasSize = UDim2.fromOffset(0, math.ceil(mainContent.AbsoluteSize.Y + paddingY + 2))
				if Window._current == Tab then resizeWindowToContent(mainContent, subNav.Visible and 32 or 0) end
			end
			local mainLayoutConnection = mainLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateMainCanvas)
			local mainContentConnection = mainContent:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateMainCanvas)
			updateMainCanvas()
			pageWrap.AncestryChanged:Connect(function(_, parent)
				if not parent then
					if mainLayoutConnection then mainLayoutConnection:Disconnect() end
					if mainContentConnection then mainContentConnection:Disconnect() end
				end
			end)

		local btn = create("TextButton", {
			Name = tabName .. "Btn", Text = "", AutoButtonColor = false,
			BackgroundColor3 = Theme.Element, BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 34), Parent = TabList,
		})
		corner(btn, 6)
					local ic
			if tabImage then
				ic = create("ImageLabel", {
					Name = "ImageIcon", Image = tabImage,
					BackgroundTransparency = 1, ImageColor3 = Theme.SubText,
					ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromOffset(16, 16),
				})
			else
				ic = icon(tabIcon, 16, false, Theme.SubText)
			end
			ic.AnchorPoint = Vector2.new(0, 0.5)
			ic.Position = UDim2.new(0, 8, 0.5, 0)
			ic.Parent = btn

		local nameLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = tabName, FontFace = FONT_MAIN,
			TextColor3 = Theme.SubText, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 32, 0.5, 0),
			Size = UDim2.new(1, -40, 1, 0), Parent = btn,
		})

		local function select()
			if Window._current == Tab then return end
			if Window._current then
				local cur = Window._current
				cur._wrap.Visible = false
				tween(cur._btn, TI, { BackgroundTransparency = 1 })
									tween(cur._icon, TI, tabImage and { ImageColor3 = Theme.SubText } or { TextColor3 = Theme.SubText })

				tween(cur._name, TI, { TextColor3 = Theme.SubText })
			end
				Window._current = Tab
				pageWrap.Visible = true
				resizeWindowToContent(mainContent, subNav.Visible and 32 or 0)
				tween(btn, TI, { BackgroundTransparency = 0.6 })
						tween(ic, TI, tabImage and { ImageColor3 = Theme.Accent } or { TextColor3 = Theme.Accent })

			tween(nameLbl, TI, { TextColor3 = Theme.Text })
		end

		btn.MouseEnter:Connect(function() if not pageWrap.Visible then tween(btn, TI, { BackgroundTransparency = 0.6 }) end end)
		btn.MouseLeave:Connect(function() if not pageWrap.Visible then tween(btn, TI, { BackgroundTransparency = 1 }) end end)
		btn.Activated:Connect(select)

		Tab._btn, Tab._icon, Tab._name, Tab._wrap = btn, ic, nameLbl, pageWrap
		table.insert(Window.Tabs, Tab)
		if #Window.Tabs == 1 then select() end

		-- Attach standard elements to the main tab page
			attachElements(Tab, mainContent)

		function Tab:CreateSubTab(stcfg)
			stcfg = stcfg or {}
			local subName = stcfg.Name or "SubTab"
			subNav.Visible = true
			mainScroll.Position = UDim2.new(0, 0, 0, 32)
			mainScroll.Size = UDim2.new(1, 0, 1, -32)

			local SubTab = {}
			local subPage = create("ScrollingFrame", {
				Name = subName .. "Page", BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(),
				AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
				ScrollBarImageColor3 = Theme.Stroke, ScrollBarImageTransparency = 0.5,
				Visible = false, Parent = pageWrap,
				Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(1, 0, 1, -32),
			}, {
				create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
				create("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
			})

			local subBtn = create("TextButton", {
				Name = subName .. "Btn", Text = subName, FontFace = FONT_MAIN,
				TextColor3 = Theme.SubText, TextSize = 13, AutoButtonColor = false,
				BackgroundColor3 = Theme.Accent, BackgroundTransparency = 1,
				Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
				Parent = subNav,
			}, {
				create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
			})
			local underline = create("Frame", {
				BackgroundColor3 = Theme.Accent, BorderSizePixel = 0,
				Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2),
				Visible = false, Parent = subBtn,
			})

			local function subSelect()
				if Tab._currentSub == SubTab then return end
				if Tab._currentSub then
					local cur = Tab._currentSub
					cur._page.Visible = false
					cur._line.Visible = false
					tween(cur._btn, TI, { TextColor3 = Theme.SubText })
				end
				-- Hide main scroll if sub-tabs exist
				mainScroll.Visible = false
				Tab._currentSub = SubTab
				subPage.Visible = true
				underline.Visible = true
				tween(subBtn, TI, { TextColor3 = Theme.Text })
			end

			subBtn.Activated:Connect(subSelect)
			SubTab._btn, SubTab._page, SubTab._line = subBtn, subPage, underline
			table.insert(Tab.SubTabs, SubTab)
			if #Tab.SubTabs == 1 then subSelect() end

			attachElements(SubTab, subPage)
			return SubTab
		end

		return Tab
	end


	-- Settings modal: não ocupa uma aba e é aberto pela engrenagem do cabeçalho.
	local SettingsModal = create("Frame", {
		Name = "SettingsModal", BackgroundColor3 = Theme.Secondary, BackgroundTransparency = 0.08,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(330, 285), Visible = false, ZIndex = 30, Parent = BG,
	})
	corner(SettingsModal, 10); stroke(SettingsModal, Theme.Stroke, 0.35, 1.2); addShadow(SettingsModal, 18, 0.35)
	create("TextLabel", { Name = "SettingsTitle", BackgroundTransparency = 1, Text = "Settings", FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -52, 0, 24), ZIndex = 31, Parent = SettingsModal })
	local SettingsClose = create("TextButton", { Text = "×", FontFace = FONT_TITLE, TextColor3 = Theme.SubText, TextSize = 22, BackgroundTransparency = 1, AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 7), Size = UDim2.fromOffset(26, 26), ZIndex = 31, Parent = SettingsModal })
	SettingsClose.MouseEnter:Connect(function() tween(SettingsClose, TI, { TextColor3 = Color3.fromRGB(255, 90, 90) }) end)
	SettingsClose.MouseLeave:Connect(function() tween(SettingsClose, TI, { TextColor3 = Theme.SubText }) end)
	local SettingsScroll = create("ScrollingFrame", { Name = "SettingsScroll", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke, ZIndex = 31, Parent = SettingsModal }, { create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = nil }), create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = nil }) })
	for _, child in ipairs(SettingsScroll:GetChildren()) do if child:IsA("UIListLayout") or child:IsA("UIPadding") then child.Parent = SettingsScroll end end
	local SettingsApi = {}
	attachElements(SettingsApi, SettingsScroll)
	SettingsApi:CreateLabel("Configurações salvas")
	local ConfigName = SettingsApi:CreateTextbox({ Name = "Nome da configuração", Flag = "", Default = "default", Placeholder = "ex.: combate, farm, pvp" })
	local ConfigList = SettingsApi:CreateDropdown({ Name = "Configurações disponíveis", Flag = "", Options = Library:ListConfigs() })
	local function selectedConfigName() local typed = tostring(ConfigName:Get() or ""):gsub("^%s+", ""):gsub("%s+$", ""); if typed ~= "" then return typed end; return ConfigList:Get() or "default" end
	local function refreshConfigList(selectName) local names = Library:ListConfigs(); ConfigList:Refresh(names); if selectName and selectName ~= "" then ConfigList:Set(selectName) end end
	local function configNotice(title, ok, message) Library:Notify({ Title = ok and title or ("Erro: " .. title), Content = tostring(message or (ok and "Concluído" or "Falha")), Duration = 3 }) end
	SettingsApi:CreateButton({ Name = "Salvar configuração", Description = "Salva todos os controles registrados usando o nome digitado.", Callback = function() local name = selectedConfigName(); local ok, message = Library:SaveConfig(name); refreshConfigList(name); configNotice("Configuração salva", ok, message or name) end })
	SettingsApi:CreateButton({ Name = "Deletar configuração", Description = "Remove a configuração selecionada ou o nome digitado.", Callback = function() local name = selectedConfigName(); local ok, message = Library:DeleteConfig(name); refreshConfigList(); configNotice("Configuração deletada", ok, message or name) end })
	SettingsApi:CreateButton({ Name = "Load config", Description = "Carrega os valores da configuração selecionada.", Callback = function() local name = selectedConfigName(); local ok, message = Library:LoadConfig(name); configNotice("Configuração carregada", ok, message or name) end })
	SettingsApi:CreateButton({ Name = "Autoload config", Description = "Define a configuração selecionada para carregar automaticamente na próxima execução.", Callback = function() local name = selectedConfigName(); local ok, message = Library:SetAutoLoad(name); configNotice("Autoload definido", ok, message or name) end })
	Window.Settings = SettingsApi
	SettingsBtn.Activated:Connect(function() SettingsModal.Visible = not SettingsModal.Visible; if SettingsModal.Visible then tween(SettingsModal, TI_S, { BackgroundTransparency = 0.08 }) end end)
	SettingsClose.Activated:Connect(function() SettingsModal.Visible = false end)

	function Window:SaveConfig(name) return Library:SaveConfig(name) end
	function Window:LoadConfig(name) return Library:LoadConfig(name) end
	function Window:DeleteConfig(name) return Library:DeleteConfig(name) end
	function Window:ListConfigs() return Library:ListConfigs() end
	function Window:SetAutoLoad(name) return Library:SetAutoLoad(name) end
	function Window:AutoLoad(name) return Library:AutoLoad(name) end
	Window.Instance = BG
	if cfg.AutoLoad then task.defer(function() Library:AutoLoad(cfg.AutoLoad == true and nil or cfg.AutoLoad) end) end
	return Window
end

return Library

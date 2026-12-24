--[=[
    GrossHubUI - Example
    Teste: RightShift fecha/abre o menu.
]=]

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/gss6506507-pixel/Roblox-GrossHub-Library/main/GrossHubUI.lua?v=help-info-1"))()

local Window = Library:CreateWindow({
    Title = "GrossHubUI Example",
    ToggleKey = Enum.KeyCode.RightShift,
    ConfigFolder = "GrossHubUISettings",
})

local Main = Window:CreateTab({
    Name = "Main",
    Icon = "home",
})

local Settings = Window:CreateTab({
    Name = "Settings",
    Icon = "gear",
})

local KillAura = Main:CreateToggle({
    Name = "Kill Aura",
    Flag = "KillAura",
    Default = false,
    Description = "Ativa ou desativa a Kill Aura. Quando ligada, o script procura alvos válidos dentro do alcance configurado e executa a ação definida pelo seu código de combate.",
    Callback = function(value)
        Library:Notify({ Title = "Kill Aura", Content = value and "Ativada" or "Desativada", Duration = 2 })
    end,
})

local Enabled = Main:CreateToggle({
    Name = "Enabled",
    Flag = "Enabled",
    Default = false,
    Callback = function(value)
        Library:Notify({
            Title = "Enabled",
            Content = value and "Toggle ativado" or "Toggle desativado",
            Duration = 2,
        })
    end,
})

local Speed = Main:CreateSlider({
    Name = "Speed",
    Flag = "Speed",
    Min = 1,
    Max = 100,
    Increment = 1,
    Default = 25,
})

local Mode = Main:CreateDropdown({
    Name = "Mode",
    Flag = "Mode",
    Options = { "Normal", "Fast", "Silent" },
    Default = "Normal",
})

local Message = Main:CreateTextbox({
    Name = "Message",
    Flag = "Message",
    Default = "GrossHubUI funcionando",
    Placeholder = "Digite uma mensagem",
    Callback = function(text)
        if text ~= "" then
            Library:Notify({ Title = "Message", Content = text, Duration = 3 })
        end
    end,
})

local Accent = Settings:CreateColorPicker({
    Name = "Accent",
    Flag = "Accent",
    Default = Color3.fromRGB(100, 160, 255),
})

Settings:CreateButton({
    Name = "Notificar",
    Callback = function()
        Library:Notify({
            Title = "Teste",
            Content = "Notificação no canto superior esquerdo.",
            Duration = 4,
        })
    end,
})

Settings:CreateButton({
    Name = "Salvar config: default",
    Callback = function()
        local ok, message = Window:SaveConfig("default")
        Library:Notify({
            Title = ok and "Configuração salva" or "Erro ao salvar",
            Content = tostring(message or "default"),
            Duration = 3,
        })
    end,
})

Settings:CreateButton({
    Name = "Carregar config: default",
    Callback = function()
        local ok, message = Window:LoadConfig("default")
        Library:Notify({
            Title = ok and "Configuração carregada" or "Erro ao carregar",
            Content = tostring(message or "default"),
            Duration = 3,
        })
    end,
})

-- Descomente para carregar automaticamente ao iniciar:
-- Window:AutoLoad("default")
-- Window:SetAutoLoad("default")

Library:Notify({
    Title = "GrossHubUI",
    Content = "Pressione RightShift para abrir ou fechar o menu.",
    Duration = 5,
})

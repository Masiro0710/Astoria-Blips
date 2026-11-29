local ShopBlips = {}
local MenuLocation = nil
local MenuOpen = false
local Lang = Locales[Config.Locale] or Locales.en

SetNuiFocus(false, false)

local function Notify(message, notifyType)
    if Bridge.Notify == 'ox_lib' then
        TriggerEvent('ox_lib:notify', { title = 'Astoria-Blips', description = message, type = notifyType or 'inform' })
    elseif Bridge.Notify == 'okokNotify' then
        TriggerEvent('okokNotify:Alert', 'Astoria-Blips', message, 5000, notifyType or 'info')
    elseif Bridge.Notify == 'esx' then
        Bridge.Core.ShowNotification(message)
    else
        TriggerEvent('QBCore:Notify', message, notifyType or 'primary')
    end
end

local function CreateShopBlip(jobName, isOpen)
    local shop = Config.Shops[jobName]
    if not shop then return end

    if ShopBlips[jobName] and DoesBlipExist(ShopBlips[jobName]) then
        RemoveBlip(ShopBlips[jobName])
    end

    local data = isOpen and shop.openBlip or shop.closedBlip
    local coords = data.coords
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, data.sprite)
    SetBlipDisplay(blip, 4)
    SetBlipScale(blip, data.scale)
    SetBlipColour(blip, data.color)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(('%s (%s)'):format(shop.label, isOpen and Lang.blip.open or Lang.blip.closed))
    EndTextCommandSetBlipName(blip)
    ShopBlips[jobName] = blip
end

local function SetAllBlips(states)
    for jobName in pairs(Config.Shops) do
        CreateShopBlip(jobName, states and states[jobName] == true or false)
    end
end

local function CloseMenu()
    if not MenuOpen then return end
    MenuOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function OpenMenu(data)
    MenuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data, locale = Lang.ui })
end

RegisterNetEvent('Astoria-Blips:client:initialData', function(states, location)
    SetAllBlips(states or {})
    MenuLocation = location
end)

RegisterNetEvent('Astoria-Blips:client:shopState', function(jobName, isOpen)
    CreateShopBlip(jobName, isOpen == true)
    if MenuOpen then
        SendNUIMessage({ action = 'state', isOpen = isOpen == true })
    end
end)

RegisterNetEvent('Astoria-Blips:client:openMenu', function(data)
    OpenMenu(data)
end)

RegisterNetEvent('Astoria-Blips:client:menuDenied', function()
    Notify(Lang.notify.menu_denied, 'error')
end)

RegisterNetEvent('Astoria-Blips:client:settingsSaved', function(settings)
    SendNUIMessage({ action = 'settingsSaved', settings = settings })
end)

RegisterNetEvent('Astoria-Blips:client:setMenuLocation', function(location)
    MenuLocation = location
end)

RegisterNUICallback('close', function(_, cb)
    CloseMenu()
    cb({ success = true })
end)

RegisterNUICallback('setShopState', function(data, cb)
    if type(data.isOpen) ~= 'boolean' then
        cb({ success = false })
        return
    end
    TriggerServerEvent('Astoria-Blips:server:setShopState', data.isOpen)
    cb({ success = true })
end)

RegisterNUICallback('saveSettings', function(data, cb)
    TriggerServerEvent('Astoria-Blips:server:saveSettings', data)
    cb({ success = true })
end)

RegisterCommand(Config.Commands.OpenMenu, function()
    TriggerServerEvent('Astoria-Blips:server:requestMenu')
end, false)

RegisterKeyMapping(Config.Commands.OpenMenu, 'Open shop management menu', 'keyboard', 'F7')

local function DrawWorldText(coords, text)
    local onScreen, screenX, screenY = World3dToScreen2d(coords.x, coords.y, coords.z)
    if not onScreen then return end
    SetTextScale(0.32, 0.32)
    SetTextFont(4)
    SetTextProportional(1)
    SetTextColour(255, 255, 255, 220)
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(screenX, screenY)
end

CreateThread(function()
    Wait(1500)
    TriggerServerEvent('Astoria-Blips:server:requestInitialData')

    while true do
        local sleep = 1000
        if MenuLocation then
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local target = vector3(MenuLocation.x, MenuLocation.y, MenuLocation.z)
            local distance = #(coords - target)

            if distance <= Config.ShopMenu.MarkerDistance then
                sleep = 0
                if Config.ShopMenu.DrawMarker then
                    DrawMarker(
                        Config.ShopMenu.MarkerType,
                        target.x, target.y, target.z + 0.12,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        Config.ShopMenu.MarkerScale.x,
                        Config.ShopMenu.MarkerScale.y,
                        Config.ShopMenu.MarkerScale.z,
                        Config.ShopMenu.MarkerColor.r,
                        Config.ShopMenu.MarkerColor.g,
                        Config.ShopMenu.MarkerColor.b,
                        Config.ShopMenu.MarkerColor.a,
                        false, true, 2, false, nil, nil, false
                    )
                end

                if distance <= Config.ShopMenu.Radius then
                    DrawWorldText(vector3(target.x, target.y, target.z + 0.35), Lang.ui.press_e)
                    if IsControlJustReleased(0, Config.ShopMenu.Control) and not MenuOpen then
                        TriggerServerEvent('Astoria-Blips:server:requestMenu')
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

CreateThread(function()
    while true do
        if MenuOpen and IsControlJustReleased(0, 200) then
            CloseMenu()
        end
        Wait(0)
    end
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    Wait(2000)
    TriggerServerEvent('Astoria-Blips:server:requestInitialData')
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    for _, blip in pairs(ShopBlips) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
end)

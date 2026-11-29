local ShopStates = {}
local ShopSettings = {}
local ShopMenuLocation = nil
local DatabaseReady = false
local Lang = Locales[Config.Locale] or Locales.en

local function Debug(message, ...)
    if not Config.Debug then return end
    print(('[Astoria-Blips] ' .. message):format(...))
end

local function Notify(source, key, ...)
    local message = Lang.notify[key] or key
    if select('#', ...) > 0 then message = message:format(...) end
    Bridge.NotifyPlayer(source, message, 'inform')
end

local function EnsureDatabase()
    local queries = {
        [[CREATE TABLE IF NOT EXISTS `astoria_shop_settings` (
            `shop_job` VARCHAR(64) NOT NULL,
            `birdy_username` VARCHAR(64) DEFAULT NULL,
            `open_message` TEXT DEFAULT NULL,
            `close_message` TEXT DEFAULT NULL,
            PRIMARY KEY (`shop_job`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
        [[CREATE TABLE IF NOT EXISTS `astoria_shop_menu_location` (
            `id` TINYINT UNSIGNED NOT NULL,
            `x` DOUBLE NOT NULL,
            `y` DOUBLE NOT NULL,
            `z` DOUBLE NOT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
        [[CREATE TABLE IF NOT EXISTS `astoria_shop_birdy` (
            `shop_job` VARCHAR(64) NOT NULL,
            `birdy_username` VARCHAR(64) DEFAULT NULL,
            `open_message` TEXT DEFAULT NULL,
            `close_message` TEXT DEFAULT NULL,
            PRIMARY KEY (`shop_job`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]]
    }

    for _, query in ipairs(queries) do
        local ok, err = pcall(MySQL.query.await, query)
        if not ok then
            print(('[Astoria-Blips] Database initialization failed: %s'):format(tostring(err)))
            return false
        end
    end
    local migrated, migrationError = pcall(function()
        MySQL.query.await([[
            INSERT IGNORE INTO `astoria_shop_settings` (`shop_job`, `birdy_username`, `open_message`, `close_message`)
            SELECT `shop_job`, `birdy_username`, `open_message`, `close_message` FROM `astoria_shop_birdy`
        ]])
    end)
    if not migrated then
        print(('[Astoria-Blips] Legacy settings migration skipped: %s'):format(tostring(migrationError)))
    end

    DatabaseReady = true
    return true
end

local function LoadPersistentData()
    if not EnsureDatabase() then return end
    local location = MySQL.single.await('SELECT `x`, `y`, `z` FROM `astoria_shop_menu_location` WHERE `id` = 1')
    if location then ShopMenuLocation = { x = location.x, y = location.y, z = location.z } end

    local rows = MySQL.query.await('SELECT `shop_job`, `birdy_username`, `open_message`, `close_message` FROM `astoria_shop_settings`') or {}
    for _, row in ipairs(rows) do
        if Config.Shops[row.shop_job] then
            ShopSettings[row.shop_job] = {
                birdyUsername = row.birdy_username or '',
                openMessage = row.open_message or '',
                closeMessage = row.close_message or ''
            }
        end
    end
end

local function GetSettings(jobName)
    if not ShopSettings[jobName] then
        ShopSettings[jobName] = { birdyUsername = '', openMessage = '', closeMessage = '' }
    end
    return ShopSettings[jobName]
end

local function SaveSettings(jobName, settings)
    if not DatabaseReady then return false end
    local ok, err = pcall(function()
        MySQL.insert.await([[
            INSERT INTO `astoria_shop_settings` (`shop_job`, `birdy_username`, `open_message`, `close_message`)
            VALUES (?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE `birdy_username` = VALUES(`birdy_username`),
                `open_message` = VALUES(`open_message`), `close_message` = VALUES(`close_message`)
        ]], { jobName, settings.birdyUsername, settings.openMessage, settings.closeMessage })
    end)
    if not ok then
        print(('[Astoria-Blips] Failed to save settings for %s: %s'):format(jobName, tostring(err)))
        return false
    end
    ShopSettings[jobName] = settings
    return true
end

local function GetCurrentShopJob(source, requireDuty)
    local job = Bridge.GetPlayerJob(source)
    if not job or not job.name or not Config.Shops[job.name] then
        Notify(source, 'not_registered')
        return nil
    end
    if requireDuty and not job.onduty then
        Notify(source, 'not_on_duty')
        return nil
    end
    return job
end

local function BroadcastShopState(jobName)
    TriggerClientEvent('Astoria-Blips:client:shopState', -1, jobName, ShopStates[jobName] == true)
end

local function CountOnDuty(jobName)
    local count = 0
    for _, playerId in ipairs(GetPlayers()) do
        local playerIdNumber = tonumber(playerId)
        local ok, job = pcall(Bridge.GetPlayerJob, playerIdNumber)
        if ok and job and job.name == jobName and job.onduty == true then
            count = count + 1
        end
    end
    return count
end

--- Posts a message to Birdy.
---@param jobName string
---@param postType 'open'|'close'
---@param source number
---@return boolean
local function PostBirdy(jobName, postType, source)
    if not Config.Birdy.Enabled then
        print('[Astoria-Blips] Birdy posting is disabled.')
        return false
    end

    local settings = GetSettings(jobName)
    local username = settings.birdyUsername
    local message = postType == 'open' and settings.openMessage or settings.closeMessage

    if not username or username == '' then
        print(('[Astoria-Blips] Birdy post skipped for %s: username is empty.'):format(jobName))
        return false
    end

    if not message or message == '' then
        print(('[Astoria-Blips] Birdy post skipped for %s: message is empty.'):format(jobName))
        return false
    end

    local resource = Config.Birdy.Resource

    if GetResourceState(resource) ~= 'started' then
        print(('[Astoria-Blips] Birdy post failed: %s is not started.'):format(resource))
        return false
    end

    local callOk, postSuccess, postId = pcall(function()
        return exports['lb-phone']:PostBirdy(
            username,
            message,
            nil,
            nil,
            nil,
            source
        )
    end)

    if not callOk then
        print(('[Astoria-Blips] Birdy export error for %s: %s'):format(
            jobName,
            tostring(postSuccess)
        ))
        return false
    end

    if postSuccess ~= true then
        print(('[Astoria-Blips] Birdy post was rejected for %s. Result: %s'):format(
            jobName,
            tostring(postSuccess)
        ))
        return false
    end

    print(('[Astoria-Blips] Birdy post succeeded for %s. Post ID: %s'):format(
        jobName,
        tostring(postId)
    ))

    return true
end

local function SetShopState(source, isOpen)
    local job = GetCurrentShopJob(source, true)
    if not job then return end

    local previous = ShopStates[job.name] == true
    ShopStates[job.name] = isOpen == true
    BroadcastShopState(job.name)

    if previous == ShopStates[job.name] then
        Notify(source, isOpen and 'already_open' or 'already_closed')
        return
    end

    Notify(source, isOpen and 'shop_opened' or 'shop_closed', Config.Shops[job.name].label)
    local ok, err = pcall(PostBirdy, job.name, isOpen and 'open' or 'close', source)
    if not ok then print(('[Astoria-Blips] Birdy integration error: %s'):format(tostring(err))) end
end

local function SendMenuData(source)
    local job = GetCurrentShopJob(source, true)
    if not job then
        TriggerClientEvent('Astoria-Blips:client:menuDenied', source)
        return
    end

    local settings = GetSettings(job.name)
    TriggerClientEvent('Astoria-Blips:client:openMenu', source, {
        jobName = job.name,
        label = Config.Shops[job.name].label,
        isOpen = ShopStates[job.name] == true,
        birdyUsername = settings.birdyUsername,
        openMessage = settings.openMessage,
        closeMessage = settings.closeMessage
    })
end

RegisterNetEvent('Astoria-Blips:server:requestMenu', function()
    SendMenuData(source)
end)

RegisterNetEvent('Astoria-Blips:server:setShopState', function(isOpen)
    if type(isOpen) ~= 'boolean' then return end
    SetShopState(source, isOpen)
end)

RegisterNetEvent('Astoria-Blips:server:saveSettings', function(data)
    local src = source
    local job = GetCurrentShopJob(src, true)
    if not job then return end
    if type(data) ~= 'table' then return end

    local username = tostring(data.birdyUsername or ''):gsub('^@', ''):gsub('[%c%s]', '')
    local openMessage = tostring(data.openMessage or '')
    local closeMessage = tostring(data.closeMessage or '')
    if #username > 64 or #openMessage > 4000 or #closeMessage > 4000 then
        Notify(src, 'settings_too_long')
        return
    end

    local settings = { birdyUsername = username, openMessage = openMessage, closeMessage = closeMessage }
    if not SaveSettings(job.name, settings) then
        Notify(src, 'settings_save_failed')
        return
    end
    Notify(src, 'settings_saved')
    TriggerClientEvent('Astoria-Blips:client:settingsSaved', src, settings)
end)

RegisterCommand(Config.Commands.OpenMenu, function(source)
    if source == 0 then return end
    SendMenuData(source)
end, false)

RegisterCommand(Config.Commands.OpenShop, function(source)
    if source == 0 then return end
    SetShopState(source, true)
end, false)

RegisterCommand(Config.Commands.CloseShop, function(source)
    if source == 0 then return end
    SetShopState(source, false)
end, false)

RegisterCommand(Config.Commands.SetMenu, function(source)
    if source == 0 then
        if not Config.ShopMenu.AllowConsole then return end
        print('[Astoria-Blips] Use /setshopmenu in-game to select a world position.')
        return
    end
    if not Bridge.IsAdmin(source) then
        Notify(source, 'no_permission')
        return
    end
    local ped = GetPlayerPed(source)
    if ped == 0 then return end
    local coords = GetEntityCoords(ped)
    local ok, err = pcall(function()
        MySQL.insert.await([[
            INSERT INTO `astoria_shop_menu_location` (`id`, `x`, `y`, `z`) VALUES (1, ?, ?, ?)
            ON DUPLICATE KEY UPDATE `x` = VALUES(`x`), `y` = VALUES(`y`), `z` = VALUES(`z`)
        ]], { coords.x, coords.y, coords.z })
    end)
    if not ok then
        print(('[Astoria-Blips] Failed to save menu location: %s'):format(tostring(err)))
        Notify(source, 'location_save_failed')
        return
    end
    ShopMenuLocation = { x = coords.x, y = coords.y, z = coords.z }
    TriggerClientEvent('Astoria-Blips:client:setMenuLocation', -1, ShopMenuLocation)
    Notify(source, 'location_saved')
end, false)

RegisterNetEvent('Astoria-Blips:server:requestInitialData', function()
    local src = source
    TriggerClientEvent('Astoria-Blips:client:initialData', src, ShopStates, ShopMenuLocation)
end)

local function CheckAutoClose(jobName)
    if not Config.AutoClose.Enabled or not ShopStates[jobName] then return end
    if CountOnDuty(jobName) > 0 then return end
    ShopStates[jobName] = false
    BroadcastShopState(jobName)
    print(('[Astoria-Blips] %s automatically closed because no employees are on duty.'):format(jobName))
end

AddEventHandler('playerDropped', function()
    local src = source
    SetTimeout(1000, function()
        for jobName in pairs(Config.Shops) do CheckAutoClose(jobName) end
    end)
end)

AddEventHandler('QBCore:Server:OnJobUpdate', function(src)
    if not src then return end
    SetTimeout(250, function()
        for jobName in pairs(Config.Shops) do CheckAutoClose(jobName) end
    end)
end)

AddEventHandler('QBCore:Server:OnPlayerLoaded', function()
    local src = source
    if src and src > 0 then
        SetTimeout(1000, function()
            for jobName in pairs(Config.Shops) do CheckAutoClose(jobName) end
        end)
    end
end)

CreateThread(function()
    for jobName in pairs(Config.Shops) do ShopStates[jobName] = false end
    LoadPersistentData()

    while not DatabaseReady do Wait(1000) end
    Wait(1000)
    for _, playerId in ipairs(GetPlayers()) do
        TriggerClientEvent('Astoria-Blips:client:initialData', tonumber(playerId), ShopStates, ShopMenuLocation)
    end

    while true do
        Wait(Config.AutoClose.CheckInterval)
        if Config.AutoClose.Enabled then
            for jobName in pairs(Config.Shops) do CheckAutoClose(jobName) end
        end
    end
end)

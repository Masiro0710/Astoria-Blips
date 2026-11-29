Bridge = {}

local resourceName = GetCurrentResourceName()
local validFrameworks = { auto_detect = true, qbcore = true, qbox = true, esx = true }
local validNotifies = { auto_detect = true, qbcore = true, ox_lib = true, esx = true, okokNotify = true }

if not validFrameworks[Config.Framework] then error(('[%s] Invalid framework: %s'):format(resourceName, tostring(Config.Framework))) end
if not validNotifies[Config.Notify] then error(('[%s] Invalid notify: %s'):format(resourceName, tostring(Config.Notify))) end

if Config.Framework == 'auto_detect' then
    if GetResourceState('qbx_core') == 'started' then
        Bridge.Framework = 'qbox'
    elseif GetResourceState('qb-core') == 'started' then
        Bridge.Framework = 'qbcore'
    elseif GetResourceState('es_extended') == 'started' then
        Bridge.Framework = 'esx'
    else
        error(('[%s] No supported framework is running.'):format(resourceName))
    end
else
    Bridge.Framework = Config.Framework
end

if Bridge.Framework == 'qbcore' or Bridge.Framework == 'qbox' then
    local coreResource = Bridge.Framework == 'qbox' and 'qbx_core' or 'qb-core'
    if GetResourceState(coreResource) ~= 'started' then error(('[%s] %s is not started.'):format(resourceName, coreResource)) end
    if Bridge.Framework == 'qbox' then
        Bridge.Core = exports['qb-core']:GetCoreObject()
    else
        Bridge.Core = exports['qb-core']:GetCoreObject()
    end
elseif Bridge.Framework == 'esx' then
    if GetResourceState('es_extended') ~= 'started' then error(('[%s] es_extended is not started.'):format(resourceName)) end
    Bridge.Core = exports.es_extended:getSharedObject()
end

if Config.Notify == 'auto_detect' then
    if GetResourceState('ox_lib') == 'started' then
        Bridge.Notify = 'ox_lib'
    elseif GetResourceState('okokNotify') == 'started' then
        Bridge.Notify = 'okokNotify'
    elseif Bridge.Framework == 'esx' then
        Bridge.Notify = 'esx'
    else
        Bridge.Notify = 'qbcore'
    end
else
    Bridge.Notify = Config.Notify
end

function Bridge.GetPlayerJob(source)
    if Bridge.Framework == 'qbcore' or Bridge.Framework == 'qbox' then
        local player = Bridge.Core.Functions.GetPlayer(source)
        local job = player and player.PlayerData and player.PlayerData.job
        if not job then return nil end
        return { name = job.name, onduty = job.onduty == true }
    end

    local xPlayer = Bridge.Core.GetPlayerFromId(source)
    if not xPlayer or not xPlayer.job then return nil end
    return { name = xPlayer.job.name, onduty = true }
end

function Bridge.GetPlayer(source)
    if Bridge.Framework == 'qbcore' or Bridge.Framework == 'qbox' then
        return Bridge.Core.Functions.GetPlayer(source)
    end
    return Bridge.Core.GetPlayerFromId(source)
end

function Bridge.NotifyPlayer(source, message, notifyType)
    if Bridge.Notify == 'ox_lib' then
        TriggerClientEvent('ox_lib:notify', source, { title = resourceName, description = message, type = notifyType or 'inform' })
    elseif Bridge.Notify == 'okokNotify' then
        TriggerClientEvent('okokNotify:Alert', source, resourceName, message, 5000, notifyType or 'info')
    elseif Bridge.Notify == 'esx' then
        TriggerClientEvent('esx:showNotification', source, message)
    else
        TriggerClientEvent('QBCore:Notify', source, message, notifyType or 'primary')
    end
end

function Bridge.IsAdmin(source)
    if source == 0 then return Config.ShopMenu.AllowConsole end
    if IsPlayerAceAllowed(source, Config.ShopMenu.SetCommandAce) then return true end
    if not Config.ShopMenu.AllowQBCoreAdmin then return false end
    if Bridge.Framework == 'qbcore' or Bridge.Framework == 'qbox' then
        return Bridge.Core.Functions.HasPermission(source, 'admin') or Bridge.Core.Functions.HasPermission(source, 'god')
    end
    return false
end

print(('[%s] v%s | Framework: %s | Notify: %s | Locale: %s'):format(
    resourceName,
    GetResourceMetadata(resourceName, 'version', 0) or '2.0.0',
    Bridge.Framework,
    Bridge.Notify,
    Config.Locale
))

local ShopStates = {}

local Lang = Bridge.GetLocale()

CreateThread(function()
    for jobName in pairs(Config.Shops) do
        ShopStates[jobName] = false
    end
end)

local function GetOnDutyCount(jobName)
    local count = 0

    for _, playerId in pairs(GetPlayers()) do
        local src = tonumber(playerId)
        local job = Bridge.GetPlayerJob(src)

        if job
            and job.name == jobName
            and job.onduty then
            count = count + 1
        end
    end

    return count
end

local function CloseShopIfEmpty(jobName)
    if not Config.Shops[jobName] then
        return
    end

    if not ShopStates[jobName] then
        return
    end

    local onDutyCount = GetOnDutyCount(jobName)

    if onDutyCount <= 0 then
        ShopStates[jobName] = false

        TriggerClientEvent(
            'Astoria-Blips:client:updateShop',
            -1,
            jobName,
            false
        )

        print(
            ('[Astoria-Blips] %s automatically changed to preparing because no players are on duty.')
            :format(jobName)
        )
    end
end

RegisterNetEvent('Astoria-Blips:server:requestStates', function()
    TriggerClientEvent(
        'Astoria-Blips:client:updateAll',
        source,
        ShopStates
    )
end)


local function NotifyShop(source, message, notifyType)
    pcall(function()
        Bridge.SendNotify(source, message, notifyType)
    end)
end

local function GetShopJob(source)
    local success, job = pcall(function()
        return Bridge.GetPlayerJob(source)
    end)

    if not success or not job or not job.name then
        return nil
    end

    if not Config.Shops[job.name] then
        return nil
    end

    return job
end

local function ValidateShopCommand(source)
    local job = GetShopJob(source)

    if not job then
        NotifyShop(source, Lang.notify.not_registered, 'error')
        return nil
    end

    if not job.onduty then
        NotifyShop(source, Lang.notify.not_on_duty, 'error')
        return nil
    end

    return job
end

local function SaveShopSocialSettings(jobName, column, value)
    local allowedColumns = {
        birdy_username = true,
        open_message = true,
        close_message = true
    }

    if not allowedColumns[column] then
        return false
    end

    local success = pcall(function()
        MySQL.update.await(
            ('INSERT INTO astoria_shop_birdy (shop_job, %s) VALUES (?, ?) ON DUPLICATE KEY UPDATE %s = VALUES(%s)')
                :format(column, column, column),
            { jobName, value }
        )
    end)

    return success
end

local function GetShopSocialSettings(jobName)
    local success, result = pcall(function()
        return MySQL.single.await(
            'SELECT birdy_username, open_message, close_message FROM astoria_shop_birdy WHERE shop_job = ?',
            { jobName }
        )
    end)

    if not success then
        return nil
    end

    return result
end

local function PostShopBirdy(jobName, messageType, source)
    local success, settings = pcall(GetShopSocialSettings, jobName)

    if not success or not settings then
        return false
    end

    local username = settings.birdy_username
    local message

    if messageType == 'open' then
        message = settings.open_message
    elseif messageType == 'close' then
        message = settings.close_message
    end

    if type(username) ~= 'string' or username == ''
        or type(message) ~= 'string' or message == '' then
        return false
    end

    if GetResourceState('lb-phone') ~= 'started' then
        return false
    end

    local postSuccess, result = pcall(function()
        return exports['lb-phone']:PostBirdy(
            username,
            message,
            nil,
            nil,
            nil,
            source
        )
    end)

    return postSuccess and result ~= false
end

RegisterCommand('shopbirdy', function(source, args)
    if source == 0 then
        return
    end

    local job = ValidateShopCommand(source)
    if not job then
        return
    end

    local username = args[1]

    if not username or username == '' then
        NotifyShop(source, Lang.notify.birdy_usage, 'error')
        return
    end

    username = username:gsub('^@', '')

    if not SaveShopSocialSettings(job.name, 'birdy_username', username) then
        NotifyShop(source, Lang.notify.birdy_save_failed, 'error')
        return
    end

    NotifyShop(source, Lang.notify.birdy_saved, 'success')
end, false)

local function RegisterShopMessageCommand(commandName, column)
    RegisterCommand(commandName, function(source, args)
        if source == 0 then
            return
        end

        local job = ValidateShopCommand(source)
        if not job then
            return
        end

        local message = table.concat(args, ' ')

        if message == '' then
            NotifyShop(source, Lang.notify.message_usage, 'error')
            return
        end

        if not SaveShopSocialSettings(job.name, column, message) then
            NotifyShop(source, Lang.notify.message_save_failed, 'error')
            return
        end

        NotifyShop(source, Lang.notify.message_saved, 'success')
    end, false)
end

RegisterShopMessageCommand('openmessage', 'open_message')
RegisterShopMessageCommand('closemessage', 'close_message')

RegisterCommand('openshop', function(source)
    local job = Bridge.GetPlayerJob(source)
    if not job then return end

    if not job.onduty then
        Bridge.SendNotify(source, Lang.notify.not_on_duty, 'error')
        return
    end

    if not Config.Shops[job.name] then
        Bridge.SendNotify(source, Lang.notify.not_registered, 'error')
        return
    end

    ShopStates[job.name] = true

    TriggerClientEvent(
        'Astoria-Blips:client:updateShop',
        -1,
        job.name,
        true
    )

    Bridge.SendNotify(
        source,
        Config.Shops[job.name].label .. Lang.notify.opened,
        'success'
    )

    pcall(PostShopBirdy, job.name, 'open', source)
end, false)

RegisterCommand('closeshop', function(source)
    local job = Bridge.GetPlayerJob(source)
    if not job then return end

    if not job.onduty then
        Bridge.SendNotify(source, Lang.notify.not_on_duty, 'error')
        return
    end

    if not Config.Shops[job.name] then
        Bridge.SendNotify(source, Lang.notify.not_registered, 'error')
        return
    end

    ShopStates[job.name] = false

    TriggerClientEvent(
        'Astoria-Blips:client:updateShop',
        -1,
        job.name,
        false
    )

    Bridge.SendNotify(
        source,
        Config.Shops[job.name].label .. Lang.notify.closed,
        'success'
    )

    pcall(PostShopBirdy, job.name, 'close', source)
end, false)

CreateThread(function()
    while true do
        Wait(5000)

        for jobName, isOpen in pairs(ShopStates) do
            if isOpen then
                CloseShopIfEmpty(jobName)
            end
        end
    end
end)

AddEventHandler('playerDropped', function()

end)

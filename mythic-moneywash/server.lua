local machines = {}
local nextId = 1
local saveFile = 'moneywash_machines.json'

local function SaveMachines()
    SaveResourceFile(GetCurrentResourceName(), saveFile, json.encode(machines), -1)
end

local function LoadMachines()
    local data = LoadResourceFile(GetCurrentResourceName(), saveFile)
    if data then
        machines = json.decode(data) or {}
        for id, _ in pairs(machines) do
            if id >= nextId then
                nextId = id + 1
            end
        end
    end
end

AddEventHandler('MoneyWash:Shared:DependencyUpdate', RetrieveComponents)
function RetrieveComponents()
    Fetch = exports['mythic-base']:FetchComponent('Fetch')
    Callbacks = exports['mythic-base']:FetchComponent('Callbacks')
    Inventory = exports['mythic-base']:FetchComponent('Inventory')
    Execute = exports['mythic-base']:FetchComponent('Execute')
    Wallet = exports['mythic-base']:FetchComponent('Wallet')
end

AddEventHandler('Core:Shared:Ready', function()
    exports['mythic-base']:RequestDependencies('MoneyWash', {
        'Fetch',
        'Callbacks',
        'Inventory',
        'Execute',
        'Wallet',
    }, function(error)
        if #error > 0 then return end
        RetrieveComponents()
        LoadMachines()
        
        Callbacks:RegisterServerCallback('moneywash:getMySID', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    cb(char:GetData('SID'))
                else
                    cb(0)
                end
            else
                cb(0)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:giveMachine', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    if Inventory:AddItem(char:GetData('SID'), 'laundry_machine', 1, {}, 1) then
                        cb(true)
                    else
                        cb(false)
                    end
                else
                    cb(false)
                end
            else
                cb(false)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:placeMachine', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    local id = nextId
                    nextId = nextId + 1
                    machines[id] = {id = id, x = data.x, y = data.y, z = data.z, heading = data.heading, owner = char:GetData('SID')}
                    SaveMachines()
                    TriggerClientEvent('moneywash:spawnMachine', -1, machines[id])
                    cb(id)
                else
                    cb(false)
                end
            else
                cb(false)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:loadMachines', function(source, data, cb)
            local result = {}
            for _, machine in pairs(machines) do
                table.insert(result, machine)
            end
            cb(result)
        end)
        
        Callbacks:RegisterServerCallback('moneywash:getMoneyRolls', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    local count = Inventory.Items:GetCount(char:GetData('SID'), 1, 'moneyroll') or 0
                    cb(count)
                else
                    cb(0)
                end
            else
                cb(0)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:startWash', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    local amount = tonumber(data.amount)
                    if amount and amount > 0 then
                        local removed = Inventory.Items:Remove(char:GetData('SID'), 1, 'moneyroll', amount)
                        if removed then
                            Player(source).state.washingMoney = amount
                            cb(true)
                        else
                            cb(false)
                        end
                    else
                        cb(false)
                    end
                else
                    cb(false)
                end
            else
                cb(false)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:finishWash', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    local amount = Player(source).state.washingMoney
                    if amount then
                        local cleanMoney = amount * 10
                        Wallet:Modify(source, cleanMoney)
                        Player(source).state.washingMoney = nil
                        cb(true)
                    else
                        cb(false)
                    end
                else
                    cb(false)
                end
            else
                cb(false)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:pickupMachine', function(source, data, cb)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char then
                    local machine = machines[data.id]
                    if machine and machine.owner == char:GetData('SID') then
                        machines[data.id] = nil
                        SaveMachines()
                        TriggerClientEvent('moneywash:removeMachine', -1, data.id)
                        cb(true)
                    else
                        cb(false)
                    end
                else
                    cb(false)
                end
            else
                cb(false)
            end
        end)
        
        Callbacks:RegisterServerCallback('moneywash:getMachineOwner', function(source, data, cb)
            local machine = machines[data.id]
            cb(machine and machine.owner or 0)
        end)
        
        Inventory.Items:RegisterUse('laundry_machine', 'MoneyWash', function(source, item)
            local plyr = Fetch:Source(source)
            if plyr then
                local char = plyr:GetData('Character')
                if char and Inventory.Items:Remove(char:GetData('SID'), 1, 'laundry_machine', 1) then
                    TriggerClientEvent('moneywash:useMachine', source)
                end
            end
        end)
    end)
end)

local lockpickLocation = vector3(694.7139, -2685.6833, 6.0814)
local placingMachine = false
local spawnedObjects = {}

AddEventHandler('Targeting:Shared:DependencyUpdate', RetrieveComponents)
function RetrieveComponents()
    Callbacks = exports['mythic-base']:FetchComponent('Callbacks')
    Notification = exports['mythic-base']:FetchComponent('Notification')
    Minigame = exports['mythic-base']:FetchComponent('Minigame')
    Targeting = exports['mythic-base']:FetchComponent('Targeting')
    Input = exports['mythic-base']:FetchComponent('Input')
end

AddEventHandler('Core:Shared:Ready', function()
    exports['mythic-base']:RequestDependencies('MoneyWash', {
        'Callbacks',
        'Notification',
        'Minigame',
        'Targeting',
        'Input',
    }, function(error)
        if #error > 0 then return end
        RetrieveComponents()
        
        Targeting.Zones:AddCircle('moneywash_lockpick', 'lock', lockpickLocation, 1.5, {}, {
            {
                icon = 'lock',
                text = 'Lockpick',
                event = 'moneywash:lockpick',
            }
        }, 2.0, true)
        Targeting.Zones:Refresh()
        
        Callbacks:ServerCallback('moneywash:loadMachines', {}, function(machines)
            for _, machine in ipairs(machines) do
                SpawnMachine(machine)
            end
        end)
    end)
end)

AddEventHandler('moneywash:lockpick', function()
    Minigame.Play:RoundSkillbar(3.0, 3, {
        onSuccess = function()
            ClearPedTasks(PlayerPedId())
            Callbacks:ServerCallback('moneywash:giveMachine', {}, function(given)
                if given then
                    Notification:Success('Lockpick successful! Check your inventory.')
                else
                    Notification:Error('Inventory full')
                end
            end)
        end,
        onFail = function()
            ClearPedTasks(PlayerPedId())
            Notification:Error('Lockpick failed!')
        end
    }, {}, {})
end)

RegisterNetEvent('moneywash:useMachine', function()
    placingMachine = true
    local model = GetHashKey('v_ret_fh_dryer')
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(0) end
    
    local obj = CreateObject(model, 0, 0, 0, false, false, false)
    SetEntityAlpha(obj, 150, false)
    SetEntityCollision(obj, false, false)
    
    local heading = 0.0
    
    CreateThread(function()
        while placingMachine do
            Wait(0)
            local hit, coords, entity, normal = RayCastGamePlayCamera(20.0)
            if hit then
                SetEntityCoords(obj, coords.x, coords.y, coords.z + 0.5)
                SetEntityHeading(obj, heading)
                
                DrawText3D(coords.x, coords.y, coords.z + 1.0, '[~g~Right Click~w~] Place | [~r~Q~w~] Left | [~b~E~w~] Right')
                
                if IsControlJustPressed(0, 25) then
                    Callbacks:ServerCallback('moneywash:placeMachine', {
                        x = coords.x,
                        y = coords.y,
                        z = coords.z,
                        heading = heading
                    }, function(id)
                        if id then
                            Notification:Success('Machine placed!')
                        else
                            Notification:Error('Failed to place machine')
                        end
                    end)
                    placingMachine = false
                end
                
                if IsControlJustPressed(0, 44) then
                    heading = heading - 10.0
                    if heading < 0.0 then heading = 360.0 end
                end
                
                if IsControlJustPressed(0, 38) then
                    heading = heading + 10.0
                    if heading > 360.0 then heading = 0.0 end
                end
            end
        end
        DeleteObject(obj)
    end)
end)

function DrawText3D(x, y, z, text)
    local onScreen, _x, _y = World3dToScreen2d(x, y, z)
    if onScreen then
        SetTextScale(0.35, 0.35)
        SetTextFont(4)
        SetTextProportional(1)
        SetTextColour(255, 255, 255, 215)
        SetTextEntry('STRING')
        SetTextCentre(1)
        AddTextComponentString(text)
        DrawText(_x, _y)
    end
end

RegisterNetEvent('moneywash:spawnMachine', function(machine)
    SpawnMachine(machine)
end)

RegisterNetEvent('moneywash:updateMachineZones', function()
    Callbacks:ServerCallback('moneywash:getMySID', {}, function(mySID)
        for id, obj in pairs(spawnedObjects) do
            Callbacks:ServerCallback('moneywash:getMachineOwner', {id = id}, function(owner)
                Targeting.Zones:RemoveZone('moneywash_wash_' .. id)
                
                local machine = {id = id, owner = owner}
                local coords = GetEntityCoords(obj)
                
                local options = {
                    {
                        icon = 'money-bill-wave',
                        text = 'Wash Money',
                        event = 'moneywash:washMoney',
                        data = { id = id }
                    }
                }
                
                if mySID == owner then
                    table.insert(options, {
                        icon = 'hand',
                        text = 'Pickup Machine',
                        event = 'moneywash:pickupMachine',
                        data = { id = id }
                    })
                end
                
                Targeting.Zones:AddCircle('moneywash_wash_' .. id, 'money-bill-wave', vector3(coords.x, coords.y, coords.z), 1.5, {}, options, 2.0, true)
                Targeting.Zones:Refresh()
            end)
        end
    end)
end)

RegisterNetEvent('moneywash:removeMachine', function(id)
    if spawnedObjects[id] then
        DeleteObject(spawnedObjects[id])
        spawnedObjects[id] = nil
    end
    Targeting.Zones:RemoveZone('moneywash_wash_' .. id)
    Targeting.Zones:Refresh()
end)

function SpawnMachine(machine)
    local model = GetHashKey('v_ret_fh_dryer')
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(0) end
    
    local obj = CreateObject(model, machine.x, machine.y, machine.z, false, true, false)
    SetEntityHeading(obj, machine.heading)
    FreezeEntityPosition(obj, true)
    spawnedObjects[machine.id] = obj
    
    Callbacks:ServerCallback('moneywash:getMySID', {}, function(mySID)
        local options = {
            {
                icon = 'money-bill-wave',
                text = 'Wash Money',
                event = 'moneywash:washMoney',
                data = { id = machine.id }
            }
        }
        
        Targeting.Zones:AddCircle('moneywash_wash_' .. machine.id, 'money-bill-wave', vector3(machine.x, machine.y, machine.z), 1.5, {}, options, 2.0, true)
        Targeting.Zones:Refresh()
    end)
end

AddEventHandler('moneywash:washMoney', function(data)
    Callbacks:ServerCallback('moneywash:getMoneyRolls', {}, function(count)
        if count > 0 then
            Input:Show('Wash Money', 'Amount', {
                {
                    id = 'amount',
                    type = 'number',
                    options = {
                        inputProps = {
                            placeholder = 'Enter amount (max ' .. count .. ')',
                            min = 1,
                            max = count
                        }
                    }
                }
            }, 'moneywash:startWashWithAmount', {})
        else
            Notification:Error('No money rolls to wash')
        end
    end)
end)

AddEventHandler('moneywash:startWashWithAmount', function(values)
    local amount = tonumber(values.amount)
    if amount and amount > 0 then
        Callbacks:ServerCallback('moneywash:startWash', {amount = amount}, function(started)
            if started then
                local washTime = math.random(20000, 30000)
                exports['mythic-base']:FetchComponent('Progress'):Progress({
                    name = 'washing_money',
                    duration = washTime,
                    label = 'Washing Money',
                    useWhileDead = false,
                    canCancel = false,
                    controlDisables = {
                        disableMovement = true,
                        disableCarMovement = true,
                        disableMouse = false,
                        disableCombat = true,
                    },
                    animation = {
                        animDict = 'mini@repair',
                        anim = 'fixing_a_ped',
                        flags = 49,
                    },
                }, function(cancelled)
                    if not cancelled then
                        Callbacks:ServerCallback('moneywash:finishWash', {}, function(success)
                            if success then
                                Notification:Success('Money washed successfully!')
                            end
                        end)
                    end
                end)
            else
                Notification:Error('Failed to start washing')
            end
        end)
    end
end)

function RayCastGamePlayCamera(distance)
    local cameraRotation = GetGameplayCamRot()
    local cameraCoord = GetGameplayCamCoord()
    local direction = RotationToDirection(cameraRotation)
    local destination = {
        x = cameraCoord.x + direction.x * distance,
        y = cameraCoord.y + direction.y * distance,
        z = cameraCoord.z + direction.z * distance
    }
    local a, b, c, d, e = GetShapeTestResult(StartShapeTestRay(cameraCoord.x, cameraCoord.y, cameraCoord.z, destination.x, destination.y, destination.z, -1, PlayerPedId(), 0))
    return b, c, e, d
end

function RotationToDirection(rotation)
    local adjustedRotation = {
        x = (math.pi / 180) * rotation.x,
        y = (math.pi / 180) * rotation.y,
        z = (math.pi / 180) * rotation.z
    }
    local direction = {
        x = -math.sin(adjustedRotation.z) * math.abs(math.cos(adjustedRotation.x)),
        y = math.cos(adjustedRotation.z) * math.abs(math.cos(adjustedRotation.x)),
        z = math.sin(adjustedRotation.x)
    }
    return direction
end

-- AutoTelescopeSensor.lua
-- Smart Auto-Length Telescoping & Smooth Hydraulic Gooseneck Leveling Specialization for Lizard SLT 16G-X
-- 1. Senses the dimensions of any attached header, forage header, or 3-point implement
--    and smoothly extends/retracts the 2-component telescoping trailer frame (0.0m -> +5.0m)
--    in one fluid motion synced with the X-key fold/swing sequence.
-- 2. Continuously auto-levels the dual-hinge gooseneck coupler at full framerate using
--    a smooth tailgate-clearance curve and critically-damped hydraulic easing.

AutoTelescopeSensor = {}
AutoTelescopeSensor.MOD_NAME = g_currentModName or "FS25_Lizard_SLT16S"

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function smoothstep(edge0, edge1, x)
    local t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
end

local function isHitchSensorVehicle(vehicle, trailer)
    if vehicle == trailer or vehicle.rootNode == nil
        or vehicle.spec_motorized == nil or vehicle.spec_drivable == nil
        or vehicle.spec_attacherJoints == nil
        or vehicle.spec_attacherJoints.attacherJoints == nil then
        return false
    end
    for _, joint in ipairs(vehicle.spec_attacherJoints.attacherJoints) do
        if joint.jointTransform ~= nil and (joint.jointType == AttacherJoints.JOINTTYPE_SEMITRAILER
            or joint.jointType == AttacherJoints.JOINTTYPE_SEMITRAILERCAR) then
            return true
        end
    end
    return false
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

function AutoTelescopeSensor.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Foldable, specializations)
       and SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
       and SpecializationUtil.hasSpecialization(AttacherJoints, specializations)
end

function AutoTelescopeSensor.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("AutoTelescopeSensor")
    schema:register(XMLValueType.STRING, "vehicle.autoTelescopeSensor#animationName", "Telescoping animation name", "telescopeFrame")
    schema:register(XMLValueType.FLOAT,  "vehicle.autoTelescopeSensor#baseBedLength", "Retracted forward clearance from lift pivot to bulkhead (m)", 5.97)
    schema:register(XMLValueType.FLOAT,  "vehicle.autoTelescopeSensor#maxExtension", "Maximum telescoping extension in meters", 5.0)
    schema:register(XMLValueType.FLOAT,  "vehicle.autoTelescopeSensor#clearanceMargin", "Extra clearance margin in meters", 0.5)
    schema:register(XMLValueType.FLOAT,  "vehicle.autoTelescopeSensor#swingStartFoldTime", "Fold time where swing & telescope starts", 0.60)
    schema:register(XMLValueType.FLOAT,  "vehicle.autoTelescopeSensor#swingEndFoldTime", "Fold time where swing & telescope are complete (hood segment below it)", 0.0)
    schema:register(XMLValueType.FLOAT,  "vehicle.autoTelescopeSensor#smoothSpeed", "Smoothing speed (normalized units/sec)", 0.35)
    schema:setXMLSpecializationType()

    local saveSchema = Vehicle.xmlSchemaSavegame
    local saveKey = "vehicles.vehicle(?)." .. AutoTelescopeSensor.MOD_NAME .. ".autoTelescopeSensor"
    saveSchema:register(XMLValueType.FLOAT, saveKey .. "#targetExtension", "Saved target extension in meters")
    saveSchema:register(XMLValueType.FLOAT, saveKey .. "#currentNorm", "Saved normalized animation time")
    saveSchema:register(XMLValueType.FLOAT, saveKey .. "#hitchTargetNorm", "Saved gooseneck elbow target norm")
    saveSchema:register(XMLValueType.FLOAT, saveKey .. "#hitchCurrentNorm", "Saved gooseneck elbow current norm")
end

function AutoTelescopeSensor.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onPostLoad", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onPostAttach", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onPostDetach", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onPostAttachImplement", AutoTelescopeSensor)
    SpecializationUtil.registerEventListener(vehicleType, "onPostDetachImplement", AutoTelescopeSensor)
end

function AutoTelescopeSensor:onLoad(savegame)
    self.spec_autoTelescopeSensor = {}
    local spec = self.spec_autoTelescopeSensor

    local key = "vehicle.autoTelescopeSensor"
    spec.animationName      = self.xmlFile:getValue(key .. "#animationName", "telescopeFrame")
    spec.baseBedLength      = self.xmlFile:getValue(key .. "#baseBedLength", 5.97)
    spec.maxExtension       = self.xmlFile:getValue(key .. "#maxExtension", 5.0)
    spec.clearanceMargin    = self.xmlFile:getValue(key .. "#clearanceMargin", 0.5)
    spec.swingStartFoldTime = self.xmlFile:getValue(key .. "#swingStartFoldTime", 0.60)
    spec.swingEndFoldTime   = self.xmlFile:getValue(key .. "#swingEndFoldTime", 0.0)
    spec.smoothSpeed        = self.xmlFile:getValue(key .. "#smoothSpeed", 0.35)

    spec.detectedSpan       = 0.0
    spec.targetExtension    = 0.0
    spec.currentNorm        = 0.0
    spec.sensorStatusText   = "IDLE (Compact)"

    -- Automatic gooseneck elbow height-leveling & tailgate-clearance state (critically-damped hydraulic motion)
    spec.hitchAnimName      = "gooseneckAutoLevel"
    spec.hitchTargetNorm    = 0.5
    spec.hitchCurrentNorm   = 0.5
    spec.hitchVelocity      = 0.0
    spec.hitchStatusText    = "LEVEL"
    spec.couplerNode        = self.xmlFile:getValue("vehicle.attachable.inputAttacherJointConfigurations.inputAttacherJointConfiguration(0).inputAttacherJoint(0)#node", nil, self.components, self.i3dMappings)
    spec.hookLeftNode       = I3DUtil.indexToObject(self.components, "implementHookLeft", self.i3dMappings)
    spec.hookRightNode      = I3DUtil.indexToObject(self.components, "implementHookRight", self.i3dMappings)
    spec.defaultHookHalfW   = 0.435

    -- Full-framerate proximity waker: keeps parked trailer awake every frame while an entered truck is within 10m
    -- or while the gooseneck is still smoothly settling to its target angle (eliminates 5-FPS stepping!)
    if g_currentMission ~= nil and g_currentMission.addUpdateable ~= nil then
        local vehicle = self
        spec.proximityUpdater = {
            update = function(updater, dt)
                if vehicle.isDeleted or spec.couplerNode == nil then
                    return
                end
                if vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() ~= nil then
                    AutoTelescopeSensor.lockAttachedHitch(vehicle)
                    return
                end
                -- Only an unhitched neck is allowed to settle or seek a vehicle.
                if math.abs(spec.hitchTargetNorm - spec.hitchCurrentNorm) > 0.0002 or math.abs(spec.hitchVelocity) > 0.0005 then
                    vehicle:raiseActive()
                    return
                end
                local vs = g_currentMission.vehicleSystem
                if vs == nil or vs.vehicles == nil then
                    return
                end
                local cx, _, cz = getWorldTranslation(spec.couplerNode)
                for _, veh in ipairs(vs.vehicles) do
                    if isHitchSensorVehicle(veh, vehicle) and veh.getIsEntered ~= nil and veh:getIsEntered() then
                        local vx, _, vz = getWorldTranslation(veh.rootNode)
                        local dx, dz = vx - cx, vz - cz
                        if (dx * dx + dz * dz) < 100.0 then -- within 10m of coupler
                            vehicle:raiseActive()
                            return
                        end
                    end
                end
            end
        }
        g_currentMission:addUpdateable(spec.proximityUpdater)
    end
end

function AutoTelescopeSensor:onDelete()
    local spec = self.spec_autoTelescopeSensor
    if spec ~= nil and spec.proximityUpdater ~= nil and g_currentMission ~= nil and g_currentMission.removeUpdateable ~= nil then
        g_currentMission:removeUpdateable(spec.proximityUpdater)
        spec.proximityUpdater = nil
    end
end

function AutoTelescopeSensor:onPostLoad(savegame)
    local spec = self.spec_autoTelescopeSensor
    if savegame ~= nil and not savegame.resetVehicles then
        local key = savegame.key .. "." .. AutoTelescopeSensor.MOD_NAME .. ".autoTelescopeSensor"
        spec.targetExtension  = savegame.xmlFile:getValue(key .. "#targetExtension", 0.0)
        spec.currentNorm      = savegame.xmlFile:getValue(key .. "#currentNorm", 0.0)
        spec.hitchTargetNorm  = savegame.xmlFile:getValue(key .. "#hitchTargetNorm", 0.5)
        spec.hitchCurrentNorm = savegame.xmlFile:getValue(key .. "#hitchCurrentNorm", 0.5)
        if self:getAnimationExists(spec.animationName) then
            self:setAnimationTime(spec.animationName, spec.currentNorm, true)
        end
    end
    spec.hitchVelocity = 0.0
    if self.getAttacherVehicle ~= nil and self:getAttacherVehicle() ~= nil then
        AutoTelescopeSensor.lockAttachedHitch(self)
    end
    if self:getAnimationExists(spec.hitchAnimName) then
        self:setAnimationTime(spec.hitchAnimName, spec.hitchCurrentNorm, true)
    end
end

function AutoTelescopeSensor:saveToXMLFile(xmlFile, key, usedModNames)
    local spec = self.spec_autoTelescopeSensor
    xmlFile:setValue(key .. "#targetExtension", spec.targetExtension)
    xmlFile:setValue(key .. "#currentNorm", spec.currentNorm)
    xmlFile:setValue(key .. "#hitchTargetNorm", spec.hitchTargetNorm)
    xmlFile:setValue(key .. "#hitchCurrentNorm", spec.hitchCurrentNorm)
end

function AutoTelescopeSensor:onReadStream(streamId, connection)
    local spec = self.spec_autoTelescopeSensor
    spec.targetExtension  = streamReadFloat32(streamId)
    spec.currentNorm      = streamReadFloat32(streamId)
    spec.hitchTargetNorm  = streamReadFloat32(streamId)
    spec.hitchCurrentNorm = streamReadFloat32(streamId)
    spec.hitchVelocity    = 0.0
    if self.getAttacherVehicle ~= nil and self:getAttacherVehicle() ~= nil then
        AutoTelescopeSensor.lockAttachedHitch(self)
    end
    if self:getAnimationExists(spec.animationName) then
        self:setAnimationTime(spec.animationName, spec.currentNorm, true)
    end
    if self:getAnimationExists(spec.hitchAnimName) then
        self:setAnimationTime(spec.hitchAnimName, spec.hitchCurrentNorm, true)
    end
end

function AutoTelescopeSensor:onWriteStream(streamId, connection)
    local spec = self.spec_autoTelescopeSensor
    streamWriteFloat32(streamId, spec.targetExtension)
    streamWriteFloat32(streamId, spec.currentNorm)
    streamWriteFloat32(streamId, spec.hitchTargetNorm)
    streamWriteFloat32(streamId, spec.hitchCurrentNorm)
end

function AutoTelescopeSensor:computeHitchNormForHeight(hitchHeight)
    -- Neutral coupler height = 1.25m (0 deg), nose arm = 1.18m, pivot range = -15..+15 deg
    local deltaY = hitchHeight - 1.25
    local angleDeg = clamp(-math.deg(math.asin(clamp(deltaY / 1.18, -0.45, 0.45))), -15.0, 15.0)
    return clamp((angleDeg + 15.0) / 30.0, 0.0, 1.0), angleDeg
end

function AutoTelescopeSensor.lockAttachedHitch(self)
    local spec = self.spec_autoTelescopeSensor
    spec.hitchTargetNorm = spec.hitchCurrentNorm
    spec.hitchVelocity = 0.0
    spec.hitchStatusText = "HITCH LOCKED (Attached)"
end

function AutoTelescopeSensor:onPostAttach(attacherVehicle, inputJointDescIndex, jointDescIndex, loadFromSavegame)
    -- Keep the exact pose that was reached before connection. No height scan,
    -- no post-attachment spring correction, and no animation/physics write.
    if self.getAnimationTime ~= nil and self:getAnimationExists(self.spec_autoTelescopeSensor.hitchAnimName) then
        self.spec_autoTelescopeSensor.hitchCurrentNorm = clamp(self:getAnimationTime(self.spec_autoTelescopeSensor.hitchAnimName), 0.0, 1.0)
    end
    AutoTelescopeSensor.lockAttachedHitch(self)
end

function AutoTelescopeSensor:onPostDetach(attacherVehicle, implement)
    local spec = self.spec_autoTelescopeSensor
    spec.hitchTargetNorm = 0.5
    spec.hitchStatusText = "LEVEL"
end

--- Continuous smooth tailgate-clearance & hitch-height curve while unhitched (runs at full framerate)
function AutoTelescopeSensor:updateUnhitchedHitchSensor()
    local spec = self.spec_autoTelescopeSensor
    if self.getAttacherVehicle ~= nil and self:getAttacherVehicle() ~= nil then
        AutoTelescopeSensor.lockAttachedHitch(self)
        return
    end
    if spec.couplerNode == nil or g_currentMission == nil or g_currentMission.terrainRootNode == nil then
        return
    end
    local vs = g_currentMission.vehicleSystem
    if vs == nil or vs.vehicles == nil then
        return
    end

    local cx, _, cz = getWorldTranslation(spec.couplerNode)
    local bestDistSq = 3.6 * 3.6
    local bestHitchY = nil
    local bestX, bestZ = nil, nil

    for _, veh in ipairs(vs.vehicles) do
        if isHitchSensorVehicle(veh, self) then
            for _, joint in ipairs(veh.spec_attacherJoints.attacherJoints) do
                if joint.jointTransform ~= nil and (joint.jointType == AttacherJoints.JOINTTYPE_SEMITRAILER or joint.jointType == AttacherJoints.JOINTTYPE_SEMITRAILERCAR) then
                    local jx, jy, jz = getWorldTranslation(joint.jointTransform)
                    local dx = jx - cx
                    local dz = jz - cz
                    local dSq = dx * dx + dz * dz
                    if dSq < bestDistSq then
                        bestDistSq = dSq
                        bestHitchY = jy
                        bestX, bestZ = jx, jz
                    end
                end
            end
        end
    end

    if bestHitchY ~= nil then
        local horizDist = math.sqrt(bestDistSq)
        local terrainY = getTerrainHeightAtWorldPos(g_currentMission.terrainRootNode, bestX, 0, bestZ)
        local hitchHeight = bestHitchY - terrainY
        local readyNorm, angleDeg = AutoTelescopeSensor.computeHitchNormForHeight(self, hitchHeight)

        -- Smooth S-curve:
        --   3.6m -> 2.4m: smoothly rises from LEVEL (0.5) to TAILGATE CLEAR (0.0 = -15 deg)
        --   2.4m -> 1.45m: holds clear above tailgate
        --   1.45m -> 0.65m: smoothly lowers from TAILGATE CLEAR down onto truck's exact ball/5th-wheel height
        local approachBlend = 1.0 - smoothstep(2.4, 3.6, horizDist)
        local dropBlend     = 1.0 - smoothstep(0.65, 1.45, horizDist)

        local clearedNorm = lerp(0.5, 0.0, approachBlend)
        spec.hitchTargetNorm = lerp(clearedNorm, readyNorm, dropBlend)

        if dropBlend > 0.5 then
            spec.hitchStatusText = string.format("READY %.2fm (%+.1f deg)", hitchHeight, angleDeg)
        else
            spec.hitchStatusText = "TAILGATE CLEAR"
        end
    else
        spec.hitchTargetNorm = 0.5
        spec.hitchStatusText = "LEVEL"
    end
end

--- Measure the attached implement/header and compute required frame extension (0..maxExtension)
function AutoTelescopeSensor:updateDetectedImplementSize(excludedImplementIndex)
    local spec = self.spec_autoTelescopeSensor
    local maxSpan = 0.0

    if self.getAttachedImplements ~= nil then
        local implements = self:getAttachedImplements()
        for index, impl in ipairs(implements) do
            local obj = impl.object
            if index ~= excludedImplementIndex and obj ~= nil and obj.size ~= nil then
                local w = obj.size.width or 0.0
                local l = obj.size.length or 0.0
                local span = math.max(w, l)
                if span > maxSpan then
                    maxSpan = span
                end
            end
        end
    end

    spec.detectedSpan = maxSpan
    if maxSpan > 0.1 then
        -- Implement is held at its center (liftYRot), so only half the span extends forward toward the gooseneck
        local forwardReach = maxSpan * 0.5
        local needed = (forwardReach + spec.clearanceMargin) - spec.baseBedLength
        spec.targetExtension = clamp(needed, 0.0, spec.maxExtension)
        spec.sensorStatusText = string.format("SCAN LOCKED: %.1fm load -> +%.2fm", maxSpan, spec.targetExtension)
    else
        spec.targetExtension = 0.0
        spec.sensorStatusText = "IDLE (Compact)"
    end
end

function AutoTelescopeSensor:updateHookWidth(object, inputJointDescIndex)
    local spec = self.spec_autoTelescopeSensor
    if spec.hookLeftNode == nil or spec.hookRightNode == nil then
        return
    end
    local halfW = spec.defaultHookHalfW
    if object ~= nil and object.getInputAttacherJoints ~= nil then
        local joints = object:getInputAttacherJoints()
        local jd = joints and joints[inputJointDescIndex] or nil
        if jd ~= nil and jd.bottomArm ~= nil and jd.bottomArm.width ~= nil and jd.bottomArm.width > 0.2 then
            halfW = clamp(jd.bottomArm.width * 0.5, 0.28, 0.52)
        end
    end
    setTranslation(spec.hookLeftNode,  halfW, 0.0, 0.0)
    setTranslation(spec.hookRightNode, -halfW, 0.0, 0.0)
end

function AutoTelescopeSensor:onPostAttachImplement(object, inputJointDescIndex, jointDescIndex, loadFromSavegame)
    AutoTelescopeSensor.updateDetectedImplementSize(self)
    AutoTelescopeSensor.updateHookWidth(self, object, inputJointDescIndex)
end

function AutoTelescopeSensor:onPostDetachImplement(implementIndex)
    -- Native AttacherJoints raises this event BEFORE removing the old entry.
    AutoTelescopeSensor.updateDetectedImplementSize(self, implementIndex)
    self:raiseActive()
    AutoTelescopeSensor.updateHookWidth(self, nil, nil)
end

function AutoTelescopeSensor:onUpdate(dt, isActiveForInput, isActiveForInputIgnoreSelection, isSelected)
    local spec = self.spec_autoTelescopeSensor
    if not self:getAnimationExists(spec.animationName) then
        return
    end

    -- Actual attachments own the target, never cached/saved load dimensions.
    -- This also repairs stale empty-trailer targets after detach, save or stream load.
    AutoTelescopeSensor.updateDetectedImplementSize(self)

    -- Fold timeline:
    --   foldTime = 1.0 -> Unfolded (loading at rear, arms lowered)
    --   foldTime = 0.6 -> Implement lifted off ground, beginning 90-deg swing forward
    --   foldTime = 0.0 -> Fully folded (transport position, implement lengthwise on bed)
    local foldTime = self:getFoldAnimTime()
    local swingEnd = clamp(spec.swingEndFoldTime or 0.0, 0.0, 0.9)
    local swingStart = math.max(spec.swingStartFoldTime, swingEnd + 0.05)

    -- Swing progress: 0.0 while unfolded/lifting, smoothly ramps 0.0 -> 1.0 as arm swings forward,
    -- complete at swingEnd (below that only the power-pack hood moves)
    local swingProgress = clamp((swingStart - foldTime) / (swingStart - swingEnd), 0.0, 1.0)

    -- Target normalized extension (0..1) scaled by detected implement length AND swing progress
    local maxTargetNorm = (spec.maxExtension > 0) and (spec.targetExtension / spec.maxExtension) or 0.0
    local desiredNorm = clamp(maxTargetNorm * swingProgress, 0.0, 1.0)

    -- Smoothly follow desiredNorm in one fluid motion
    local diff = desiredNorm - spec.currentNorm
    if diff ~= 0.0 then
        local step = spec.smoothSpeed * (dt / 1000.0)
        if math.abs(diff) <= math.max(step, 0.0005) then
            spec.currentNorm = desiredNorm
        else
            spec.currentNorm = spec.currentNorm + (diff > 0 and step or -step)
        end
        self:setAnimationTime(spec.animationName, spec.currentNorm, true)
        self:raiseActive()
    end

    local hitchAttached = self.getAttacherVehicle ~= nil and self:getAttacherVehicle() ~= nil
    if hitchAttached then
        AutoTelescopeSensor.lockAttachedHitch(self)
    else
        AutoTelescopeSensor.updateUnhitchedHitchSensor(self)
    end

    -- Critically-damped hydraulic spring smoothing for gooseneck auto-leveling (silky ease-in / ease-out, zero stepping)
    if not hitchAttached and self:getAnimationExists(spec.hitchAnimName) then
        local hDiff = spec.hitchTargetNorm - spec.hitchCurrentNorm
        if math.abs(hDiff) > 0.0001 or math.abs(spec.hitchVelocity) > 0.0005 then
            local dtSec = clamp(dt / 1000.0, 0.0, 0.05)
            local omega = 5.5 -- natural hydraulic responsiveness (rad/s), critically damped (zeta = 1.0)
            local accel = (omega * omega) * hDiff - (2.0 * omega) * spec.hitchVelocity
            spec.hitchVelocity = clamp(spec.hitchVelocity + accel * dtSec, -0.85, 0.85)
            spec.hitchCurrentNorm = clamp(spec.hitchCurrentNorm + spec.hitchVelocity * dtSec, 0.0, 1.0)

            if math.abs(spec.hitchTargetNorm - spec.hitchCurrentNorm) <= 0.0001 and math.abs(spec.hitchVelocity) <= 0.001 then
                spec.hitchCurrentNorm = spec.hitchTargetNorm
                spec.hitchVelocity = 0.0
            end
            self:setAnimationTime(spec.hitchAnimName, spec.hitchCurrentNorm, true)
        end
    end

    -- Show subtle HUD status line in F1 help box when trailer is active/selected
    if isActiveForInputIgnoreSelection and g_currentMission ~= nil and g_currentMission.addExtraPrintText ~= nil then
        local curMeters = spec.currentNorm * spec.maxExtension
        g_currentMission:addExtraPrintText(string.format("Auto-Telescope: +%.2fm | %s | %s", curMeters, spec.sensorStatusText, spec.hitchStatusText))
    end
end

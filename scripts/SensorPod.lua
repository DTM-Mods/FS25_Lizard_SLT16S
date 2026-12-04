-- SensorPod.lua
-- LiDAR pod behaviour while the trailer is unfolded or loading/unloading (X-key fold/swing sequence,
-- the whole time the lift is unfolded, or the auto-telescope frame moving):
--   * Ball/pin hitch version: the pod post rises out of the support-stand housing, then slides back down.
--   * Both versions: a faint strobe flashes on the pod's glow slit while in use.
-- Purely visual and derived on every machine from the synced fold animation and telescope state,
-- so no network events are needed.

SensorPod = {}
SensorPod.SPEC_NAME = "spec_" .. g_currentModName .. ".sensorPod"

SensorPod.HOLD_TIME = 1500      -- ms the pod stays "in use" after movement stops
SensorPod.STROBE_PERIOD = 125   -- ms per flash cycle (8 Hz: clearly visible as a strobe)
SensorPod.STROBE_ON = 50        -- ms each flash lasts

function SensorPod.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Foldable, specializations)
end

function SensorPod.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("SensorPod")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.sensorPod#liftNode", "Pod post node that rises (ball hitch version)")
    schema:register(XMLValueType.FLOAT, "vehicle.sensorPod#liftHeight", "Lift height in meters", 0.45)
    schema:register(XMLValueType.FLOAT, "vehicle.sensorPod#liftSpeed", "Lift speed in meters per second", 0.45)
    schema:register(XMLValueType.NODE_INDEX, "vehicle.sensorPod.strobe(?)#node", "Strobe flash mesh")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.sensorPod.liftGlow(?)#node", "Steady glow on the lifting pod; dark while the pod is down")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.sensorPod.activeGlow(?)#node", "Steady glow on a fixed pod; dark while not in use")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.sensorPod.extraLift(?)#node", "Another pod that rises in step with the main lift")
    schema:register(XMLValueType.FLOAT, "vehicle.sensorPod.extraLift(?)#height", "Its lift height in meters", 0.20)
    schema:setXMLSpecializationType()
end

function SensorPod.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", SensorPod)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", SensorPod)
end

function SensorPod:onLoad(savegame)
    local spec = self[SensorPod.SPEC_NAME]
    local key = "vehicle.sensorPod"

    spec.liftNode = self.xmlFile:getValue(key .. "#liftNode", nil, self.components, self.i3dMappings)
    spec.liftHeight = self.xmlFile:getValue(key .. "#liftHeight", 0.45)
    spec.liftSpeed = self.xmlFile:getValue(key .. "#liftSpeed", 0.45)
    if spec.liftNode ~= nil then
        spec.liftX, spec.liftY, spec.liftZ = getTranslation(spec.liftNode)
    end
    spec.liftCurrent = 0.0

    spec.strobeNodes = {}
    self.xmlFile:iterate(key .. ".strobe", function(_, strobeKey)
        local node = self.xmlFile:getValue(strobeKey .. "#node", nil, self.components, self.i3dMappings)
        if node ~= nil then
            setVisibility(node, false)
            table.insert(spec.strobeNodes, node)
        end
    end)
    spec.strobeVisible = false

    spec.liftGlowNodes = {}
    self.xmlFile:iterate(key .. ".liftGlow", function(_, glowKey)
        local node = self.xmlFile:getValue(glowKey .. "#node", nil, self.components, self.i3dMappings)
        if node ~= nil then
            setVisibility(node, false)
            table.insert(spec.liftGlowNodes, node)
        end
    end)
    spec.liftGlowVisible = false

    spec.activeGlowNodes = {}
    self.xmlFile:iterate(key .. ".activeGlow", function(_, glowKey)
        local node = self.xmlFile:getValue(glowKey .. "#node", nil, self.components, self.i3dMappings)
        if node ~= nil then
            setVisibility(node, false)
            table.insert(spec.activeGlowNodes, node)
        end
    end)
    spec.activeGlowVisible = false

    spec.extraLifts = {}
    self.xmlFile:iterate(key .. ".extraLift", function(_, liftKey)
        local node = self.xmlFile:getValue(liftKey .. "#node", nil, self.components, self.i3dMappings)
        if node ~= nil then
            local x, y, z = getTranslation(node)
            table.insert(spec.extraLifts, {node = node, x = x, y = y, z = z, height = self.xmlFile:getValue(liftKey .. "#height", 0.20)})
        end
    end)
    spec.strobeTimer = 0

    spec.holdTimer = 0
    spec.lastFoldTime = nil
    spec.lastTelescopeNorm = nil
end

function SensorPod:setStrobeVisible(visible)
    local spec = self[SensorPod.SPEC_NAME]
    if spec.strobeVisible ~= visible then
        spec.strobeVisible = visible
        for _, node in ipairs(spec.strobeNodes) do
            setVisibility(node, visible)
        end
    end
end

function SensorPod:onUpdate(dt)
    local spec = self[SensorPod.SPEC_NAME]

    -- "In use" = the fold/swing sequence or the telescoping frame is moving.
    local moving = false
    local foldTime = self:getFoldAnimTime()
    if spec.lastFoldTime ~= nil and math.abs(foldTime - spec.lastFoldTime) > 0.00001 then
        moving = true
    end
    spec.lastFoldTime = foldTime

    local tele = self.spec_autoTelescopeSensor
    if tele ~= nil and tele.currentNorm ~= nil then
        if spec.lastTelescopeNorm ~= nil and math.abs(tele.currentNorm - spec.lastTelescopeNorm) > 0.00001 then
            moving = true
        end
        spec.lastTelescopeNorm = tele.currentNorm
    end

    if moving then
        spec.holdTimer = SensorPod.HOLD_TIME
    elseif spec.holdTimer > 0 then
        spec.holdTimer = math.max(spec.holdTimer - dt, 0)
    end
    -- Stays in use the whole time the lift is unfolded (not fully folded for transport).
    local inUse = spec.holdTimer > 0 or foldTime > 0.001

    -- Fixed (gooseneck) pod: glow only while in use, dark otherwise.
    if inUse ~= spec.activeGlowVisible then
        spec.activeGlowVisible = inUse
        for _, node in ipairs(spec.activeGlowNodes) do
            setVisibility(node, inUse)
        end
    end

    -- Pod post (ball hitch version; the node is hidden with the tongue on the gooseneck version).
    local podUp = true
    if spec.liftNode ~= nil then
        local target = inUse and spec.liftHeight or 0.0
        if spec.liftCurrent ~= target then
            local step = spec.liftSpeed * dt / 1000.0
            if math.abs(target - spec.liftCurrent) <= step then
                spec.liftCurrent = target
            elseif target > spec.liftCurrent then
                spec.liftCurrent = spec.liftCurrent + step
            else
                spec.liftCurrent = spec.liftCurrent - step
            end
            setTranslation(spec.liftNode, spec.liftX, spec.liftY + spec.liftCurrent, spec.liftZ)
            local fraction = spec.liftHeight > 0 and spec.liftCurrent / spec.liftHeight or 0
            for _, lift in ipairs(spec.extraLifts) do
                setTranslation(lift.node, lift.x, lift.y + lift.height * fraction, lift.z)
            end
        end
        podUp = spec.liftCurrent >= spec.liftHeight * 0.95

        -- Lifting pod is dark while down; its glow comes on as soon as it starts to rise.
        local glowOn = spec.liftCurrent > 0.01
        if glowOn ~= spec.liftGlowVisible then
            spec.liftGlowVisible = glowOn
            for _, node in ipairs(spec.liftGlowNodes) do
                setVisibility(node, glowOn)
            end
        end
    end

    -- Faint strobe while in use (and, on the tongue version, once the pod is up).
    if inUse and podUp then
        spec.strobeTimer = (spec.strobeTimer + dt) % SensorPod.STROBE_PERIOD
        SensorPod.setStrobeVisible(self, spec.strobeTimer < SensorPod.STROBE_ON)
    else
        spec.strobeTimer = 0
        SensorPod.setStrobeVisible(self, false)
    end

    if inUse or (spec.liftNode ~= nil and spec.liftCurrent > 0) then
        self:raiseActive()
    end
end

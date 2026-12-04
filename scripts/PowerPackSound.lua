-- Hood-operated power-pack sound. References the owner's mounted DLC; no audio is copied.
PowerPackSound = {}
PowerPackSound.SPEC_NAME = "spec_" .. g_currentModName .. ".powerPackSound"

function PowerPackSound.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
end

function PowerPackSound.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("PowerPackSound")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.powerPackSound#hoodNode", "Hinged power-pack hood")
    schema:register(XMLValueType.FLOAT, "vehicle.powerPackSound#rpm", "Engine sound RPM", 5600)
    SoundManager.registerSampleXMLPaths(schema, "vehicle.powerPackSound", "running")
    schema:setXMLSpecializationType()
end

function PowerPackSound.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", PowerPackSound)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", PowerPackSound)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", PowerPackSound)
end

function PowerPackSound:onLoad(savegame)
    local spec = self[PowerPackSound.SPEC_NAME]
    spec.hoodNode = self.xmlFile:getValue("vehicle.powerPackSound#hoodNode", nil, self.components, self.i3dMappings)
    spec.rpm = self.xmlFile:getValue("vehicle.powerPackSound#rpm", 5600)
    spec.running = false
    if not self.isClient then
        return
    end
    local relative = self.xmlFile:getValue("vehicle.powerPackSound.running#file")
    local gameRoot = getAppBasePath()
    if relative ~= nil and fileExists(Utils.getFilename(relative, gameRoot)) then
        spec.sample = g_soundManager:loadSampleFromXML(self.xmlFile, "vehicle.powerPackSound", "running", gameRoot, self.components, 0, AudioGroup.VEHICLE, self.i3dMappings)
    else
        Logging.xmlWarning(self.xmlFile, "Power-pack sound requires the installed Beans & Alpacas Cargo Tricycle engine loop.")
    end
end

function PowerPackSound:onUpdate(dt)
    local spec = self[PowerPackSound.SPEC_NAME]
    if not self.isClient or spec.sample == nil or spec.hoodNode == nil then
        return
    end
    local _, _, angle = getRotation(spec.hoodNode)
    -- Hysteresis prevents chatter at the closed stop.
    local raised = math.abs(angle) > math.rad(spec.running and 0.5 or 1.0)
    if raised and not spec.running then
        g_soundManager:playSample(spec.sample)
        spec.running = true
    elseif not raised and spec.running then
        g_soundManager:stopSample(spec.sample, 0, 150)
        spec.running = false
    end
    if spec.running and spec.sample.soundSample ~= nil then
        -- false selects real RPM, not the normalized 0..1 Motorized parameter.
        setSampleLoopSynthesisRPM(spec.sample.soundSample, spec.rpm, false)
        setSampleLoopSynthesisLoadFactor(spec.sample.soundSample, 0.65)
    end
end

function PowerPackSound:onDelete()
    local spec = self[PowerPackSound.SPEC_NAME]
    if spec.sample ~= nil then
        g_soundManager:stopSample(spec.sample, 0, 0)
        g_soundManager:deleteSample(spec.sample)
        spec.sample = nil
        spec.running = false
    end
end

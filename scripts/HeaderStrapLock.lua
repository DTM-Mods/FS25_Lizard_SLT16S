-- HeaderStrapLock
-- Author: PropaineX
--
-- Straps down all attached implements and operates the normal belts for loose cargo.
-- Attached cargo locks only in the stationary travel pose; unfolding releases it first.
-- Uses the game's tension belt key (TOGGLE_TENSION_BELTS, default L).

HeaderStrapLock = {}

HeaderStrapLock.MOD_NAME = g_currentModName
HeaderStrapLock.SPEC_NAME = "spec_" .. g_currentModName .. ".headerStrapLock"

HeaderStrapLock.BELT_TYPE = "basic"
HeaderStrapLock.MIN_BELTS = 2
HeaderStrapLock.MAX_BELTS = 4
HeaderStrapLock.BELT_SPACING = 3.0          -- one belt per this many metres of header width
HeaderStrapLock.BELT_END_MARGIN = 0.12      -- keep outer belts this fraction away from the header ends
HeaderStrapLock.PROFILE_SAMPLES = 24        -- raycasts across the header per belt
HeaderStrapLock.SIDE_CLEARANCE = 0.08       -- distance between header edge and belt hook
HeaderStrapLock.SURFACE_BIAS = 0.02         -- lift belts slightly off the header surface
HeaderStrapLock.RATCHET_POSITION = 0.5      -- metres from the belt start
HeaderStrapLock.REBUILD_DELAY = 300         -- ms to let the header settle before raycasting


function HeaderStrapLock.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(AttacherJoints, specializations)
end


function HeaderStrapLock.initSpecialization()
    local schemaSavegame = Vehicle.xmlSchemaSavegame
    schemaSavegame:register(XMLValueType.BOOL, "vehicles.vehicle(?)." .. HeaderStrapLock.MOD_NAME .. ".headerStrapLock#isLocked", "Header is strapped down")
end


function HeaderStrapLock.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "setHeaderStrapsLocked", HeaderStrapLock.setHeaderStrapsLocked)
    SpecializationUtil.registerFunction(vehicleType, "getIsHeaderStrapLocked", HeaderStrapLock.getIsHeaderStrapLocked)
    SpecializationUtil.registerFunction(vehicleType, "getAttachedHeaders", HeaderStrapLock.getAttachedHeaders)
    SpecializationUtil.registerFunction(vehicleType, "getIsHeaderJoint", HeaderStrapLock.getIsHeaderJoint)
    SpecializationUtil.registerFunction(vehicleType, "headerStrapRaycastCallback", HeaderStrapLock.headerStrapRaycastCallback)
end


function HeaderStrapLock.registerOverwrittenFunctions(vehicleType)
    if SpecializationUtil.hasSpecialization(TensionBelts, vehicleType.specializations) then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "setTensionBeltsActive", HeaderStrapLock.setTensionBeltsActive)
    end
    if SpecializationUtil.hasSpecialization(Foldable, vehicleType.specializations) then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "setFoldState", HeaderStrapLock.setFoldState)
    end
end


function HeaderStrapLock.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onPostAttachImplement", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onPreDetachImplement", HeaderStrapLock)
    SpecializationUtil.registerEventListener(vehicleType, "onPostDetachImplement", HeaderStrapLock)
end


function HeaderStrapLock:onLoad(savegame)
    local spec = self[HeaderStrapLock.SPEC_NAME]

    spec.isLocked = false
    spec.lockAfterLoad = false
    spec.wasUnfolded = false
    spec.actionEvents = {}

    spec.strapsDirty = false
    spec.rebuildDelay = 0
    spec.strapRoots = {}
    spec.strapShapes = {}

    spec.texts = {}
    spec.texts.lock = g_i18n:getText("action_headerStrapLock", self.customEnvironment)
    spec.texts.unlock = g_i18n:getText("action_headerStrapUnlock", self.customEnvironment)
    spec.texts.noHeader = g_i18n:getText("warning_headerStrapNoHeader", self.customEnvironment)
    spec.texts.foldLocked = g_i18n:getText("warning_headerStrapFoldLocked", self.customEnvironment)

    if savegame ~= nil and not savegame.resetVehicles then
        local key = savegame.key .. "." .. HeaderStrapLock.MOD_NAME .. ".headerStrapLock"
        spec.lockAfterLoad = savegame.xmlFile:getValue(key .. "#isLocked", false)
    end
end


function HeaderStrapLock:onDelete()
    HeaderStrapLock.deleteStraps(self)
end


function HeaderStrapLock:saveToXMLFile(xmlFile, key, usedModNames)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    xmlFile:setValue(key .. "#isLocked", spec.isLocked)
end


function HeaderStrapLock:onReadStream(streamId, connection)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    spec.isLocked = streamReadBool(streamId)
    HeaderStrapLock.markStrapsDirty(self)
end


function HeaderStrapLock:onWriteStream(streamId, connection)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    streamWriteBool(streamId, spec.isLocked)
end


function HeaderStrapLock:onUpdate(dt, isActiveForInput, isActiveForInputIgnoreSelection, isSelected)
    local spec = self[HeaderStrapLock.SPEC_NAME]

    local hasAttached = #self:getAttachedHeaders() > 0
    local inTravelPosition = HeaderStrapLock.isInTravelPosition(self)
    if spec.inTravelPosition ~= inTravelPosition then
        spec.inTravelPosition = inTravelPosition
        HeaderStrapLock.updateActionEvents(self)
    end
    if self.isServer and hasAttached then
        HeaderStrapLock.clearNativeBelts(self)
        -- Also repair stale locks loaded/synchronized while the arm is out.
        if not inTravelPosition and spec.isLocked then
            self:setHeaderStrapsLocked(false)
        end
        if self:getFoldAnimTime() > 0.02 then
            spec.wasUnfolded = true
        elseif spec.wasUnfolded and inTravelPosition then
            spec.wasUnfolded = false
            self:setHeaderStrapsLocked(true)
        end
    end

    if not spec.strapsDirty then
        return
    end

    if spec.rebuildDelay > 0 then
        spec.rebuildDelay = spec.rebuildDelay - dt
        self:raiseActive()
        return
    end

    spec.strapsDirty = false
    HeaderStrapLock.deleteStraps(self)

    if not spec.isLocked or not self.isClient then
        return
    end

    local headers = self:getAttachedHeaders()
    for _, implement in ipairs(headers) do
        if implement.attachingIsInProgress then
            HeaderStrapLock.markStrapsDirty(self)
            return
        end
    end

    for _, implement in ipairs(headers) do
        HeaderStrapLock.createHeaderStraps(self, implement)
    end
end


function HeaderStrapLock:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    if not self.isClient then
        return
    end

    local spec = self[HeaderStrapLock.SPEC_NAME]
    self:clearActionEventsTable(spec.actionEvents)

    if isActiveForInputIgnoreSelection then
        local _, actionEventId = self:addActionEvent(spec.actionEvents, InputAction.TOGGLE_TENSION_BELTS, self, HeaderStrapLock.actionEventToggleStraps, false, true, false, true, nil)
        g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_HIGH)
        HeaderStrapLock.updateActionEvents(self)
    end
end


function HeaderStrapLock:onPostAttachImplement(object, inputJointDescIndex, jointDescIndex, loadFromSavegame)
    if not self:getIsHeaderJoint(jointDescIndex) then
        return
    end

    local spec = self[HeaderStrapLock.SPEC_NAME]
    HeaderStrapLock.clearNativeBelts(self)
    if spec.lockAfterLoad and loadFromSavegame then
        spec.lockAfterLoad = false
        self:setHeaderStrapsLocked(true, true)
    end

    HeaderStrapLock.markStrapsDirty(self)
    HeaderStrapLock.updateActionEvents(self)
end


function HeaderStrapLock:onPreDetachImplement(implement)
    if not self:getIsHeaderJoint(implement.jointDescIndex) then
        return
    end

    -- detaching that bypasses isDetachAllowed (selling, reset, ...) releases the straps
    local spec = self[HeaderStrapLock.SPEC_NAME]
    if spec.isLocked then
        spec.isLocked = false
        HeaderStrapLock.deleteStraps(self)
    end
end


function HeaderStrapLock:onPostDetachImplement(implementIndex)
    HeaderStrapLock.markStrapsDirty(self)
    HeaderStrapLock.updateActionEvents(self)
end


function HeaderStrapLock:setHeaderStrapsLocked(isLocked, noEventSend)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    -- Clients accept authoritative events even if their animation is a frame behind.
    if isLocked and #self:getAttachedHeaders() > 0
        and (self.isServer or not noEventSend)
        and not HeaderStrapLock.isInTravelPosition(self) then
        isLocked = false
    end
    if #self:getAttachedHeaders() > 0 then
        HeaderStrapLock.clearNativeBelts(self, noEventSend)
    end
    if isLocked == spec.isLocked then
        return
    end

    HeaderStrapLockEvent.sendEvent(self, isLocked, noEventSend)

    spec.isLocked = isLocked
    if not isLocked then
        -- Remove rendered straps before the swivel animation can start.
        HeaderStrapLock.deleteStraps(self)
    end
    HeaderStrapLock.markStrapsDirty(self)
    HeaderStrapLock.updateActionEvents(self)
end


function HeaderStrapLock.isInTravelPosition(self)
    local foldable = self.spec_foldable
    return self.getFoldAnimTime ~= nil and self:getFoldAnimTime() <= 0.002
        and foldable ~= nil and foldable.foldMoveDirection == 0
end


function HeaderStrapLock.clearNativeBelts(self, noEventSend)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    local belts = self.spec_tensionBelts
    if spec.clearingNativeBelts or belts == nil or not belts.hasTensionBelts then
        return
    end
    local active = belts.areAllBeltsFastened
    for _, belt in pairs(belts.singleBelts or {}) do
        active = active or belt.mesh ~= nil
    end
    if active then
        spec.clearingNativeBelts = true
        belts.fastenedAllBeltsIndex = -1
        self:setAllTensionBeltsActive(false, noEventSend)
        spec.clearingNativeBelts = false
    end
end


function HeaderStrapLock:getIsHeaderStrapLocked()
    return self[HeaderStrapLock.SPEC_NAME].isLocked
        and (#self:getAttachedHeaders() == 0 or HeaderStrapLock.isInTravelPosition(self))
end


-- Native X, controller actions and multiplayer fold events all use setFoldState.
function HeaderStrapLock:setFoldState(superFunc, direction, moveToMiddle, noEventSend)
    if direction ~= 0 then
        self:setHeaderStrapsLocked(false, noEventSend)
        HeaderStrapLock.clearNativeBelts(self, noEventSend)
    end
    return superFunc(self, direction, moveToMiddle, noEventSend)
end


function HeaderStrapLock:getIsHeaderJoint(jointDescIndex)
    local jointDesc = self:getAttacherJointByJointDescIndex(jointDescIndex)
    if jointDesc == nil then
        return false
    end

    -- Keep the legacy function name for savegame/script compatibility. Every
    -- attachment carried by this trailer receives the same strap protection.
    return true
end


function HeaderStrapLock:getAttachedHeaders()
    local headers = {}
    for _, implement in ipairs(self:getAttachedImplements()) do
        if implement.object ~= nil and self:getIsHeaderJoint(implement.jointDescIndex) then
            table.insert(headers, implement)
        end
    end

    return headers
end


-- Native belt events also arrive from the ground trigger and multiplayer peers.
-- When carrying an attached implement, HeaderStrapLock owns the strap state exclusively;
-- only mirror native tension belts when hauling loose cargo (no attached implement).
function HeaderStrapLock:setTensionBeltsActive(superFunc, isActive, beltId, noEventSend, playSound)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    local hasAttached = #self:getAttachedHeaders() > 0
    if hasAttached then
        -- Keep flat native deck belts off while an attached implement is being carried
        if spec.clearingNativeBelts then
            superFunc(self, false, beltId, noEventSend, false)
            return
        end
        -- Ground trigger (R on foot) or native call: route directly to HeaderStrapLock
        self:setHeaderStrapsLocked(isActive, noEventSend)
        return
    end

    superFunc(self, isActive, beltId, noEventSend, playSound)

    local belts = self.spec_tensionBelts
    if belts == nil or not belts.hasTensionBelts then
        return
    end

    local hasFastenedBelt = false
    for _, belt in pairs(belts.singleBelts) do
        if belt.mesh ~= nil then
            hasFastenedBelt = true
            break
        end
    end
    -- The native event already synchronizes this change; do not echo another event.
    self:setHeaderStrapsLocked(hasFastenedBelt, true)
end


function HeaderStrapLock.actionEventToggleStraps(self, actionName, inputValue, callbackState, isAnalog)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    local isLocked = not spec.isLocked
    local headers = self:getAttachedHeaders()
    local belts = self.spec_tensionBelts

    if #headers > 0 then
        -- Attached header/implement/plow: toggle HeaderStrapLock's wrap-over straps exclusively
        if belts ~= nil and belts.hasTensionBelts then
            spec.clearingNativeBelts = true
            belts.fastenedAllBeltsIndex = -1
            self:setAllTensionBeltsActive(false)
            spec.clearingNativeBelts = false
        end
        self:setHeaderStrapsLocked(isLocked)
    elseif belts ~= nil and belts.hasTensionBelts then
        -- No attached implement: operate native tension belts normally for loose cargo
        belts.fastenedAllBeltsIndex = -1
        self:setAllTensionBeltsActive(isLocked)
    else
        g_currentMission:showBlinkingWarning(spec.texts.noHeader, 2000)
    end
end


function HeaderStrapLock.updateActionEvents(self)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    local actionEvent = spec.actionEvents[InputAction.TOGGLE_TENSION_BELTS]
    if actionEvent == nil then
        return
    end

    local hasHeader = #self:getAttachedHeaders() > 0
    local belts = self.spec_tensionBelts
    g_inputBinding:setActionEventActive(actionEvent.actionEventId, spec.isLocked or (hasHeader and HeaderStrapLock.isInTravelPosition(self)) or (not hasHeader and belts ~= nil and belts.hasTensionBelts))
    g_inputBinding:setActionEventText(actionEvent.actionEventId, spec.isLocked and spec.texts.unlock or spec.texts.lock)
end


function HeaderStrapLock.markStrapsDirty(self)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    spec.strapsDirty = true
    spec.rebuildDelay = HeaderStrapLock.REBUILD_DELAY
    self:raiseActive()
end


function HeaderStrapLock.deleteStraps(self)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    if spec == nil then
        return
    end

    -- A shop preview can be deleted before onLoad ran: the lists may not exist yet.
    for _, shape in ipairs(spec.strapShapes or {}) do
        if entityExists(shape) then
            delete(shape)
        end
    end
    for _, root in ipairs(spec.strapRoots or {}) do
        if entityExists(root) then
            delete(root)
        end
    end

    spec.strapShapes = {}
    spec.strapRoots = {}
end


---Header bounding box (from its store size) expressed in refNode space
function HeaderStrapLock.getHeaderBounds(header, refNode)
    local size = header.size
    local x0, x1 = size.widthOffset - size.width * 0.5, size.widthOffset + size.width * 0.5
    local y0, y1 = size.heightOffset, size.heightOffset + size.height
    local z0, z1 = size.lengthOffset - size.length * 0.5, size.lengthOffset + size.length * 0.5

    local minX, minY, minZ = math.huge, math.huge, math.huge
    local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
    for _, cx in ipairs({x0, x1}) do
        for _, cy in ipairs({y0, y1}) do
            for _, cz in ipairs({z0, z1}) do
                local x, y, z = localToLocal(header.rootNode, refNode, cx, cy, cz)
                minX, minY, minZ = math.min(minX, x), math.min(minY, y), math.min(minZ, z)
                maxX, maxY, maxZ = math.max(maxX, x), math.max(maxY, y), math.max(maxZ, z)
            end
        end
    end

    return minX, minY, minZ, maxX, maxY, maxZ
end


---Casts a ray straight down in frameNode space and returns the local y of the first hit on target, or nil
function HeaderStrapLock.raycastDown(self, frameNode, target, x, topY, z, distance)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    spec.raycastTarget = target
    spec.raycastHitDistance = nil

    local wx, wy, wz = localToWorld(frameNode, x, topY, z)
    local dx, dy, dz = localDirectionToWorld(frameNode, 0, -1, 0)
    raycastAll(wx, wy, wz, dx, dy, dz, distance, "headerStrapRaycastCallback", self, CollisionFlag.VEHICLE)

    spec.raycastTarget = nil
    if spec.raycastHitDistance == nil then
        return nil
    end

    return topY - spec.raycastHitDistance
end


function HeaderStrapLock:headerStrapRaycastCallback(hitObjectId, x, y, z, distance, nx, ny, nz, subShapeIndex, shapeId, isLast)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    if g_currentMission.nodeToObject[hitObjectId] == spec.raycastTarget then
        if spec.raycastHitDistance == nil or distance < spec.raycastHitDistance then
            spec.raycastHitDistance = distance
        end
    end

    return true
end


---Upper convex hull of points sorted by x (the shape a tight strap takes over the load)
function HeaderStrapLock.getUpperHull(points)
    local hull = {}
    for _, p in ipairs(points) do
        while #hull >= 2 do
            local a, b = hull[#hull - 1], hull[#hull]
            local cross = (b[1] - a[1]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[1] - a[1])
            if cross >= 0 then
                table.remove(hull)
            else
                break
            end
        end
        table.insert(hull, p)
    end

    return hull
end


function HeaderStrapLock.createHeaderStraps(self, implement)
    local spec = self[HeaderStrapLock.SPEC_NAME]
    local header = implement.object

    local beltData = g_tensionBeltManager:getBeltData(HeaderStrapLock.BELT_TYPE)
    if beltData == nil or header.size == nil then
        return
    end

    local jointDesc = self:getAttacherJointByJointDescIndex(implement.jointDescIndex)
    local refNode = self:getParentComponent(jointDesc.jointTransform)

    -- Root aligned with trailer component2 (Z = lengthwise along trailer, X = left/right across rails)
    local root = createTransformGroup("headerStraps")
    link(refNode, root)
    table.insert(spec.strapRoots, root)

    local minX, minY, minZ, maxX, maxY, maxZ = HeaderStrapLock.getHeaderBounds(header, root)

    -- Clamp strap Z positions to the trailer's actual frame rails (accounting for current telescoping extension)
    local extMeters = 0.0
    if self.spec_autoTelescopeSensor ~= nil then
        extMeters = (self.spec_autoTelescopeSensor.currentNorm or 0.0) * (self.spec_autoTelescopeSensor.maxExtension or 5.0)
    end
    local deckMinZ = -5.25
    local deckMaxZ = 2.15 + extMeters

    local zStart = math.max(minZ + 0.5, deckMinZ)
    local zEnd = math.min(maxZ - 0.5, deckMaxZ)
    if zEnd <= zStart + 0.4 then
        zStart, zEnd = minZ + 0.4, maxZ - 0.4
    end

    local topY = math.max(maxY, 1.5) + 1.5
    local rayDistance = (topY - 0.5) + 2.0
    local span = math.max(zEnd - zStart, 0.5)
    local numBelts = math.max(HeaderStrapLock.MIN_BELTS, math.min(HeaderStrapLock.MAX_BELTS, math.floor(span / HeaderStrapLock.BELT_SPACING) + 1))

    -- Trailer side rub rails are at X = +/-1.26, Y = 0.88 in component2 space
    local railX = 1.26
    local railY = 0.88
    local sampleMinX = math.min(minX - 0.2, -railX)
    local sampleMaxX = math.max(maxX + 0.2, railX)

    for i = 1, numBelts do
        local t = (numBelts > 1) and ((i - 1) / (numBelts - 1)) or 0.5
        local z = zStart + span * t
        HeaderStrapLock.createBelt(self, header, root, beltData, z, sampleMinX, sampleMaxX, railX, railY, topY, rayDistance)
    end
end


function HeaderStrapLock.createBelt(self, header, root, beltData, z, sampleMinX, sampleMaxX, railX, railY, topY, rayDistance)
    local spec = self[HeaderStrapLock.SPEC_NAME]

    -- Sample the implement's top profile across X at this Z slice
    local profile = {}
    for k = 0, HeaderStrapLock.PROFILE_SAMPLES do
        local x = sampleMinX + (sampleMaxX - sampleMinX) * k / HeaderStrapLock.PROFILE_SAMPLES
        local y = HeaderStrapLock.raycastDown(self, root, header, x, topY, z, rayDistance)
        if y ~= nil and y > railY then
            table.insert(profile, {x, y + HeaderStrapLock.SURFACE_BIAS})
        end
    end

    if #profile < 2 then
        return
    end

    -- Anchor both ends directly to the trailer's left & right frame rails so straps always go up & around the load
    local startX = -railX
    local endX = railX
    local baseY = railY

    local points = {{startX, baseY}}
    for _, p in ipairs(profile) do
        if p[1] > startX + 0.05 and p[1] < endX - 0.05 then
            table.insert(points, p)
        elseif p[1] <= startX + 0.05 then
            -- Load extends slightly past left rail: still wrap cleanly up from rail over edge
            table.insert(points, {startX + 0.02, p[2]})
        else
            table.insert(points, {endX - 0.02, p[2]})
        end
    end
    table.insert(points, {endX, baseY})
    table.sort(points, function(a, b)
        if a[1] == b[1] then
            return a[2] < b[2]
        end
        return a[1] < b[1]
    end)
    local hull = HeaderStrapLock.getUpperHull(points)

    local startNode = createTransformGroup("headerStrapStart")
    link(root, startNode)
    setTranslation(startNode, startX, baseY, z)
    setRotation(startNode, 0, math.pi * 0.5, 0)

    local endNode = createTransformGroup("headerStrapEnd")
    link(startNode, endNode)
    setTranslation(endNode, 0, 0, endX - startX)

    local width = beltData.width
    local tensionBelt = TensionBeltGeometryConstructor.new()
    tensionBelt:setWidth(width)
    tensionBelt:setMaxEdgeLength(0.1)
    tensionBelt:setMaterial(beltData.material.materialId)
    tensionBelt:setUVscale(beltData.material.uvScale)

    local ratchetStart, ratchetEnd = 0, 0
    if beltData.ratchet ~= nil then
        ratchetStart = HeaderStrapLock.RATCHET_POSITION
        ratchetEnd = ratchetStart + beltData.ratchet.sizeRatio * width
        tensionBelt:addAttachment(0, ratchetStart, beltData.ratchet.sizeRatio * width)
    end

    local hookLength1, hookLength2 = 0, 0
    if beltData.hook ~= nil then
        hookLength1 = beltData.hook.sizeRatio * width
        tensionBelt:addAttachment(0, hookLength1, 0)
        hookLength2 = (beltData.hook2 or beltData.hook).sizeRatio * width
        tensionBelt:addAttachment(1, -hookLength2, 0)
    end

    local geometryBias = 0.01
    tensionBelt:setFixedPoints(startNode, endNode)
    tensionBelt:setGeometryBias(geometryBias)
    tensionBelt:setLinkNode(root)

    local dirX, dirY, dirZ = localDirectionToWorld(startNode, 1, 0, 0)
    for j = 2, #hull - 1 do
        local wx, wy, wz = localToWorld(root, hull[j][1], hull[j][2], z)
        tensionBelt:addIntersectionPoint(wx, wy, wz, dirX, dirY, dirZ)
    end

    local beltShape, _, beltLength = tensionBelt:finalize()
    if beltShape == nil or beltShape == 0 then
        return
    end
    table.insert(spec.strapShapes, beltShape)

    local childIndex = 0
    if beltData.ratchet ~= nil and getNumOfChildren(beltShape) > childIndex then
        local ratchet = clone(beltData.ratchet.node, false, false, false)
        link(getChildAt(beltShape, childIndex), ratchet)
        setTranslation(ratchet, 0, geometryBias, 0)
        setScale(ratchet, width, width, width)
        childIndex = childIndex + 1
    end

    if beltData.hook ~= nil and getNumOfChildren(beltShape) > childIndex + 1 then
        HeaderStrapLock.addHook(beltData.hook.node, getChildAt(beltShape, childIndex), startNode, width, geometryBias * math.min(hookLength1 / 0.1, 1))
        HeaderStrapLock.addHook((beltData.hook2 or beltData.hook).node, getChildAt(beltShape, childIndex + 1), endNode, width, geometryBias * math.min(hookLength2 / 0.1, 1))
    end

    setShaderParameter(beltShape, "beltClipOffsets", hookLength1, ratchetStart, ratchetEnd, beltLength - hookLength2, false)
end


---Clones a hook onto a belt attachment point and points it at the belt's anchor node
function HeaderStrapLock.addHook(hookNode, parent, anchorNode, scale, yOffset)
    local hook = clone(hookNode, false, false, false)
    link(parent, hook)
    setTranslation(hook, 0, yOffset, 0)

    local ax, ay, az = getWorldTranslation(anchorNode)
    local hx, hy, hz = getWorldTranslation(hook)
    local dx, dy, dz = worldDirectionToLocal(parent, ax - hx, ay - hy, az - hz)
    local upX, upY, upZ = localDirectionToLocal(hook, parent, 0, 1, 0)
    setDirection(hook, dx, dy, dz, upX, upY, upZ)
    setScale(hook, scale, scale, scale)
end


-- Block detaching (Q) of any implement while it is strapped to this trailer.
-- Wrapped before vehicle types are finalized, so every attachable picks it up.
Attachable.isDetachAllowed = Utils.overwrittenFunction(Attachable.isDetachAllowed, function(self, superFunc)
    local attacherVehicle = self:getAttacherVehicle()
    if attacherVehicle ~= nil then
        local spec = attacherVehicle[HeaderStrapLock.SPEC_NAME]
        if spec ~= nil and attacherVehicle:getIsHeaderStrapLocked() then
            local implement = attacherVehicle:getImplementByObject(self)
            if implement ~= nil and attacherVehicle:getIsHeaderJoint(implement.jointDescIndex) then
                return false, g_i18n:getText("warning_headerStrapLocked", HeaderStrapLock.MOD_NAME), true
            end
        end
    end

    return superFunc(self)
end)

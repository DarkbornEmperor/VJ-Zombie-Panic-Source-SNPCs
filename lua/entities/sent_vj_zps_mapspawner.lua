/* Note: All credits go to Cpt. Hazama. I take no credit for this. */
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Zombie Map Spawner"
ENT.Author = "Darkborn"

if !SERVER then return end

local CurTime = CurTime
local table_insert = table.insert
local table_remove = table.remove
local math_random = math.random
local math_rand = math.Rand

ENT.Zombie = {
    {class = "npc_vj_zps_zcarrier", chance = 1},
    {class = "npc_vj_zps_zeugene", chance = 1},
    {class = "npc_vj_zps_zjessica", chance = 1},
    {class = "npc_vj_zps_zlarry", chance = 1},
    {class = "npc_vj_zps_zlea", chance = 1},
    {class = "npc_vj_zps_zmarcus", chance = 1},
    {class = "npc_vj_zps_zpaul", chance = 1},
    {class = "npc_vj_zps_zpedro", chance = 1},
    {class = "npc_vj_zps_zvanessa", chance = 1}
}
local music = {
    "darkborn/zps/mapspawner/ac_glowingmist.wav",
    "darkborn/zps/mapspawner/ac_silenthorror.wav"
}
local ambient = {
    "darkborn/zps/zombies/carrier/actions/carrier_roar.wav",
    "darkborn/zps/zombies/carrier/actions/survivor_spotted.wav",
    "darkborn/zps/zombies/carrier/actions/survivor_tagged.wav"
}
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:Initialize()
    local i = 0
    for _, v in ipairs(ents.GetAll()) do
        if v:GetClass() == "sent_vj_zps_mapspawner" then
            i = i + 1
            if i > 1 then PrintMessage(HUD_PRINTTALK, "Only one Map Spawner is allowed on the map.") self.SkipOnRemove = true self:Remove() end
        end
    end

    self.nodePositions = {}
    self.navAreas = {}

    for _, pos in pairs(VJ_ZPS_NODEPOS) do
        if pos then table_insert(self.nodePositions,{Position = pos, Time = 0}) end
    end

    for _, nav in pairs(navmesh.GetAllNavAreas()) do
        if nav then table_insert(self.navAreas, nav) end
    end

    local count = #self.nodePositions + #self.navAreas
    if count <= 50 then
        local msg = "WARNING: Low node/nav-area count detected! The Map Spawner may find it difficult to process with such low nodes/nav-areas. The Map Spawner will now remove itself."
        if count <= 0 then
            msg = "WARNING: No nodes or nav-mesh detected! The Map Spawner relies on nodes/nav-areas for many things. Without any, the Map Spawner will not work! The Map Spawner will now remove itself."
        end
        MsgN(msg)
        PrintMessage(HUD_PRINTTALK, msg)
        SafeRemoveEntity(self)
    end

    self:SetCollisionGroup(COLLISION_GROUP_NONE)
    self:SetMoveType(MOVETYPE_NONE)
    self:SetSolid(SOLID_NONE)
    self:SetPos(Vector())
    self:SetNoDraw(true)
    self:DrawShadow(false)

    local curTime = CurTime()
    self.IsActivated = tobool(GetConVar("VJ_ZPS_MapSpawner_Enabled"):GetInt())
    self.ZPS_SpawnDistance = GetConVar("VJ_ZPS_MapSpawner_SpawnMax"):GetInt()
    self.ZPS_SpawnDistanceClose = GetConVar("VJ_ZPS_MapSpawner_SpawnMin"):GetInt()
    self.ZPS_HordeChance = GetConVar("VJ_ZPS_MapSpawner_HordeChance"):GetInt()
    self.ZPS_HordeCooldownMin = GetConVar("VJ_ZPS_MapSpawner_HordeCooldownMin"):GetFloat()
    self.ZPS_HordeCooldownMax = GetConVar("VJ_ZPS_MapSpawner_HordeCooldownMax"):GetFloat()
    self.ZPS_MaxZombie = GetConVar("VJ_ZPS_MapSpawner_MaxZom"):GetInt()
    self.ZPS_MaxHordeSpawn = GetConVar("VJ_ZPS_MapSpawner_HordeCount"):GetInt()
    self.tbl_SpawnedNPCs = {}
    self.tbl_NPCsWithEnemies = {}
    self.NextAICheckTime = curTime + 5
    self.NextZombieSpawnTime = curTime + 1
    self.NextHordeSpawnTime = curTime + math_rand(self.ZPS_HordeCooldownMin, self.ZPS_HordeCooldownMax)
    self.DidStartMusic = false
    self.HordeSpawnRate = 0.19

    for _, v in ipairs(player.GetAll()) do
        if GetConVar("VJ_ZPS_MapSpawner_Ambience") == 1 then
            self.ZPS_Ambience = VJ.CreateSound(v, VJ.PICK(ambient), GetConVar("VJ_ZPS_MapSpawner_AmbienceVolume"):GetFloat(), 100)
        end
    end
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:CheckVisibility(pos, ent, mdl)
    local check = ents.Create("prop_vj_animatable")
    check:SetModel(mdl or "models/darkborn/zps/zombies/carrier.mdl")
    check:SetPos(pos)
    check:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
    check:Spawn()
    check:SetNoDraw(true)
    check:DrawShadow(false)
    self:DeleteOnRemove(check)
    timer.Simple(0, function()
        SafeRemoveEntity(check)
    end)
    return ent:Visible(check)
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:FindCenterNavPoint(ent)
    for _, v in RandomPairs(self.navAreas) do
        local testPos = v:GetCenter()
        local dist = testPos:Distance(ent:GetPos())
        if dist <= self.ZPS_SpawnDistance && dist >= self.ZPS_SpawnDistanceClose && !self:CheckVisibility(testPos, ent) then
            return testPos
        end
    end
    return false
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:FindHiddenNavPoint(ent)
    for _, v in RandomPairs(self.navAreas) do
        local hidingSpots = v:GetHidingSpots()
        if !hidingSpots then continue end
        if #hidingSpots <= 0 then continue end
        local testPos = VJ.PICK(hidingSpots)
        local dist = testPos:Distance(ent:GetPos())
        if dist <= self.ZPS_SpawnDistance && dist >= self.ZPS_SpawnDistanceClose && !self:CheckVisibility(testPos, ent) then
            return testPos
        end
    end
    return false
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:FindRandomNavPoint(ent)
    for _, v in RandomPairs(self.navAreas) do
        local testPos = v:GetRandomPoint()
        local dist = testPos:Distance(ent:GetPos())
        if dist <= self.ZPS_SpawnDistance && dist >= self.ZPS_SpawnDistanceClose && !self:CheckVisibility(testPos, ent) then
            return testPos
        end
    end
    return false
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:GetClosestNavPosition(ent, getHidden)
    local pos = false
    local closestDist = 999999999
    for i, v in pairs(self.navAreas) do
        local hidingSpots = getHidden && v:GetHidingSpots() or true
        if !hidingSpots then continue end
        if istable(hidingSpots) && #hidingSpots <= 0 then continue end
        local testPos = getHidden && VJ.PICK(v:GetHidingSpots()) or v:GetRandomPoint()
        local dist = ent:GetPos():Distance(testPos)
        if dist < closestDist && (dist <= self.ZPS_SpawnDistance && dist >= self.ZPS_SpawnDistanceClose && !self:CheckVisibility(testPos, ent)) then
            closestDist = dist
            pos = testPos
        end
    end
    return pos
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:GetClosestNodePosition(ent)
    local pos = false
    local closestDist = 999999999
    for i, v in pairs(self.nodePositions) do
        if !self:IsNodeUsable(i) then continue end
        local testPos = self:GetNodePosition(i)
        local dist = ent:GetPos():Distance(testPos)
        if dist < closestDist && (dist <= self.ZPS_SpawnDistance && dist >= self.ZPS_SpawnDistanceClose && !self:CheckVisibility(testPos, ent)) then
            closestDist = dist
            pos = testPos
        end
    end
    return pos
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:FindRandomNodePosition(ent)
    for i, v in RandomPairs(self.nodePositions) do
        if !self:IsNodeUsable(i) then continue end
        local testPos = self:GetNodePosition(i)
        local dist = ent && testPos:Distance(ent:GetPos()) or 0
        if ent then
            return testPos
        else
            if dist <= self.ZPS_SpawnDistance && dist >= self.ZPS_SpawnDistanceClose && !self:CheckVisibility(testPos, ent) then
                return testPos
            end
        end
    end
    return false
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:FindSpawnPosition(getClosest, findHidden)
    local nodes = self.nodePositions
    local navareas = self.navAreas
    local useNav = (#nodes <= 0 && #navareas > 0) or (#navareas > 0 && #nodes > 0 && math_random(1,2) == 1) or false
    local pos = false
    if useNav then
        local getHidden = findHidden or math_random(1,3) == 1
        local testEnt = self:GetRandomEnemy()
        pos = getClosest && self:GetClosestNavPosition(testEnt, getHidden) or getHidden && self:FindHiddenNavPoint(testEnt) or self:FindRandomNavPoint(testEnt)
    else
        local testEnt = self:GetRandomEnemy()
        pos = getClosest && self:GetClosestNodePosition(testEnt) or self:FindRandomNodePosition(testEnt)
    end
    return pos
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:GetNodePosition(i)
    return self.nodePositions[i].Position
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:IsNodeUsable(i)
    local curTime = CurTime()
    return self.nodePositions[i].Time < curTime
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:FindEnemy()
    local tbl = {}
    for _, v in pairs(ents.GetAll()) do
        if v.VJ_ID_Living && v:Health() > 0 && !v:IsFlagSet(FL_NOTARGET) && (v.VJ_NPC_Class && !VJ.HasValue(v.VJ_NPC_Class, "CLASS_ZOMBIE") or true) then
            table_insert(tbl, v)
        end
    end
    return tbl
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:GetRandomEnemy()
    return VJ.PICK(self:FindEnemy())
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:GetClosestEnemy(pos)
    local ent = NULL
    local closestDist = 999999999
    for _, v in pairs(self:FindEnemy()) do
        local dist = v:GetPos():Distance(pos)
        if dist < closestDist then
            closestDist = dist
            ent = v
        end
    end
    return ent
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:CheckEnemyDistance(ent, remove)
    remove = remove or true
    local closestDist = 999999999
    local visible = false
    for _, v in pairs(self:FindEnemy()) do
        local dist = v:GetPos():Distance(ent:GetPos())
        if dist < closestDist then
            closestDist = dist
        end
        if v:Visible(ent) then
            visible = true -- Visible to someone, don't bother removing
        end
    end
    if closestDist >= GetConVar("VJ_ZPS_MapSpawner_SpawnMax"):GetInt() + 1000 && !visible && !remove then
        SafeRemoveEntity(ent)
    end
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:Think()
    self.IsActivated = GetConVar("VJ_ZPS_MapSpawner_Enabled"):GetInt()
    if self.IsActivated then
        local curTime = CurTime()
        -- Manage ConVar data
        self.ZPS_SpawnDistance = GetConVar("VJ_ZPS_MapSpawner_SpawnMax"):GetInt()
        self.ZPS_SpawnDistanceClose = GetConVar("VJ_ZPS_MapSpawner_SpawnMin"):GetInt()
        self.ZPS_HordeChance = GetConVar("VJ_ZPS_MapSpawner_HordeChance"):GetInt()
        self.ZPS_HordeCooldownMin = GetConVar("VJ_ZPS_MapSpawner_HordeCooldownMin"):GetFloat()
        self.ZPS_HordeCooldownMax = GetConVar("VJ_ZPS_MapSpawner_HordeCooldownMax"):GetFloat()
        self.ZPS_MaxZombie = GetConVar("VJ_ZPS_MapSpawner_MaxZom"):GetInt()
        self.ZPS_MaxHordeSpawn = GetConVar("VJ_ZPS_MapSpawner_HordeCount"):GetInt()
        //self.AI_RefreshTime = GetConVar("VJ_ZPS_MapSpawner_RefreshRate"):GetInt()

        -- Checks for inactive AI, this code is quite bulky and might be able to be optimized better
        if curTime > self.NextAICheckTime then
            if #self.tbl_SpawnedNPCs > 0 then
                for i, v in ipairs(self.tbl_SpawnedNPCs) do
                    if IsValid(v) then
                        local enemy = v.EnemyData.Target
                        self:CheckEnemyDistance(v)
                        if IsValid(enemy) && !VJ.HasValue(self.tbl_NPCsWithEnemies, v) then
                            table_insert(self.tbl_NPCsWithEnemies, v)
                        elseif !IsValid(enemy) then
                            if VJ.HasValue(self.tbl_NPCsWithEnemies, v) then
                                table_remove(self.tbl_NPCsWithEnemies, i)
                            end
                        end
                    else
                        table_remove(self.tbl_SpawnedNPCs, i)
                    end
                    -- Handle stuck AI and remove them
                    if IsValid(v) then
                        local ene = v.EnemyData.Target
                        local vPos = v:GetPos()
                        local tr = util.TraceHull({
                            start = vPos,
                            endpos = vPos,
                            mins = v:OBBMins(),
                            maxs = v:OBBMaxs(),
                            filter = v,
                            mask = MASK_NPCSOLID
                        })
                        if (tr.HitWorld && (!v:IsMoving() or v:GetVelocity():Length() <= 0)) or (v:WaterLevel() == 3 && v.MovementType != VJ_MOVETYPE_AQUATIC && v.MovementType != VJ_MOVETYPE_AERIAL) or (IsValid(ene) && (v:IsUnreachable(ene) or !v:CanBuildRoute(ene:GetPos(), nil, -1, ene, false)) && !v:Visible(ene)) then
                            //PrintMessage(HUD_PRINTCENTER, "Removing " .. VJ.GetName(v) .. ".")
                            SafeRemoveEntity(v)
                        end
                    end
                end
            end
            self.NextAICheckTime = curTime + 5
        end

        -- Manages Music
        if GetConVar("VJ_ZPS_MapSpawner_Music"):GetInt() == 1 then self:DoMusic(false) end

        -- Spawns AI
        if curTime > self.NextZombieSpawnTime then
            if #self.tbl_SpawnedNPCs >= self.ZPS_MaxZombie - self.ZPS_MaxHordeSpawn then return end -- Makes sure that we can at least spawn a mob when it's time
            self:SpawnZombie(self:PickZombie(self.Zombie), self:FindSpawnPosition(false))
            self.NextZombieSpawnTime = curTime + math_rand(GetConVar("VJ_ZPS_MapSpawner_DelayMin"):GetFloat(), GetConVar("VJ_ZPS_MapSpawner_DelayMax"):GetFloat())
        end

        -- Spawns Hordes
        if self.ZPS_MaxHordeSpawn <= 0 then return end
        if curTime > self.NextHordeSpawnTime && math_random(1, self.ZPS_HordeChance) == 1 then
            for i = 1, self.ZPS_MaxHordeSpawn do
                timer.Simple(self.HordeSpawnRate * i, function() -- Help with lag when spawning
                    if IsValid(self) then
                        self:SpawnZombie(self:PickZombie(self.Zombie), self:FindSpawnPosition(true, true), true)
                    end
                end)
            end
            self.NextHordeSpawnTime = curTime + math_rand(self.ZPS_HordeCooldownMin, self.ZPS_HordeCooldownMax)
        end
    end
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:DoMusic(stop)
    for _, v in ipairs(player.GetAll()) do
        local curTime = CurTime()
        if !stop && !self.DidStartMusic then
            self.DidStartMusic = true
            self.NextMusicT = self.NextMusicT or 0
            if curTime > self.NextMusicT then
                local pickMusic = VJ.PICK(music)
                local musicSd = CreateSound(v, pickMusic)
                if musicSd then
                    musicSd:SetSoundLevel(GetConVar("VJ_ZPS_MapSpawner_MusicVolume"):GetFloat())
                    musicSd:Play()
                    self.ZPS_Music = musicSd
                    timer.Simple(SoundDuration(pickMusic), function() if IsValid(self) && self.DidStartMusic then self.DidStartMusic = false end end)
                end
                self.NextMusicT = curTime + SoundDuration(pickMusic)
            end
        end
        if stop && self.DidStartMusic then
            self.DidStartMusic = false
            self.ZPS_Music:Stop()
        end
    end
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:PickZombie(tbl)
    local useMax = tbl
    local ent = false
    for _, v in RandomPairs(tbl) do
        if !useMax then
            if math_random(1, v.chance) == 1 then
                ent = v.class
                break
            end
        else
            ent = v.class
            break
        end
    end
    return ent
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:SpawnZombie(ent, pos, isMob)
    if !ent then return end
    if pos == nil or !pos then return end
    if #self.tbl_SpawnedNPCs >= self.ZPS_MaxZombie then return end
    local zomEnt = ents.Create(ent)
    zomEnt:SetPos(pos + Vector(0, 0, 10))
    zomEnt:SetAngles(Angle(0, math_random(0,360), 0))
    zomEnt:Spawn()
    table_insert(self.tbl_SpawnedNPCs, zomEnt)
    if isMob then
        zomEnt.SightAngle = 360
        zomEnt.EnemyXRayDetection = true
        zomEnt:DrawShadow(false)
        timer.Simple(0, function()
            if IsValid(zomEnt) then
                zomEnt:DrawShadow(false)
            end
        end)
    end
    zomEnt.MapSpawner = self
    zomEnt.EntitiesToNoCollide = {}
    zomEnt.CallForHelpDistance = 250
    for _, v in pairs(self.Zombie) do
        table_insert(zomEnt.EntitiesToNoCollide, v.class)
    end
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:OnRemove()
    self:DoMusic(true)
    VJ.STOPSOUND(self.ZPS_Ambience)
    for _, object in ipairs(self.tbl_SpawnedNPCs) do
        if IsValid(object) then object:Remove() end
    end
end
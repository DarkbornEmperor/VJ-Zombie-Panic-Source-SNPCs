ENT.Base = "npc_vj_creature_base"
ENT.Type = "ai"
ENT.PrintName = "Carrier Zombie"
ENT.Author = "Darkborn"
ENT.Contact = "http://steamcommunity.com/groups/vrejgaming"
ENT.Category = "Zombie Panic! Source"

ENT.VJ_ZPS_Carrier = true

if CLIENT then
    VJ.AddKillIcon("npc_vj_zps_zcarrier", ENT.PrintName, "zps/killicons/destroy_zombie", Color(255, 0, 0))
end
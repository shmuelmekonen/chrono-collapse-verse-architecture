using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }
using { /Verse.org/SceneGraph/KeyframedMovement }

scene_graph_auditor := class(creative_device):

    OnBegin<override>()<suspends>:void =
        Sleep(0.5)
        RunFullAudit()

    RunFullAudit():void =
        Print("================ SCENE GRAPH AUDIT START ================")
        if (SimEntity := GetSimulationEntity[]):
            AuditChronoCores(SimEntity)
            AuditClassTerminals(SimEntity)
            AuditLoadoutStations(SimEntity)
        else:
            Print("[FAIL] CRITICAL: GetSimulationEntity[] failed!")
        Print("================ SCENE GRAPH AUDIT END ==================")

    AuditChronoCores(SimEntity : entity):void =
        var CoreCount : int = 0
        for (Core : SimEntity.FindDescendantComponents(chrono_core_component)):
            set CoreCount += 1
            RootEnt := Core.Entity
            Print("--- Auditing PF_ChronoCore #{CoreCount} ---")

            var InteractCount : int = 0
            for (I : RootEnt.FindDescendantComponents(chrono_core_interactable)):
                set InteractCount += 1
            LogCheck("chrono_core_interactable count == 1", logic{InteractCount = 1}, "Found {InteractCount}")

            var PedestalCount : int = 0
            var ArtifactCount : int = 0
            var InteractZoneCount : int = 0
            for (M : RootEnt.FindDescendantComponents(mesh_component)):
                if (M.Collidable? and M.Visible?):
                    set PedestalCount += 1
                else if (not M.Collidable? and M.Visible?):
                    set ArtifactCount += 1
                else if (not M.Collidable? and not M.Visible? and M.Queryable?):
                    set InteractZoneCount += 1

            LogCheck("Pedestal mesh (Collidable=True, Visible=True)", logic{PedestalCount >= 1}, "Found {PedestalCount}")
            LogCheck("Artifact mesh (Collidable=False, Visible=True)", logic{ArtifactCount >= 1}, "Found {ArtifactCount}")
            LogCheck("InteractZone mesh (Collidable=False, Visible=False, Queryable=True)", logic{InteractZoneCount = 1}, "Found {InteractZoneCount}")

            var AnimCount : int = 0
            for (Anim : RootEnt.FindDescendantComponents(keyframed_animator_component)):
                set AnimCount += 1
                AnimEnt := Anim.Entity
                HasMovement := logic{AnimEnt.GetComponent[keyframed_movement_component]}
                IsPlaying := logic{AnimEnt.GetComponent[keyframed_movement_component].IsPlaying[]}
                LogCheck("Artifact has keyframed_movement_component", HasMovement, "Missing on Artifact entity")
                LogCheck("Artifact keyframes == 2", logic{Anim.Keyframes.Length = 2}, "Found {Anim.Keyframes.Length}")
                LogCheck("Artifact PingPongPlayback == False", logic{not Anim.PingPongPlayback?}, "Should be False")
                LogCheck("Artifact animation IsPlaying[]", IsPlaying, "Animation not playing!")
            LogCheck("Artifact has keyframed_animator_component", logic{AnimCount = 1}, "Found {AnimCount}")

            var VFXCount : int = 0
            for (V : RootEnt.FindDescendantComponents(particle_system_component)):
                set VFXCount += 1
            LogCheck("particle_system_component present", logic{VFXCount >= 1}, "Found {VFXCount}")

            var LightCount : int = 0
            for (L : RootEnt.FindDescendantComponents(light_component)):
                set LightCount += 1
            LogCheck("light_component present", logic{LightCount >= 1}, "Found {LightCount}")

        LogCheck("Total PF_ChronoCore instances in level >= 1", logic{CoreCount >= 1}, "Found {CoreCount}")

    AuditClassTerminals(SimEntity : entity):void =
        var TermCount : int = 0
        for (Term : SimEntity.FindDescendantComponents(class_terminal_component)):
            set TermCount += 1
            RootEnt := Term.Entity
            Print("--- Auditing PF_ClassTerminal #{TermCount} ---")

            var InteractCount : int = 0
            for (I : RootEnt.FindDescendantComponents(class_terminal_interactable)):
                set InteractCount += 1
            LogCheck("class_terminal_interactable count == 1", logic{InteractCount = 1}, "Found {InteractCount}")

            var MeshCount : int = 0
            for (M : RootEnt.FindDescendantComponents(mesh_component)):
                set MeshCount += 1
            LogCheck("Terminal meshes count == 4 (Pedestal, Holo, Gyro, Sign)", logic{MeshCount = 4}, "Found {MeshCount}")

            var AnimCount : int = 0
            for (Anim : RootEnt.FindDescendantComponents(keyframed_animator_component)):
                set AnimCount += 1
                AnimEnt := Anim.Entity
                HasMovement := logic{AnimEnt.GetComponent[keyframed_movement_component]}
                IsPlaying := logic{AnimEnt.GetComponent[keyframed_movement_component].IsPlaying[]}
                LogCheck("GyroRing has keyframed_movement_component", HasMovement, "Missing on GyroRing entity")
                LogCheck("GyroRing keyframes == 1", logic{Anim.Keyframes.Length = 1}, "Found {Anim.Keyframes.Length}")
                LogCheck("GyroRing PingPongPlayback == True", Anim.PingPongPlayback, "Should be True")
                LogCheck("GyroRing animation IsPlaying[]", IsPlaying, "Animation not playing!")
            LogCheck("GyroRing has keyframed_animator_component", logic{AnimCount = 1}, "Found {AnimCount}")

            var LightCount : int = 0
            for (L : RootEnt.FindDescendantComponents(light_component)):
                set LightCount += 1
            LogCheck("light_component present", logic{LightCount >= 1}, "Found {LightCount}")

        LogCheck("Total PF_ClassTerminal instances in level >= 1", logic{TermCount >= 1}, "Found {TermCount}")

    AuditLoadoutStations(SimEntity : entity):void =
        var SavePads : int = 0
        var LoadPads : int = 0
        for (Pad : SimEntity.FindDescendantComponents(loadout_pad_component)):
            PadEnt := Pad.Entity
            case (Pad.Action):
                loadout_action.Save =>
                    set SavePads += 1
                    MatchingInteract := logic{PadEnt.GetComponent[loadout_interactable].Action = loadout_action.Save}
                    LogCheck("Save Pad #{SavePads} has loadout_interactable(Save)", MatchingInteract, "Missing or wrong Action!")
                loadout_action.Load =>
                    set LoadPads += 1
                    MatchingInteract := logic{PadEnt.GetComponent[loadout_interactable].Action = loadout_action.Load}
                    LogCheck("Load Pad #{LoadPads} has loadout_interactable(Load)", MatchingInteract, "Missing or wrong Action!")

            HasMesh := logic{PadEnt.GetComponent[mesh_component]}
            LogCheck("Pad entity has mesh_component", HasMesh, "Missing pedestal mesh!")

            var ChildLights : int = 0
            for (L : PadEnt.FindDescendantComponents(light_component)):
                set ChildLights += 1
            LogCheck("Pad entity has child light_component", logic{ChildLights >= 1}, "Found {ChildLights}")

        LogCheck("Total Save Pads >= 1", logic{SavePads >= 1}, "Found {SavePads}")
        LogCheck("Total Load Pads >= 1", logic{LoadPads >= 1}, "Found {LoadPads}")
        LogCheck("Save Pads == Load Pads", logic{SavePads = LoadPads}, "Save={SavePads}, Load={LoadPads}")

    LogCheck(Label : string, Passed : logic, FailDetail : string):void =
        if (Passed?):
            Print("[PASS] {Label}")
        else:
            Print("[FAIL] {Label} -> {FailDetail}")
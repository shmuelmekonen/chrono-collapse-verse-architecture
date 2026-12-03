using { /Fortnite.com/Devices }
using { /Fortnite.com/Characters }
using { /Fortnite.com/Playspaces }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/SpatialMath }

sonar_manager := class(creative_device):

    var Coordinator : ?game_coordinator = false
    Log(Str: string):void = PrintLog(Str, ?Channel := log_channel.SonarManager)

    @editable SonarVFXSpawners : []vfx_spawner_device = array{}
    @editable SonarAudio : audio_player_device = audio_player_device{}

    @editable SonarIntervalSeconds : float = 12.0
    @editable SonarDurationSeconds : float = 3.0
    @editable SonarRangeMeters : float = 40.0
    @editable MaxTargetsPerHacker : int = 3
    @editable MarkerHeightOffsetCm : float = 25.0

    var ScanSessionId : int = 0

    OnEnd<override>():void =
        StopSonar()

    BootManager<public>():void =
        StopSonar()
        Log("📡 Sonar Manager: {SonarVFXSpawners.Length} VFX Spawners Linked & Standby.")

    StartSonar<public>():void =
        set ScanSessionId += 1
        CurrentSessionId := ScanSessionId
        ClearAllVisuals()
        spawn{ RunSonarLoop(CurrentSessionId) }

    StopSonar<public>():void =
        set ScanSessionId += 1
        ClearAllVisuals()

    ClearAllVisuals<private>():void =
        for (Spawner : SonarVFXSpawners):
            Spawner.Disable()

    RunSonarLoop<private>(SessionId : int)<suspends>:void =
        loop:
            Sleep(SonarIntervalSeconds)
            if (ScanSessionId <> SessionId):
                break

            ExecuteSonarPulse()

            Sleep(SonarDurationSeconds)
            ClearAllVisuals()
            if (ScanSessionId <> SessionId):
                break

    ExecuteSonarPulse<private>():void =
        if (C := Coordinator?, C.MatchManager.IsRoundActive()?):
            PingLocations := CollectUniquePingLocations(C)
            if (PingLocations.Length > 0):
                for (Idx -> Spawner : SonarVFXSpawners):
                    if (TargetPos := PingLocations[Idx]):
                        if (Spawner.TeleportTo[TargetPos, IdentityRotation()]) {}
                        Spawner.Enable()
                        Spawner.Restart()
                    else:
                        Spawner.Disable()
            else:
                ClearAllVisuals()

    CollectUniquePingLocations<private>(C : game_coordinator):[]vector3 =
        MaxRangeCm : float = SonarRangeMeters * 100.0
        MaxRangeCmSq : float = MaxRangeCm * MaxRangeCm
        var AllPingLocations : []vector3 = array{}
        var AlreadyPingedPlayers : []player = array{}

        AllPlayers := GetPlayspace().GetPlayers()

        for (Hacker : AllPlayers):
            if:
                C.MatchManager.IsPlayerActiveInRound(Hacker)?
                C.MatchManager.GetPlayerClass(Hacker) = player_class.Netrunner
                HackerChar := Hacker.GetFortCharacter[]
                HackerChar.IsActive[]
            then:
                SonarAudio.Play(Hacker)
                HackerPos := HackerChar.GetTransform().Translation

                var PotentialTargets : []tuple(player, vector3, float) = array{}
                for (Enemy : AllPlayers, Enemy <> Hacker):
                    if:
                        C.MatchManager.IsPlayerActiveInRound(Enemy)?
                        C.MatchManager.GetPlayerClass(Enemy) <> player_class.Netrunner
                        EnemyChar := Enemy.GetFortCharacter[]
                        EnemyChar.IsActive[]
                    then:
                        EnemyPos := EnemyChar.GetTransform().Translation + vector3{Z := MarkerHeightOffsetCm}
                        DistSq := DistanceSquared(HackerPos, EnemyPos)
                        if (DistSq <= MaxRangeCmSq):
                            set PotentialTargets += array{(Enemy, EnemyPos, DistSq)}

                var AddedForHacker : int = 0
                loop:
                    if (AddedForHacker >= MaxTargetsPerHacker or PotentialTargets.Length = 0):
                        break

                    var BestPlayer : ?player = false
                    var BestPos : ?vector3 = false
                    var MinDistSq : float = MaxRangeCmSq + 1.0
                    var BestIdx : int = -1

                    for (Idx -> Item : PotentialTargets):
                        if (Item(2) < MinDistSq):
                            set MinDistSq = Item(2)
                            set BestPlayer = option{Item(0)}
                            set BestPos = option{Item(1)}
                            set BestIdx = Idx

                    if (TargetPlayer := BestPlayer?, TargetPos := BestPos?, BestIdx >= 0):
                        set AddedForHacker += 1

                        var IsAlreadyPinged : logic = false
                        for (Existing : AlreadyPingedPlayers, Existing = TargetPlayer):
                            set IsAlreadyPinged = true

                        if (not IsAlreadyPinged?):
                            set AlreadyPingedPlayers += array{TargetPlayer}
                            set AllPingLocations += array{TargetPos}

                        var RemainingTargets : []tuple(player, vector3, float) = array{}
                        for (Idx -> Item : PotentialTargets, Idx <> BestIdx):
                            set RemainingTargets += array{Item}
                        set PotentialTargets = RemainingTargets

        return AllPingLocations
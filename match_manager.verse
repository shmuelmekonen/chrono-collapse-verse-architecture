using { /Fortnite.com/Devices }
using { /Fortnite.com/Characters }
using { /Fortnite.com/Playspaces }
using { /Fortnite.com/Game }
using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }
using { /Verse.org/Colors }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Random }

chrono_state := enum:
    Waiting
    Setup
    Active
    Ended

Msg_TerminalLocked<localizes> : message = "CLASS TERMINAL LOCKED DURING COMBAT ⚠️"
Msg_ClassCleared<localizes> : message = "CLASS PROTOCOL CLEARED (NO CLASS)"

match_manager := class(creative_device):
    var Coordinator : ?game_coordinator = false
    Log(Str: string):void = PrintLog(Str, ?Channel := log_channel.MatchManager)

    @editable EndRoundDevice : end_game_device = end_game_device{}
    @editable VictorySlomoAnim : cinematic_sequence_device = cinematic_sequence_device{}

    @editable PlayerSpawners : []player_spawner_device = array{} 
    @editable StormController : advanced_storm_controller_device = advanced_storm_controller_device{}
    @editable InventoryRemover : item_remover_device = item_remover_device{}
    @editable DefaultClassSelector : class_and_team_selector_device = class_and_team_selector_device{}

    @editable GlobalPhantomSelector : class_and_team_selector_device = class_and_team_selector_device{}
    @editable GlobalJuggernautSelector : class_and_team_selector_device = class_and_team_selector_device{}
    @editable GlobalNetrunnerSelector : class_and_team_selector_device = class_and_team_selector_device{}
    @editable GlobalLeechSelector : class_and_team_selector_device = class_and_team_selector_device{}

    @editable AllowClassSwitchInCombat : logic = false
    @editable TerminalLockedPopupColor : color = color{R := 1.0, G := 0.25, B := 0.1}
    @editable ClassResetPopupColor : color = color{R := 0.55, G := 0.85, B := 0.98}


    @editable LowTimeAudio : audio_player_device = audio_player_device{}

    @editable FinalStormPhase : int = 5
    var CurrentStormPhase : int = 0
    var StormPhaseSub : ?cancelable = false

    var PlayerStates : weak_map(player, match_player_state) = map{}
    var TerminalSubs : []cancelable = array{}
    
    var CurrentState : chrono_state = chrono_state.Waiting
    var ActivePlayers : int = 0
    var IsRoundEnding : logic = false
    var RoundStartTime : float = 0.0

    @editable DebugSoloMode : logic = false
    @editable MinPlayersToStart : int = 2
    var RoundParticipantCount : int = 0

    GetPlayerState(Player : player) : match_player_state =
        if (State := PlayerStates[Player]) then return State
        NewState := match_player_state{}
        if (set PlayerStates[Player] = NewState){}
        return NewState

    GetPlayerMaxTime<public>(Player : player) : float =
        if (State := PlayerStates[Player]) then return State.MaxTime
        return 180.0

    IsRoundActive<public>()<reads>:logic =
        if (CurrentState = chrono_state.Active) then true else false

    IsPlayerActiveInRound<public>(Player : player)<reads>:logic =
        if (State := PlayerStates[Player], State.IsActive?) then true else false

    GetPlayerClass<public>(Player : player)<reads>:player_class =
        if (State := PlayerStates[Player]) then return State.ActiveClass
        return player_class.None

    OnEnd<override>():void =
        for (Sub : TerminalSubs):
            Sub.Cancel()
        set TerminalSubs = array{}
        if (C := Coordinator?) then C.SonarManager.StopSonar()

    BootManager<public>()<suspends>:void=
        if (C := Coordinator?):
            BindClassTerminals()
        
            GetPlayspace().PlayerAddedEvent().Subscribe(OnPlayerJoined)
            GetPlayspace().PlayerRemovedEvent().Subscribe(OnPlayerLeft)
            
            for (Spawner : PlayerSpawners) do Spawner.SpawnedEvent.Subscribe(OnPlayerSpawned)
            for (P : GetPlayspace().GetPlayers()) do OnPlayerJoined(P)
                        
            RunCoreLoop()

    BindClassTerminals<private>()<suspends>:void =
        for (Sub : TerminalSubs):
            Sub.Cancel()
        set TerminalSubs = array{}

        var FoundTerminals : []class_terminal_component = array{}
        if (SimEntity := GetSimulationEntity[]):
            for (Term : SimEntity.FindDescendantComponents(class_terminal_component)):
                set FoundTerminals += array{Term}

        if (FoundTerminals.Length = 0):
            Sleep(0.0)
            if (SimEntity := GetSimulationEntity[]):
                for (Term : SimEntity.FindDescendantComponents(class_terminal_component)):
                    set FoundTerminals += array{Term}

        var NewSubs : []cancelable = array{}
        for (Term : FoundTerminals):
            Sub := Term.TerminalAccessedEvent.Subscribe(OnClassTerminalAccessed)
            set NewSubs += array{Sub}
        set TerminalSubs = NewSubs
        Log("🖥️ Linked {FoundTerminals.Length} Scene Graph Class Terminal(s).")

    CanPlayerSwitchClass<private>(Player : player)<reads>:logic =
        if (CurrentState = chrono_state.Waiting or CurrentState = chrono_state.Setup):
            return true
        if (CurrentState = chrono_state.Active and AllowClassSwitchInCombat?):
            if (State := PlayerStates[Player], State.IsActive?):
                return true
        return false

    OnClassTerminalAccessed<private>(Agent : agent):void =
        if (Player := player[Agent], C := Coordinator?):
            if (CanPlayerSwitchClass(Player)?):
                State := GetPlayerState(Player)
                C.UIManager.OpenClassSelectionModal(Player, State.ActiveClass)
            else:
                C.UIManager.ShowCyberPopup(Player, Msg_TerminalLocked, TerminalLockedPopupColor, 2.5)

    RequestSelectClass<public>(Player : player, SelectedClass : player_class):void =
        if (not CanPlayerSwitchClass(Player)?):
            if (C := Coordinator?):
                C.UIManager.ShowCyberPopup(Player, Msg_TerminalLocked, TerminalLockedPopupColor, 2.5)
            return

        if (Agent := agent[Player]):
            SelectPlayerClass(Agent, SelectedClass)

    InitializeSinglePlayerForRound(Player : player):void=
        if (C := Coordinator?):
            C.DataManager.InitializePlayer(Player)
            C.UIManager.CleanupPlayerUI(Player)
            InventoryRemover.Remove(Player)
            
            if (Agent := agent[Player]) then DefaultClassSelector.ChangeClass(Agent)
            C.UIManager.HideClassUI(Player)
            
            BaseTime : float = 180.0
            
            State := GetPlayerState(Player)
            if (not State.IsActive?):
                set ActivePlayers += 1
                set RoundParticipantCount += 1

            set State.MaxTime = BaseTime
            set State.CurrentTime = BaseTime
            set State.IsActive = true
            set State.LastDamagedBy = false
            set State.LastDamagedTime = 0.0
            set State.HasRoundLoadout = false
            set State.IsLowTimeWarningPlaying = false
            C.UIManager.SetLowTimeWarningUI(Player, false)
            LowTimeAudio.Stop(Player)

            set State.RoundTimeGained = 0.0
            set State.RoundTimeLost = 0.0
            set State.TimeSurvived = 0.0
            set State.RoundEliminations = 0
            
            C.UIManager.SetupPlayerUI(Player, BaseTime)
            SubscribeToPlayer(Player)

            if (not State.HasRoundLoadout?):
                set State.HasRoundLoadout = true
                C.LoadoutManager.GrantLoadout(Player)

            if (State.ActiveClass <> player_class.None, Agent := agent[Player]):
                SelectPlayerClass(Agent, State.ActiveClass)

    SubscribeToPlayer(Player: player):void=
        if (Char := Player.GetFortCharacter[]):
            State := GetPlayerState(Player)
            if (OldDam := State.DamageSub?) then OldDam.Cancel()
            if (OldElim := State.ElimSub?) then OldElim.Cancel()
            
            NewDamageSub := Char.DamagedEvent().Subscribe(OnPlayerDamaged)
            NewElimSub := Char.EliminatedEvent().Subscribe(OnPlayerEliminated)
            
            set State.DamageSub = option{NewDamageSub}
            set State.ElimSub = option{NewElimSub}

    SelectPlayerClass(Agent : agent, SelectedClass : player_class):void=
        case(SelectedClass):
            player_class.Phantom => GlobalPhantomSelector.ChangeClass(Agent)
            player_class.Juggernaut => GlobalJuggernautSelector.ChangeClass(Agent)
            player_class.Netrunner => GlobalNetrunnerSelector.ChangeClass(Agent)
            player_class.ChronoLeech => GlobalLeechSelector.ChangeClass(Agent)
            _ => DefaultClassSelector.ChangeClass(Agent)

        if (P := player[Agent]):
            State := GetPlayerState(P)
            set State.ActiveClass = SelectedClass
            if (C := Coordinator?):
                if (SelectedClass <> player_class.None):
                    C.UIManager.ShowClassUI(P, GetClassBannerTitle(SelectedClass), GetClassDescription(SelectedClass))
                else:
                    C.UIManager.HideClassUI(P)
                    C.UIManager.ShowCyberPopup(P, Msg_ClassCleared, ClassResetPopupColor, 2.0)

    OnPlayerJoined(Player: player):void=
        Log("👋 OnPlayerJoined Triggered.")
        if (C := Coordinator?):
            C.DataManager.InitializePlayer(Player)
            if (CurrentState = chrono_state.Waiting):
                C.UIManager.SetupPlayerUI(Player, 180.0)
                C.UIManager.UpdatePhaseUI(Player, "WAITING FOR PLAYERS...", ?IsCombat := false)
                C.UIManager.HideTimeUI(Player)
            else if (CurrentState = chrono_state.Setup):
                InitializeSinglePlayerForRound(Player)
            else if (CurrentState = chrono_state.Active):
                Log("⏳ JIP Detected during Active phase. Clearing custom UI for spectator.")
                C.UIManager.ClearUIForSpectator(Player)

    OnPlayerLeft(LeavingPlayer: player):void=
        if (C := Coordinator?) then C.UIManager.CleanupPlayerUI(LeavingPlayer) 
        
        if (State := PlayerStates[LeavingPlayer]):
            if (Sub := State.DamageSub?) then Sub.Cancel()
            if (Sub := State.ElimSub?) then Sub.Cancel()
            
            if (C := Coordinator?) then C.DataManager.ForceSave(LeavingPlayer)
            
            if (State.IsActive?):
                set State.IsActive = false
                set State.CurrentTime = 0.0
                set ActivePlayers -= 1

                if (State.IsLowTimeWarningPlaying?):
                    set State.IsLowTimeWarningPlaying = false
                    LowTimeAudio.Stop(LeavingPlayer)
                    
                CheckWinCondition()

    RunCoreLoop()<suspends>:void=
        loop:
            if (not DebugSoloMode? and GetPlayspace().GetPlayers().Length < MinPlayersToStart):
                RunWaitingPhase()

            InitializeRoundSetup()
            SetupSucceeded := RunSetupPhase()
            if (SetupSucceeded?):
                RunActivePhase()
                break

    RunWaitingPhase()<suspends>:void=
        Log("⏳ ENTERING WAITING PHASE - Waiting for at least {MinPlayersToStart} players.")
        set CurrentState = chrono_state.Waiting
        set ActivePlayers = 0
        set RoundParticipantCount = 0
        set IsRoundEnding = false

        if (C := Coordinator?):
            for (Player : GetPlayspace().GetPlayers()):
                C.DataManager.InitializePlayer(Player)
                State := GetPlayerState(Player)
                set State.IsActive = false
                C.UIManager.SetupPlayerUI(Player, 180.0)
                C.UIManager.UpdatePhaseUI(Player, "WAITING FOR PLAYERS...", ?IsCombat := false)
                C.UIManager.HideTimeUI(Player)

        loop:
            Sleep(1.0)
            if (DebugSoloMode? or GetPlayspace().GetPlayers().Length >= MinPlayersToStart):
                break

    InitializeRoundSetup():void=
        Log("🏁 INITIALIZING NATIVE ROUND SETUP")
        set CurrentState = chrono_state.Setup
        set ActivePlayers = 0
        set RoundParticipantCount = 0
        set IsRoundEnding = false
        
        if (C := Coordinator?):
            C.TimeCoreManager.ResetCore()
            C.SonarManager.StopSonar()

        for (Player : GetPlayspace().GetPlayers()):
            InitializeSinglePlayerForRound(Player)

    RunSetupPhase()<suspends>:logic=
        var SetupCountdown : float = 15.0
        loop:
            if (CurrentState = chrono_state.Ended) then return false
            if (not DebugSoloMode? and ActivePlayers < MinPlayersToStart):
                Log("⚠️ Player count dropped below minimum during Setup. Returning to Waiting.")
                return false
            if (SetupCountdown <= 0.0) then break

            for (Player : GetPlayspace().GetPlayers(), C := Coordinator?):
                if (State := PlayerStates[Player], State.IsActive?):
                    C.UIManager.UpdatePhaseUI(Player, "PREPARE FOR BATTLE", ?IsCombat := false)
                    C.UIManager.UpdateTimeUI(Player, SetupCountdown)
            Sleep(1.0)
            set SetupCountdown -= 1.0
        return true

    RunActivePhase()<suspends>:void=
        set CurrentState = chrono_state.Active
        set RoundStartTime = GetSimulationElapsedTime()
        set CurrentStormPhase = 0
        
        if (ActivePlayers = 0 or (ActivePlayers = 1 and not DebugSoloMode?)):
            CheckWinCondition()
            return

        if (OldStorm := StormPhaseSub?) then OldStorm.Cancel()
        NewStormSub := StormController.PhaseEndedEvent.Subscribe(OnStormPhaseEnded)
        set StormPhaseSub = option{NewStormSub}
        
        for (Player : GetPlayspace().GetPlayers(), C := Coordinator?):
            if (not AllowClassSwitchInCombat?):
                C.UIManager.CloseClassSelectionModal(Player)
            if (State := PlayerStates[Player], State.IsActive?):
                C.UIManager.UpdatePhaseUI(Player, "STEAL TIME TO SURVIVE!", ?IsCombat := true)
                C.UIManager.UpdateTimeUI(Player, State.CurrentTime)
                            
        StormController.GenerateStorm() 
        if (C := Coordinator?) then C.SonarManager.StartSonar()
        spawn{ DelayedCoreFirstSpawn() }
        RunTimeTickLoop()

    DelayedCoreFirstSpawn()<suspends>:void=
        Sleep(15.0)
        if (CurrentState = chrono_state.Active, C := Coordinator?):
            C.TimeCoreManager.SpawnCore()
            
    OnStormPhaseEnded():void=
        set CurrentStormPhase += 1
        Log("🌪️ Storm Phase Ended! Current Phase is now: {CurrentStormPhase}")
        if (CurrentStormPhase = FinalStormPhase - 1):
            Log("☠️ SUDDEN DEATH TRIGGERED! UI updating to EXTREME TIME DRAIN.")

    CheckWinCondition():void=
        if (CurrentState <> chrono_state.Active):
            return

        var ShouldEnd : logic = false
        if (ActivePlayers <= 0):
            set ShouldEnd = true
        else if (ActivePlayers = 1):
            if (not DebugSoloMode? or RoundParticipantCount > 1):
                set ShouldEnd = true

        if:
            ShouldEnd?
            not IsRoundEnding?
            C := Coordinator?
        then:
            set IsRoundEnding = true
            set CurrentState = chrono_state.Ended
            C.SonarManager.StopSonar()
            
            var RoundWinner : ?player = false
            if (RoundParticipantCount > 1 or DebugSoloMode?):
                for (Player : GetPlayspace().GetPlayers(), State := PlayerStates[Player], State.IsActive?):
                    C.DataManager.AddWin(Player)
                    set RoundWinner = option{Player}
            
            var PlayerDataList : []summary_player_data = array{}
            for (Player : GetPlayspace().GetPlayers(), State := PlayerStates[Player]): 
                ClassStr := GetClassDisplayName(State.ActiveClass)
                
                var FinalSurvived : float = State.TimeSurvived
                if (State.IsActive?) then set FinalSurvived = GetSimulationElapsedTime() - RoundStartTime
                
                NewData := summary_player_data:
                    Player := Player
                    PlayerName := "" 
                    ClassName := ClassStr
                    TimeGained := State.RoundTimeGained
                    TimeSurvived := FinalSurvived
                    Eliminations := State.RoundEliminations
                
                set PlayerDataList += array{NewData}
            
            SortedRemainingPlayers := QuickSortPlayerData(PlayerDataList)
            var FinalSortedList : []summary_player_data = array{}
            
            if (W := RoundWinner?):
                var WinnerData : ?summary_player_data = false
                var TempRemaining : []summary_player_data = array{}
                for (Data : SortedRemainingPlayers):
                    if (Data.Player = W):
                        set WinnerData = option{Data}
                    else:
                        set TempRemaining += array{Data}
                
                if (WD := WinnerData?):
                    set FinalSortedList = array{WD} + TempRemaining
                else:
                    set FinalSortedList = SortedRemainingPlayers
            else:
                set FinalSortedList = SortedRemainingPlayers
            
            spawn{ RunEndGameSequence(RoundWinner, FinalSortedList) }

    RunEndGameSequence(Winner: ?player, SortedList: []summary_player_data)<suspends>:void=
        VictorySlomoAnim.Play() 
        
        if (C := Coordinator?):
            for (P : GetPlayspace().GetPlayers()):

                State := GetPlayerState(P)
                if (State.IsLowTimeWarningPlaying?):
                    set State.IsLowTimeWarningPlaying = false
                    LowTimeAudio.Stop(P)
                    C.UIManager.SetLowTimeWarningUI(P, false)

                C.UIManager.ClearCombatUIForEndGame(P)
                var IsWinner : logic = false
                if (W := Winner?, P = W):
                    set IsWinner = true

                C.UIManager.ShowResultScreen(P, IsWinner)

        Sleep(3.5) 
        
        if (C := Coordinator?):
            for (P : GetPlayspace().GetPlayers()):
                C.UIManager.HideResultScreen(P)
                C.UIManager.ShowMatchSummaryScreen(P, Winner, SortedList)

        Sleep(5.0)
        if (W := Winner?) then EndRoundDevice.Activate(W) 
        else if (P := GetPlayspace().GetPlayers()[0]) then EndRoundDevice.Activate(P)
        Sleep(10.0)
        if (P := GetPlayspace().GetPlayers()[0]) then EndRoundDevice.Activate(P)

    QuickSortPlayerData(InputArray : []summary_player_data) : []summary_player_data =
        if (InputArray.Length <= 1) then return InputArray
        if (Pivot := InputArray[0]):
            var Less : []summary_player_data = array{}
            var Greater : []summary_player_data = array{}
            for (Index -> Element : InputArray):
                if (Index <> 0):
                    if (Element.TimeGained >= Pivot.TimeGained):
                        set Greater += array{Element}
                    else:
                        set Less += array{Element}
            return QuickSortPlayerData(Greater) + array{Pivot} + QuickSortPlayerData(Less)
        else:
            return InputArray

    OnPlayerDamaged(Result : damage_result):void=
        if (CurrentState <> chrono_state.Active) then return
        
        if (VictimChar := fort_character[Result.Target]):
            if:
                VictimAgent := VictimChar.GetAgent[]
                VictimPlayer := player[VictimAgent]
                VictimState := PlayerStates[VictimPlayer]
                VictimState.IsActive?
            then:
                Damage := Result.Amount
                if (Damage >= 10000.0) then return 
                
                var IsEnvironmental : logic = true
                if:
                    Instigator := Result.Instigator?
                    AttackerAgent := Instigator.GetInstigatorAgent[]
                    Attacker := player[AttackerAgent]
                    Attacker <> VictimPlayer
                    AttackerState := PlayerStates[Attacker]
                    AttackerState.IsActive?
                then:
                    set IsEnvironmental = false
                    set VictimState.LastDamagedBy = option{Attacker}
                    set VictimState.LastDamagedTime = GetSimulationElapsedTime()
                    
                    var LeechMultiplier : float = 1.0
                    var JuggernautReduction : float = 1.0
                    if (AttackerState.ActiveClass = player_class.ChronoLeech) then set LeechMultiplier = 1.5
                    if (VictimState.ActiveClass = player_class.Juggernaut) then set JuggernautReduction = 0.7
                    
                    BaseTimeTransfer := Damage / 10.0
                    TimeTransfer := BaseTimeTransfer * LeechMultiplier * JuggernautReduction
                    var ActualTransfer : float = TimeTransfer
                    
                    if (VictimState.CurrentTime < TimeTransfer) then set ActualTransfer = VictimState.CurrentTime
                    
                    var NewAttackerTime : float = AttackerState.CurrentTime + ActualTransfer
                    var NewVictimTime : float = VictimState.CurrentTime - ActualTransfer
                    
                    if (NewAttackerTime > AttackerState.MaxTime) then set NewAttackerTime = AttackerState.MaxTime
                    
                    set VictimState.CurrentTime = NewVictimTime
                    set AttackerState.CurrentTime = NewAttackerTime
                    
                    set AttackerState.RoundTimeGained += ActualTransfer
                    set VictimState.RoundTimeLost += ActualTransfer
                    
                    if (C := Coordinator?):
                        C.UIManager.CloseClassSelectionModal(VictimPlayer)
                        C.DataManager.AddStolenTime(Attacker, ActualTransfer)
                        C.UIManager.ShowTimeStealPopup(Attacker, VictimPlayer, ActualTransfer)
                        C.UIManager.UpdateTimeUI(VictimPlayer, NewVictimTime)
                        
                    if (NewVictimTime <= 0.0) then HandlePlayerDefeat(VictimPlayer)
                
                if (IsEnvironmental = true):
                    var StormMultiplier : float = 1.0
                    var JuggernautReduction : float = 1.0
                    if (VictimState.ActiveClass = player_class.ChronoLeech) then set StormMultiplier = 2.0
                    if (VictimState.ActiveClass = player_class.Juggernaut) then set JuggernautReduction = 0.7
                    
                    var RawTimeLost : float = Damage / 100.0 
                    if (Damage = 150.0):
                        set RawTimeLost = 10.0
                        Log("⚠️ ENGINE BUG DETECTED: Terminal Velocity Fall (150.0)! Forcing 10s Penalty.")

                    var FinalTransfer : float = RawTimeLost * StormMultiplier * JuggernautReduction
                    if (FinalTransfer > 10.0) then set FinalTransfer = 10.0

                    NewTime := VictimState.CurrentTime - FinalTransfer
                    set VictimState.CurrentTime = NewTime
                    set VictimState.RoundTimeLost += FinalTransfer
                        
                    if (C := Coordinator?) then C.UIManager.UpdateTimeUI(VictimPlayer, NewTime)
                    if (NewTime <= 0.0) then HandlePlayerDefeat(VictimPlayer)

    OnPlayerEliminated(Result : elimination_result):void=
        if (CurrentState <> chrono_state.Active) then return

        if:
            Victim := player[Result.EliminatedCharacter.GetAgent[]]
            VictimState := PlayerStates[Victim]
            VictimState.IsActive?
        then:
            var RemainingVictimTime : float = VictimState.CurrentTime
            if (RemainingVictimTime < 0.0) then set RemainingVictimTime = 0.0

            var Killer : ?player = false
            if:
                Instigator := Result.EliminatingCharacter?
                Attacker := player[Instigator.GetAgent[]]
                Attacker <> Victim
                AttackerState := PlayerStates[Attacker]
                AttackerState.IsActive?
            then:
                set Killer = option{Attacker}
            else if:
                LastAtt := VictimState.LastDamagedBy?
                (GetSimulationElapsedTime() - VictimState.LastDamagedTime) <= 15.0
                LastAttState := PlayerStates[LastAtt]
                LastAttState.IsActive?
            then:
                set Killer = option{LastAtt}
                
            var EliminationBonus : float = 15.0
            if (ActualKiller := Killer?, AttackerState := PlayerStates[ActualKiller]):
                if (AttackerState.ActiveClass = player_class.ChronoLeech):
                    set EliminationBonus = 22.5

                var NewAttackerTime : float = AttackerState.CurrentTime + EliminationBonus
                if (NewAttackerTime > AttackerState.MaxTime) then set NewAttackerTime = AttackerState.MaxTime
                
                set AttackerState.CurrentTime = NewAttackerTime
                set AttackerState.RoundTimeGained += EliminationBonus
                set AttackerState.RoundEliminations += 1
                    
                if (C := Coordinator?):
                    C.DataManager.AddStolenTime(ActualKiller, EliminationBonus)
                    C.DataManager.AddElimination(ActualKiller)

            set VictimState.RoundTimeLost += RemainingVictimTime
                    
            if (VictimState.IsLowTimeWarningPlaying?):
                set VictimState.IsLowTimeWarningPlaying = false
                LowTimeAudio.Stop(Victim)
                if (C := Coordinator?) then C.UIManager.SetLowTimeWarningUI(Victim, false)

            if (DamSub := VictimState.DamageSub?):
                DamSub.Cancel()
                set VictimState.DamageSub = false
            
            if (ElimSub := VictimState.ElimSub?):
                ElimSub.Cancel()
                set VictimState.ElimSub = false

            set VictimState.IsActive = false
            set VictimState.CurrentTime = 0.0
            set VictimState.LastDamagedBy = false 
            set ActivePlayers -= 1
            
            CheckWinCondition()

            if (not IsRoundEnding?):
                spawn{ HandleVictimSpectatorTransition(Victim) }
                
            if (ActualKiller := Killer?, C := Coordinator?, VictimAgent := agent[Victim]):
                var ShowBonus : logic = true
                if (IsRoundEnding?) then set ShowBonus = false
                C.UIManager.ShowEliminationFeed(ActualKiller, VictimAgent, EliminationBonus, ShowBonus)

    RunTimeTickLoop()<suspends>:void=
        var LastTickTime : float = GetSimulationElapsedTime()
        
        loop:
            Sleep(0.25)
            if (CurrentState = chrono_state.Ended) then break
            
            if (CurrentState = chrono_state.Active, C := Coordinator?):
                CurrentTime := GetSimulationElapsedTime()
                DeltaTime := CurrentTime - LastTickTime
                set LastTickTime = CurrentTime
                
                var IsSuddenDeath : logic = false
                if (CurrentStormPhase >= (FinalStormPhase - 1)):
                    set IsSuddenDeath = true
                
                for (Player : GetPlayspace().GetPlayers(), State := PlayerStates[Player], State.IsActive?):
                    if (IsSuddenDeath?):
                        C.UIManager.UpdatePhaseUI(Player, "☠️ EXTREME TIME DRAIN (-10S) ☠️", ?IsCombat := true)
                    
                    var ActualDrain : float = DeltaTime 
                    if (State.ActiveClass = player_class.Juggernaut):
                        set ActualDrain = DeltaTime * 0.7
                    else if (State.ActiveClass = player_class.ChronoLeech):
                        if ((CurrentTime - State.LastDamagedTime) >= 5.0 and State.CurrentTime < State.MaxTime):
                            set ActualDrain = DeltaTime * 0.65
                    if (IsSuddenDeath?) then set ActualDrain *= 10.0 
                    
                    set State.CurrentTime -= ActualDrain
                    C.UIManager.UpdateTimeUI(Player, State.CurrentTime)
                    
                    if (State.CurrentTime <= 10.0 and State.CurrentTime > 0.0):
                        if (not State.IsLowTimeWarningPlaying?):
                            set State.IsLowTimeWarningPlaying = true
                            LowTimeAudio.Play(Player)
                    else:
                        if (State.IsLowTimeWarningPlaying?):
                            set State.IsLowTimeWarningPlaying = false
                            LowTimeAudio.Stop(Player)

                    if (State.CurrentTime <= 0.0):
                        HandlePlayerDefeat(Player)

    HandlePlayerDefeat(Victim : player):void=
        if (State := PlayerStates[Victim]):
            if (not State.IsActive?) then return 
            
            set State.TimeSurvived = GetSimulationElapsedTime() - RoundStartTime

            if (State.IsLowTimeWarningPlaying?):
                set State.IsLowTimeWarningPlaying = false
                LowTimeAudio.Stop(Victim)

        if (Char := Victim.GetFortCharacter[]) then Char.Damage(50000.0)

    HandleVictimSpectatorTransition(Victim : player)<suspends>:void=
        if (C := Coordinator?):
            C.UIManager.ShowDeathPopup(Victim)
            Sleep(3.5)
            if (not IsRoundEnding?):
                C.UIManager.ClearUIForSpectator(Victim)

    OnPlayerSpawned(Agent : agent):void=
        Log("🚀 DEBUG: OnPlayerSpawned Fired for Player!")
        if (Player := player[Agent], C := Coordinator?):
            if (State := PlayerStates[Player], State.IsActive?):
                SubscribeToPlayer(Player)
                if (not State.HasRoundLoadout?):
                    set State.HasRoundLoadout = true
                    C.LoadoutManager.GrantLoadout(Player)
            else if (CurrentState = chrono_state.Setup):
                InitializeSinglePlayerForRound(Player)
            else:
                Log("👁️ Spectator spawned during Active/Ended phase - blocking loadout.")

    GrantTimeCoreBonus<public>(Player : player, BonusAmount : float):void=
        if (CurrentState <> chrono_state.Active) then return
        
        State := GetPlayerState(Player)
        if (not State.IsActive?) then return

        var NewTime : float = State.CurrentTime + BonusAmount
        if (NewTime > State.MaxTime) then set NewTime = State.MaxTime

        set State.CurrentTime = NewTime
        set State.RoundTimeGained += BonusAmount
        
        if (C := Coordinator?):
            C.UIManager.UpdateTimeUI(Player, NewTime)
            C.UIManager.ShowDirectTimeGainPopup(Player, BonusAmount)
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Simulation }
using { /Verse.org/Colors }
using { /Fortnite.com/Devices }
using { /Verse.org/Concurrency }

popup_style<public> := enum:
    Neutral
    Positive
    Negative

highlighted_ui_target := enum:
    None
    Phantom
    Juggernaut
    Netrunner
    ChronoLeech
    Reset
    Exit

DefaultCyberMessage<localizes> : message = ""

class_modal_listener := class:
    Player : player
    Manager : ui_manager
    Modal : Chrono_Collapse.GameUI.WBP_ClassSelection
    var CurrentHighlight : highlighted_ui_target = highlighted_ui_target.None

    OnPhantom():void = Manager.HandleClassModalSelection(Player, player_class.Phantom)
    OnJuggernaut():void = Manager.HandleClassModalSelection(Player, player_class.Juggernaut)
    OnNetrunner():void = Manager.HandleClassModalSelection(Player, player_class.Netrunner)
    OnChronoLeech():void = Manager.HandleClassModalSelection(Player, player_class.ChronoLeech)
    OnReset():void = Manager.HandleClassModalSelection(Player, player_class.None)
    OnExit():void = Manager.CloseClassSelectionModal(Player)

    OnHighlightPhantom():void = SetHighlight(highlighted_ui_target.Phantom)
    OnUnhighlightPhantom():void = ClearHighlight(highlighted_ui_target.Phantom)

    OnHighlightJuggernaut():void = SetHighlight(highlighted_ui_target.Juggernaut)
    OnUnhighlightJuggernaut():void = ClearHighlight(highlighted_ui_target.Juggernaut)

    OnHighlightNetrunner():void = SetHighlight(highlighted_ui_target.Netrunner)
    OnUnhighlightNetrunner():void = ClearHighlight(highlighted_ui_target.Netrunner)

    OnHighlightChronoLeech():void = SetHighlight(highlighted_ui_target.ChronoLeech)
    OnUnhighlightChronoLeech():void = ClearHighlight(highlighted_ui_target.ChronoLeech)

    OnHighlightReset():void = SetHighlight(highlighted_ui_target.Reset)
    OnUnhighlightReset():void = ClearHighlight(highlighted_ui_target.Reset)

    OnHighlightExit():void = SetHighlight(highlighted_ui_target.Exit)
    OnUnhighlightExit():void = ClearHighlight(highlighted_ui_target.Exit)

    SetHighlight(Target : highlighted_ui_target):void =
        if (CurrentHighlight <> Target):
            set CurrentHighlight = Target
            Manager.PlayHighlightSound(Player)
            RefreshVisuals()

    ClearHighlight(Target : highlighted_ui_target):void =
        if (CurrentHighlight = Target):
            set CurrentHighlight = highlighted_ui_target.None
            RefreshVisuals()

    RefreshVisuals():void =
        IsAnyCardHovered : logic =
            if:
                CurrentHighlight = highlighted_ui_target.Phantom or
                CurrentHighlight = highlighted_ui_target.Juggernaut or
                CurrentHighlight = highlighted_ui_target.Netrunner or
                CurrentHighlight = highlighted_ui_target.ChronoLeech
            then:
                true
            else:
                false

        # 1. Neon Hover Frame Opacity
        set Modal.PhantomHoverOpacity = if (CurrentHighlight = highlighted_ui_target.Phantom) then 1.0 else 0.0
        set Modal.JuggernautHoverOpacity = if (CurrentHighlight = highlighted_ui_target.Juggernaut) then 1.0 else 0.0
        set Modal.NetrunnerHoverOpacity = if (CurrentHighlight = highlighted_ui_target.Netrunner) then 1.0 else 0.0
        set Modal.ChronoLeechHoverOpacity = if (CurrentHighlight = highlighted_ui_target.ChronoLeech) then 1.0 else 0.0
        set Modal.ResetHoverOpacity = if (CurrentHighlight = highlighted_ui_target.Reset) then 1.0 else 0.0
        set Modal.ExitHoverOpacity = if (CurrentHighlight = highlighted_ui_target.Exit) then 1.0 else 0.0

        # 2. Focus Dim on Non-Hovered Cards
        DimOpacity : float = 0.72
        set Modal.PhantomCardOpacity = if (IsAnyCardHovered? and CurrentHighlight <> highlighted_ui_target.Phantom) then DimOpacity else 1.0
        set Modal.JuggernautCardOpacity = if (IsAnyCardHovered? and CurrentHighlight <> highlighted_ui_target.Juggernaut) then DimOpacity else 1.0
        set Modal.NetrunnerCardOpacity_ = if (IsAnyCardHovered? and CurrentHighlight <> highlighted_ui_target.Netrunner) then DimOpacity else 1.0
        set Modal.ChronoLeechCardOpacity = if (IsAnyCardHovered? and CurrentHighlight <> highlighted_ui_target.ChronoLeech) then DimOpacity else 1.0

        # 3. Hover Pop Scale
        CardHoverScale : float = 1.045
        BtnHoverScale : float = 1.05
        set Modal.PhantomCardScale = if (CurrentHighlight = highlighted_ui_target.Phantom) then CardHoverScale else 1.0
        set Modal.JuggernautCardScale = if (CurrentHighlight = highlighted_ui_target.Juggernaut) then CardHoverScale else 1.0
        set Modal.NetrunnerCardScale = if (CurrentHighlight = highlighted_ui_target.Netrunner) then CardHoverScale else 1.0
        set Modal.ChronoLeechCardScale = if (CurrentHighlight = highlighted_ui_target.ChronoLeech) then CardHoverScale else 1.0
        set Modal.ResetBtnScale = if (CurrentHighlight = highlighted_ui_target.Reset) then BtnHoverScale else 1.0
        set Modal.ExitBtnScale = if (CurrentHighlight = highlighted_ui_target.Exit) then BtnHoverScale else 1.0
        
ui_player_state := class:
    var LastDisplayTime : int = -1
    var LastDangerState : logic = false

    var MainHUD : ?Chrono_Collapse.GameUI.WBP_TimeHUD = false
    var SummaryHUD : ?canvas = false
    var ResultHUD : ?canvas = false
    var ClassHUD : ?Chrono_Collapse.GameUI.WBP_ClassInfo = false

    var ClassSelectionModal : ?Chrono_Collapse.GameUI.WBP_ClassSelection = false
    var ClassModalSubs : []cancelable = array{}
    
    var CyberPopupWBP : ?Chrono_Collapse.GameUI.WBP_CyberPopup = false
    var CyberPopupVersion : int = 0
    
    var ElimPopupVersion : int = 0
    var TimeGainPopupVersion : int = 0
    var TimeGainAnimVersion : int = 0
    var LastTimeStealAnimTime : float = -10.0
    var ClassPopupVersion : int = 0
    
    var AccumulatedTimeGained : float = 0.0
    var LastDamagedEnemy : ?player = false

ui_manager := class(creative_device):
    var Coordinator : ?game_coordinator = false
    Log(Str: string):void = PrintLog(Str, ?Channel := log_channel.UIManager)

    var PlayerStates : weak_map(player, ui_player_state) = map{}

    @editable DeathPopupColor : color = color{R := 1.0, G := 0.08, B := 0.08}
    @editable UIHighlightAudio : ?audio_player_device = false

    GetPlayerState(Player : player) : ui_player_state =
        if (State := PlayerStates[Player]) then return State
        NewState := ui_player_state{}
        if (set PlayerStates[Player] = NewState){}
        return NewState

    StringToMessage<localizes>(StringValue : string) : message = "{StringValue}"
    Msg_OperatorName<localizes>(TargetAgent: agent) : message = "{TargetAgent}"
    Msg_WinnerName<localizes>(TargetAgent: agent) : message = "CHRONO VICTORY: {TargetAgent}"

    PlayHighlightSound<public>(Player : player):void =
        if (Audio := UIHighlightAudio?):
            Audio.Play(Player)

    OpenClassSelectionModal<public>(Player : player, CurrentClass : player_class):void =
        CloseClassSelectionModal(Player)
        State := GetPlayerState(Player)

        if (PlayerUI := GetPlayerUI[Player]):
            Modal := Chrono_Collapse.GameUI.WBP_ClassSelection{}
            StatusStr := "CURRENT PROTOCOL: {GetClassDisplayName(CurrentClass)}"
            set Modal.ActiveClassText = StringToMessage(StatusStr)

            set Modal.PhantomHoverOpacity = 0.0
            set Modal.JuggernautHoverOpacity = 0.0
            set Modal.NetrunnerHoverOpacity = 0.0
            set Modal.ChronoLeechHoverOpacity = 0.0
            set Modal.ResetHoverOpacity = 0.0
            set Modal.ExitHoverOpacity = 0.0

            set Modal.PhantomCardOpacity = 1.0
            set Modal.JuggernautCardOpacity = 1.0
            set Modal.NetrunnerCardOpacity_ = 1.0
            set Modal.ChronoLeechCardOpacity = 1.0

            set Modal.PhantomCardScale = 1.0
            set Modal.JuggernautCardScale = 1.0
            set Modal.NetrunnerCardScale = 1.0
            set Modal.ChronoLeechCardScale = 1.0
            set Modal.ResetBtnScale = 1.0
            set Modal.ExitBtnScale = 1.0

            Listener := class_modal_listener{Player := Player, Manager := Self, Modal := Modal}
            Subs := array:
                Modal.OnPhantomClicked.Subscribe(Listener.OnPhantom)
                Modal.OnJuggernautClicked.Subscribe(Listener.OnJuggernaut)
                Modal.OnNetrunnerClicked.Subscribe(Listener.OnNetrunner)
                Modal.OnChronoLeechClicked.Subscribe(Listener.OnChronoLeech)
                Modal.OnResetClicked.Subscribe(Listener.OnReset)
                Modal.OnExitClicked.Subscribe(Listener.OnExit)

                Modal.OnPhantomHighlighted.Subscribe(Listener.OnHighlightPhantom)
                Modal.OnPhantomUnhighlighted.Subscribe(Listener.OnUnhighlightPhantom)
                Modal.OnJuggernautHighlighted.Subscribe(Listener.OnHighlightJuggernaut)
                Modal.OnJuggernautUnhighlighted.Subscribe(Listener.OnUnhighlightJuggernaut)
                Modal.OnNetrunnerHighlighted.Subscribe(Listener.OnHighlightNetrunner)
                Modal.OnNetrunnerUnhighlighted.Subscribe(Listener.OnUnhighlightNetrunner)
                Modal.OnChronoLeechHighlighted.Subscribe(Listener.OnHighlightChronoLeech)
                Modal.OnChronoLeechUnhighlighted.Subscribe(Listener.OnUnhighlightChronoLeech)
                Modal.OnResetHighlighted.Subscribe(Listener.OnHighlightReset)
                Modal.OnResetUnhighlighted.Subscribe(Listener.OnUnhighlightReset)
                Modal.OnExitHighlighted.Subscribe(Listener.OnHighlightExit)
                Modal.OnExitUnhighlighted.Subscribe(Listener.OnUnhighlightExit)

            set State.ClassModalSubs = Subs
            set State.ClassSelectionModal = option{Modal}

            PlayerUI.AddWidget(Modal, player_ui_slot{ZOrder := 10, InputMode := ui_input_mode.All})
            Log("🖥️ Opened Class Selection Terminal for player.")

    CloseClassSelectionModal<public>(Player : player):void =
        State := GetPlayerState(Player)
        if (not State.ClassSelectionModal?):
            return

        for (Sub : State.ClassModalSubs):
            Sub.Cancel()
        set State.ClassModalSubs = array{}

        if (PlayerUI := GetPlayerUI[Player], OldModal := State.ClassSelectionModal?):
            PlayerUI.RemoveWidget(OldModal)
        set State.ClassSelectionModal = false

    HandleClassModalSelection<public>(Player : player, SelectedClass : player_class):void =
        CloseClassSelectionModal(Player)
        if (C := Coordinator?):
            C.MatchManager.RequestSelectClass(Player, SelectedClass)

    ClearAllPopups<public>(Player: player):void=
        State := GetPlayerState(Player)
        set State.CyberPopupVersion += 1
        
        if (PlayerUI := GetPlayerUI[Player], OldPopup := State.CyberPopupWBP?):
            PlayerUI.RemoveWidget(OldPopup)
            set State.CyberPopupWBP = false

    CleanupPlayerUI<public>(Player: player):void=
        Log("🗑️ CleanupPlayerUI Triggered!")
        CloseClassSelectionModal(Player)
        ClearAllPopups(Player)
        State := GetPlayerState(Player)
        if (PlayerUI := GetPlayerUI[Player]):
            if (OldHUD := State.MainHUD?) then PlayerUI.RemoveWidget(OldHUD)
            if (OldSum := State.SummaryHUD?) then PlayerUI.RemoveWidget(OldSum)
            if (OldRes := State.ResultHUD?) then PlayerUI.RemoveWidget(OldRes) 
            if (OldClass := State.ClassHUD?) then PlayerUI.RemoveWidget(OldClass)
            
        set State.MainHUD = false
        set State.SummaryHUD = false
        set State.ResultHUD = false
        set State.ClassHUD = false
        set State.LastDisplayTime = -1
        set State.LastDangerState = false
        set State.AccumulatedTimeGained = 0.0
        set State.LastDamagedEnemy = false

    SetupPlayerUI<public>(Player : player, InitialTime : float):void=
        Log("🏗️ SetupPlayerUI Triggered - Building UI!")
        State := GetPlayerState(Player)
        
        CleanupPlayerUI(Player)
        
        if (PlayerUI := GetPlayerUI[Player]):
            NewHUD := Chrono_Collapse.GameUI.WBP_TimeHUD{}
            ResetHUDTextToDefault(NewHUD, InitialTime)
            PlayerUI.AddWidget(NewHUD, player_ui_slot{ZOrder := 0})
            set State.MainHUD = option{NewHUD}

            NewPopup := Chrono_Collapse.GameUI.WBP_CyberPopup{}
            set NewPopup.VerseIsPopupVisible = false
            set NewPopup.VersePopupText = DefaultCyberMessage
            set NewPopup.VersePopupColor = NamedColors.White
            PlayerUI.AddWidget(NewPopup, player_ui_slot{ZOrder := 8})
            set State.CyberPopupWBP = option{NewPopup}

    UpdatePhaseUI<public>(Player : player, PhaseMessage : string, ?IsCombat : logic = false):void=
        State := GetPlayerState(Player)
        if (HUD := State.MainHUD?):
            set HUD.VersePhaseDirectiveText = StringToMessage(PhaseMessage)
            if (IsCombat?):
                set HUD.VerseIsLifeClockVisible = true
                set HUD.VerseIsRoundTimerVisible = false
            else:
                set HUD.VerseIsLifeClockVisible = false
                set HUD.VerseIsRoundTimerVisible = true

    UpdateTimeUI<public>(Player : player, NewTime : float):void=
        State := GetPlayerState(Player)
        if (HUD := State.MainHUD?, C := Coordinator?):
            MaxT := C.MatchManager.GetPlayerMaxTime(Player)
            var Percent : float = 0.0
            if (MaxT > 0.0) then set Percent = NewTime / MaxT
            if (Percent > 1.0) then set Percent = 1.0
            if (Percent <= 0.0) then set Percent = 0.0

            var DisplayTime : int = 0
            if (Val := Int[NewTime + 0.99]) then set DisplayTime = Val
            if (NewTime <= 0.0) then set DisplayTime = 0

            var IsDanger : logic = false
            if (NewTime <= 30.0 and NewTime > 0.0) then set IsDanger = true

            if (C.MatchManager.CurrentState = chrono_state.Active):
                set HUD.VerseLifeClockPercent = Percent

                if (DisplayTime <> State.LastDisplayTime):
                    set HUD.VerseLifeClockText = StringToMessage("{DisplayTime}")
                    set State.LastDisplayTime = DisplayTime
                
                if (IsDanger <> State.LastDangerState):
                    set HUD.VerseIsLowTime = IsDanger
                    set State.LastDangerState = IsDanger
            else:
                set HUD.VerseIsRoundTimerVisible = true 
                set HUD.VerseRoundTimerText = StringToMessage("TIME: {DisplayTime}")
                set HUD.VerseIsLifeClockVisible = false
                set HUD.VerseIsLowTime = false
                set HUD.VerseLifeClockPercent = 0.0
                
                set State.LastDisplayTime = -1 
                set State.LastDangerState = false

    ShowDeathPopup<public>(Player : player):void=
        CloseClassSelectionModal(Player)
        HideTimeUI(Player)
        State := GetPlayerState(Player)
        if (HUD := State.MainHUD?) then set HUD.VersePhaseDirectiveText = StringToMessage(" ")
        ShowCyberPopup(Player, StringToMessage("CHRONO COLLAPSED - OUT OF TIME 💀"), DeathPopupColor, 3.5)

    ShowCyberPopup<public>(Player : player, Msg : message, PopupColor : color, DisplayTime : float):void=
        State := GetPlayerState(Player)
        
        if (PopupHUD := State.CyberPopupWBP?):
            if (PopupHUD.VerseIsPopupVisible?):
                set PopupHUD.VerseIsPopupVisible = false

            set PopupHUD.VersePopupText = Msg
            set PopupHUD.VersePopupColor = PopupColor
            set PopupHUD.VerseIsPopupVisible = true
            
            set State.CyberPopupVersion += 1
            CurrentVersion : int = State.CyberPopupVersion
            
            spawn:
                HideCyberPopupRoutine(State, PopupHUD, CurrentVersion, DisplayTime)

    HideCyberPopupRoutine(State : ui_player_state, PopupHUD : Chrono_Collapse.GameUI.WBP_CyberPopup, VersionToHide : int, WaitTime : float)<suspends>:void=
        Sleep(WaitTime)
        if (State.CyberPopupVersion = VersionToHide):
            set PopupHUD.VerseIsPopupVisible = false
            set PopupHUD.VersePopupText = DefaultCyberMessage

    ResetHUDTextToDefault(HUD : Chrono_Collapse.GameUI.WBP_TimeHUD, InitialTime : float):void=
        var DisplayTime : int = 0
        if (Val := Int[InitialTime + 0.99]) then set DisplayTime = Val

        set HUD.VersePhaseDirectiveText = StringToMessage("PREPARE FOR BATTLE")
        set HUD.VerseRoundTimerText = StringToMessage("TIME: {DisplayTime}")
        set HUD.VerseIsRoundTimerVisible = true

        set HUD.VerseLifeClockText = StringToMessage("{DisplayTime}")
        set HUD.VerseLifeClockPercent = 0.0
        set HUD.VerseIsLifeClockVisible = false
        set HUD.VerseIsLowTime = false

        set HUD.VerseTimeStealText = DefaultCyberMessage
        set HUD.VerseTriggerTimeStealAnim = false

        set HUD.VerseElimVictimName = DefaultCyberMessage
        set HUD.VerseElimBonusText = DefaultCyberMessage
        set HUD.VerseIsElimBannerVisible = false

    ClearUIForSpectator<public>(Player : player):void=
        Log("👁️ ClearUIForSpectator Triggered: Removing custom HUD for spectator.")
        CleanupPlayerUI(Player)
        
    SetLowTimeWarningUI<public>(Player : player, IsWarning : logic):void=
        State := GetPlayerState(Player)
        if (HUD := State.MainHUD?):
            set HUD.VerseIsLowTime = IsWarning

    HideTimeUI<public>(Player : player):void=
        State := GetPlayerState(Player)
        if (HUD := State.MainHUD?):
            set HUD.VerseRoundTimerText = StringToMessage(" ")
            set HUD.VerseLifeClockText = StringToMessage(" ")
            set HUD.VerseLifeClockPercent = 0.0
            set HUD.VerseIsLifeClockVisible = false
            set HUD.VerseIsLowTime = false

    ShowResultScreen<public>(Player: player, IsWinner: logic):void=
        CloseClassSelectionModal(Player)
        HideTimeUI(Player)
        HideClassUI(Player)
        State := GetPlayerState(Player)
        
        if (IsWinner?, HUD := State.MainHUD?):
            set HUD.VersePhaseDirectiveText = StringToMessage(" ")
        
        if (PlayerUI := GetPlayerUI[Player]):
            if (OldRes := State.ResultHUD?) then PlayerUI.RemoveWidget(OldRes)
            
            ResultWidget := Chrono_Collapse.GameUI.WBP_ResultScreen{}
            set ResultWidget.VerseIsWinner = IsWinner
            
            ResultCanvas := canvas:
                Slots := array:
                    canvas_slot: 
                        Anchors := anchors{Minimum := vector2{X:=0.5,Y:=0.5}, Maximum := vector2{X:=0.5,Y:=0.5}}
                        Alignment := vector2{X:=0.5, Y:=0.5}
                        SizeToContent := true
                        Widget := ResultWidget

            PlayerUI.AddWidget(ResultCanvas, player_ui_slot{ZOrder := 7})
            set State.ResultHUD = option{ResultCanvas}

    HideResultScreen<public>(Player: player):void=
        State := GetPlayerState(Player)
        if (PlayerUI := GetPlayerUI[Player], OldRes := State.ResultHUD?):
            PlayerUI.RemoveWidget(OldRes)
            set State.ResultHUD = false

    ShowMatchSummaryScreen<public>(ViewingPlayer : player, Winner : ?player, SortedPlayerData : []summary_player_data):void=
        CloseClassSelectionModal(ViewingPlayer)
        HideTimeUI(ViewingPlayer)
        HideClassUI(ViewingPlayer)

        State := GetPlayerState(ViewingPlayer)
        if (HUD := State.MainHUD?) then set HUD.VersePhaseDirectiveText = StringToMessage(" ")

        if (PlayerUI := GetPlayerUI[ViewingPlayer]):
            SummaryHeader := Chrono_Collapse.GameUI.WBP_MatchSummary{}
            
            if (W := Winner?, WAgent := agent[W]):
                set SummaryHeader.VerseWinnerName = Msg_WinnerName(WAgent)
            else:
                set SummaryHeader.VerseWinnerName = StringToMessage("DRAW - NO SURVIVORS")
                
            MainStack := stack_box:
                Orientation := orientation.Vertical
                
            MainStack.AddWidget(stack_box_slot{Widget := SummaryHeader, Padding := margin{Bottom := 15.0}})
                
            for (Data : SortedPlayerData):
                if (PAgent := agent[Data.Player]):
                    RowWidget := Chrono_Collapse.GameUI.WBP_SummaryRow{}

                    set RowWidget.VersePlayerName = Msg_OperatorName(PAgent)

                    if (W := Winner?, Data.Player = W):
                        set RowWidget.VerseIsMVP = true
                    else:
                        set RowWidget.VerseIsMVP = false

                    set RowWidget.VerseClassName = StringToMessage(Data.ClassName)
                    set RowWidget.VerseEliminations = StringToMessage("{Data.Eliminations}")
                    
                    if (D_Gained := Int[Data.TimeGained + 0.5], D_Survived := Int[Data.TimeSurvived + 0.5]):
                        set RowWidget.VerseTimeGained = StringToMessage("{D_Gained} S")
                        set RowWidget.VerseTimeSurvived = StringToMessage("{D_Survived} S")
                    
                    MainStack.AddWidget(stack_box_slot{Widget := RowWidget, Padding := margin{Top := 6.0}})
            
            DarkGlassBg := color_block{DefaultColor := color{R:=0.0, G:=0.08, B:=0.15}, DefaultOpacity := 0.75} 
            
            DynamicBoard := overlay:
                Slots := array:
                    overlay_slot{Widget := DarkGlassBg, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}
                    overlay_slot{Widget := MainStack, Padding := margin{Top:=20.0, Bottom:=25.0, Left:=30.0, Right:=30.0}, HorizontalAlignment := horizontal_alignment.Fill, VerticalAlignment := vertical_alignment.Fill}

            var DynamicY : float = 0.38 
            if (SortedPlayerData.Length >= 8):
                set DynamicY = 0.50 
            else if (SortedPlayerData.Length >= 4):
                set DynamicY = 0.44 

            FinalCanvas := canvas:
                Slots := array:
                    canvas_slot: 
                        Anchors := anchors{Minimum := vector2{X:=0.0,Y:=0.0}, Maximum := vector2{X:=1.0,Y:=1.0}}
                        Widget := color_block{DefaultColor := NamedColors.Black, DefaultOpacity := 0.15}
                    canvas_slot: 
                        Anchors := anchors{Minimum := vector2{X:=0.5, Y:=DynamicY}, Maximum := vector2{X:=0.5, Y:=DynamicY}}
                        Alignment := vector2{X:=0.5, Y:=0.5}
                        SizeToContent := true
                        Widget := DynamicBoard

            PlayerUI.AddWidget(FinalCanvas, player_ui_slot{ZOrder := 5})
            set State.SummaryHUD = option{FinalCanvas}

    ShowSpectatorUI<public>(Player : player, PhaseMsg : string):void=
        Log("👁️ ShowSpectatorUI Triggered: {PhaseMsg}")
        HideTimeUI(Player)
        State := GetPlayerState(Player)
        if (HUD := State.MainHUD?):
            set HUD.VersePhaseDirectiveText = StringToMessage(" ")

    ShowClassUI<public>(Player: player, ClassName: string, ClassDesc: string):void=
        State := GetPlayerState(Player)
        if (PlayerUI := GetPlayerUI[Player]):
            if (OldHUD := State.ClassHUD?) then PlayerUI.RemoveWidget(OldHUD)
            
            NewHUD := Chrono_Collapse.GameUI.WBP_ClassInfo{}
            
            set NewHUD.VerseClassName = StringToMessage(ClassName)
            set NewHUD.VerseClassDesc = StringToMessage(ClassDesc)
            set NewHUD.VerseIsDescVisible = true
            
            PlayerUI.AddWidget(NewHUD, player_ui_slot{ZOrder := 1})
            set State.ClassHUD = option{NewHUD}
            
            set State.ClassPopupVersion += 1
            CurrentVersion := State.ClassPopupVersion
            spawn{ HideClassDescTask(Player, CurrentVersion) }

    HideClassDescTask(Player: player, TaskVersion: int)<suspends>:void=
        Sleep(5.0)
        State := GetPlayerState(Player)
        if (TaskVersion = State.ClassPopupVersion, HUD := State.ClassHUD?):
            set HUD.VerseIsDescVisible = false

    HideClassUI<public>(Player: player):void=
        State := GetPlayerState(Player)
        if (PlayerUI := GetPlayerUI[Player], OldHUD := State.ClassHUD?):
            PlayerUI.RemoveWidget(OldHUD)
            set State.ClassHUD = false

    ShowTimeStealPopup<public>(Player: player, Victim: player, Amount: float):void=
        if (Amount <= 0.0) then return

        State := GetPlayerState(Player)
        var CurrentTotal : float = Amount
        
        if (PrevVictim := State.LastDamagedEnemy?, PrevVictim = Victim):
            set CurrentTotal += State.AccumulatedTimeGained
            
        set State.LastDamagedEnemy = option{Victim}
        set State.AccumulatedTimeGained = CurrentTotal

        set State.TimeGainPopupVersion += 1
        CurrentVersion := State.TimeGainPopupVersion

        if (HUD := State.MainHUD?):
            var DisplayAmount : int = 1
            if (Rounded := Int[CurrentTotal + 0.5], Rounded > 1) then set DisplayAmount = Rounded
            set HUD.VerseTimeStealText = StringToMessage("+{DisplayAmount}s")
            
            Now := GetSimulationElapsedTime()
            if ((Now - State.LastTimeStealAnimTime) >= 0.35):
                set State.LastTimeStealAnimTime = Now
                set State.TimeGainAnimVersion += 1
                AnimVersion := State.TimeGainAnimVersion
                spawn{ TriggerTimePopAnim(State, HUD, AnimVersion) }
        
        spawn{ ResetPopupTask(Player, CurrentVersion) }

    ShowDirectTimeGainPopup<public>(Player: player, Amount: float):void=
        if (Amount <= 0.0) then return

        State := GetPlayerState(Player)
        set State.AccumulatedTimeGained = 0.0
        set State.LastDamagedEnemy = false

        set State.TimeGainPopupVersion += 1
        CurrentVersion := State.TimeGainPopupVersion

        if (HUD := State.MainHUD?):
            var DisplayAmount : int = 1
            if (Rounded := Int[Amount + 0.5], Rounded > 1) then set DisplayAmount = Rounded
            set HUD.VerseTimeStealText = StringToMessage("+{DisplayAmount}s")

            set State.LastTimeStealAnimTime = GetSimulationElapsedTime()
            set State.TimeGainAnimVersion += 1
            AnimVersion := State.TimeGainAnimVersion
            spawn{ TriggerTimePopAnim(State, HUD, AnimVersion) }

        spawn{ ResetPopupTask(Player, CurrentVersion) }
        
    TriggerTimePopAnim(State : ui_player_state, HUD : Chrono_Collapse.GameUI.WBP_TimeHUD, AnimVersion : int)<suspends>:void=
        set HUD.VerseTriggerTimeStealAnim = true
        Sleep(0.05)
        if (State.TimeGainAnimVersion = AnimVersion):
            set HUD.VerseTriggerTimeStealAnim = false

    ResetPopupTask(Player: player, TaskVersion: int)<suspends>:void=
        Sleep(1.5) 
        State := GetPlayerState(Player)
        if (TaskVersion = State.TimeGainPopupVersion):
            set State.AccumulatedTimeGained = 0.0
            set State.LastDamagedEnemy = false
            if (HUD := State.MainHUD?):
                set HUD.VerseTimeStealText = DefaultCyberMessage

    ShowEliminationFeed<public>(Player: player, VictimAgent: agent, TotalBonusAmount: float, ShowBonus: logic):void=
        State := GetPlayerState(Player)
        set State.ElimPopupVersion += 1
        CurrentVersion := State.ElimPopupVersion

        if (HUD := State.MainHUD?):
            set HUD.VerseElimVictimName = Msg_OperatorName(VictimAgent)
            set HUD.VerseIsElimBannerVisible = true
            
            if (ShowBonus?):
                var DisplayBonus : int = 15
                if (Rounded := Int[TotalBonusAmount + 0.5], Rounded > 0) then set DisplayBonus = Rounded
                set HUD.VerseElimBonusText = StringToMessage("+{DisplayBonus}s")
            else:
                set HUD.VerseElimBonusText = DefaultCyberMessage
                
        spawn{ HideEliminationFeedTask(Player, CurrentVersion) }

    HideEliminationFeedTask(Player: player, TaskVersion: int)<suspends>:void=
        Sleep(2.5)
        State := GetPlayerState(Player)
        if (TaskVersion = State.ElimPopupVersion, HUD := State.MainHUD?):
            set HUD.VerseIsElimBannerVisible = false
            set HUD.VerseElimBonusText = DefaultCyberMessage
            set HUD.VerseElimVictimName = DefaultCyberMessage

    ClearCombatUIForEndGame<public>(Player: player):void=
        State := GetPlayerState(Player)
        CloseClassSelectionModal(Player)
        ClearAllPopups(Player)
        HideTimeUI(Player)
        if (HUD := State.MainHUD?):
            set HUD.VerseTimeStealText = DefaultCyberMessage
            set HUD.VerseTriggerTimeStealAnim = false
            set HUD.VerseIsElimBannerVisible = false
            set HUD.VerseElimBonusText = DefaultCyberMessage
            set HUD.VerseElimVictimName = DefaultCyberMessage
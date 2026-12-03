using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }
using { /Verse.org/Colors }

time_core_manager := class(creative_device):

    @editable AudioPickup : audio_player_device = audio_player_device{}
    @editable AudioSpawn : audio_player_device = audio_player_device{}
    @editable PopupDurationSeconds : float = 3.0
    @editable CorePopupColor : color = color{R := 1.0, G := 0.78, B := 0.0}

    var Coordinator : ?game_coordinator = false
    var CachedCores : []chrono_core_component = array{}
    var CoreSubscriptions : []cancelable = array{}

    Msg_TimeCoreSecured<localizes>(Seconds : int) : message = "TIME CORE SECURED! +{Seconds} SEC ⚡"

    OnEnd<override>():void =
        ClearSubscriptions()

    ClearSubscriptions<private>():void =
        for (Sub : CoreSubscriptions):
            Sub.Cancel()
        set CoreSubscriptions = array{}

    GetCurrentCores<private>():[]chrono_core_component=
        var Result : []chrono_core_component = array{}
        if (SimEntity := GetSimulationEntity[]):
            for (CoreComp : SimEntity.FindDescendantComponents(chrono_core_component)):
                set Result += array{CoreComp}
        return Result

    BootManager<public>()<suspends>:void =
        ClearSubscriptions()
        var Found : []chrono_core_component = GetCurrentCores()
        if (Found.Length = 0):
            Sleep(0.0)
            set Found = GetCurrentCores()

        set CachedCores = Found
        var NewSubs : []cancelable = array{}
        for (CoreComp : CachedCores):
            SecuredSub := CoreComp.CoreSecuredEvent.Subscribe(OnCoreSecured)
            SpawnedSub := CoreComp.CoreSpawnedEvent.Subscribe(OnCoreSpawned)
            set NewSubs += array{SecuredSub, SpawnedSub}
        set CoreSubscriptions = NewSubs

        ResetCore()

    ResetCore<public>():void =
        Targets := if (CachedCores.Length > 0) then CachedCores else GetCurrentCores()
        for (CoreComp : Targets):
            CoreComp.ResetCore()

    SpawnCore<public>():void =
        if (not Coordinator?):
            return
        Targets := if (CachedCores.Length > 0) then CachedCores else GetCurrentCores()
        for (CoreComp : Targets):
            CoreComp.SpawnCore()

    OnCoreSpawned<private>():void =
        AudioSpawn.Play()

    OnCoreSecured<private>(Payload : tuple(agent, float)):void =
        Agent := Payload(0)
        BonusSeconds := Payload(1)

        AudioPickup.Play()

        if (Player := player[Agent], C := Coordinator?):
            C.MatchManager.GrantTimeCoreBonus(Player, BonusSeconds)

            var DisplaySec : int = 30
            if (Rounded := Round[BonusSeconds]):
                set DisplaySec = Rounded
            C.UIManager.ShowCyberPopup(Player, Msg_TimeCoreSecured(DisplaySec), CorePopupColor, PopupDurationSeconds)
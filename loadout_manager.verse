using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }
using { /Verse.org/Colors }

StringToLocalizedMessage<localizes>(S : string) : message = "{S}"

loadout_manager := class(creative_device):
    Log(Str: string):void = PrintLog(Str, ?Channel := log_channel.LoadoutManager)

    var Coordinator : ?game_coordinator = false

    @editable SaveTrigger : trigger_device = trigger_device{}
    @editable LoadTrigger : trigger_device = trigger_device{}
    @editable DefaultLootGranter : item_granter_device = item_granter_device{}

    @editable SavePopupColor : color = color{R := 0.0, G := 1.0, B := 0.25}
    @editable LoadPopupColor : color = color{R := 0.55, G := 0.05, B := 1.0}
    @editable NoLoadoutPopupColor : color = color{R := 1.0, G := 0.25, B := 0.0}

    var PadSubscriptions : []cancelable = array{}

    OnEnd<override>():void =
        ClearSubscriptions()

    ClearSubscriptions<private>():void =
        for (Sub : PadSubscriptions):
            Sub.Cancel()
        set PadSubscriptions = array{}

    BootManager<public>()<suspends>:void =
        BindLoadoutPads()

    BindLoadoutPads<private>()<suspends>:void =
        ClearSubscriptions()

        var FoundPads : []loadout_pad_component = array{}
        if (SimEntity := GetSimulationEntity[]):
            for (Pad : SimEntity.FindDescendantComponents(loadout_pad_component)):
                set FoundPads += array{Pad}

        if (FoundPads.Length = 0):
            Sleep(0.0)
            if (SimEntity := GetSimulationEntity[]):
                for (Pad : SimEntity.FindDescendantComponents(loadout_pad_component)):
                    set FoundPads += array{Pad}

        var NewSubs : []cancelable = array{}
        for (Pad : FoundPads):
            Sub := Pad.PadInteractedEvent.Subscribe(OnPadInteracted)
            set NewSubs += array{Sub}
        set PadSubscriptions = NewSubs

        Log("💾 Loadout Manager: Linked {FoundPads.Length} Scene Graph Loadout Pad(s).")

    OnPadInteracted<private>(Payload : tuple(agent, loadout_action)):void =
        Agent := Payload(0)
        Action := Payload(1)
        case (Action):
            loadout_action.Save => OnSavePressed(Agent)
            loadout_action.Load => OnLoadPressed(Agent)

    OnSavePressed(Agent: agent):void =
        SaveTrigger.Trigger(Agent)
        if (Player := player[Agent], C := Coordinator?):
            C.DataManager.SetSavedLoadoutFlag(Player)
            C.UIManager.ShowCyberPopup(Player, StringToLocalizedMessage("LOADOUT SAVED! 💾"), SavePopupColor, 2.5)

    OnLoadPressed(Agent: agent):void =
        if (Player := player[Agent], C := Coordinator?):
            HasSaved := C.DataManager.HasSavedLoadout(Player)
            if (HasSaved?):
                LoadTrigger.Trigger(Agent)
                C.UIManager.ShowCyberPopup(Player, StringToLocalizedMessage("LOADOUT EQUIPPED! 📂"), LoadPopupColor, 2.5)
            else:
                C.UIManager.ShowCyberPopup(Player, StringToLocalizedMessage("NO SAVED LOADOUT FOUND! ⚠️"), NoLoadoutPopupColor, 2.5)

    GrantLoadout<public>(Player: player):void =
        if (Agent := agent[Player], C := Coordinator?):
            HasSaved := C.DataManager.HasSavedLoadout(Player)
            if (HasSaved?):
                LoadTrigger.Trigger(Agent)
            else:
                DefaultLootGranter.GrantItem(Agent)
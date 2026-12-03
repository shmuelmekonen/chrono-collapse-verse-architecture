using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Fortnite.com/Devices }

loadout_action<public> := enum:
    Save
    Load

SaveLoadoutPrompt<localizes> : message = "SAVE CURRENT LOADOUT"
LoadLoadoutPrompt<localizes> : message = "EQUIP SAVED LOADOUT"

loadout_interactable<public> := class(basic_interactable_component):

    @editable
    Action<public> : loadout_action = loadout_action.Save

    InteractMessage<override>(Agent : agent)<reads><decides> : message =
        case (Action):
            loadout_action.Save => SaveLoadoutPrompt
            loadout_action.Load => LoadLoadoutPrompt

loadout_pad_component<public> := class<final_super>(component):

    @editable
    Action<public> : loadout_action = loadout_action.Save

    PadInteractedEvent<public> : event(tuple(agent, loadout_action)) = event(tuple(agent, loadout_action)){}

    var InteractSub<private> : ?cancelable = false
    var CachedSounds<private> : []sound_component = array{}

    OnBeginSimulation<override>():void =
        (super:)OnBeginSimulation()

        var FoundSounds : []sound_component = array{}
        for (Snd : Entity.FindDescendantComponents(sound_component)):
            set FoundSounds += array{Snd}
        set CachedSounds = FoundSounds

        if (InteractComp := Entity.GetComponent[interactable_component]):
            Sub := InteractComp.SucceededEvent.Subscribe(OnPadInteracted)
            set InteractSub = option{Sub}

    OnEndSimulation<override>():void =
        if (Sub := InteractSub?):
            Sub.Cancel()
        set InteractSub = false
        (super:)OnEndSimulation()

    OnPadInteracted<private>(Agent : agent):void =
        for (Snd : CachedSounds):
            Snd.Play()
        PadInteractedEvent.Signal((Agent, Action))
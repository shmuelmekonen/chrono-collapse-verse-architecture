using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }

DefaultTerminalPrompt<localizes> : message = "ACCESS CLASS PROTOCOL TERMINAL"

class_terminal_interactable<public> := class(basic_interactable_component):

    InteractMessage<override>(Agent : agent)<reads><decides> : message =
        if (TerminalComp := Entity.GetComponent[class_terminal_component]):
            TerminalComp.GetPrompt()
        else:
            ParentEntity := Entity.GetParent[]
            TerminalComp := ParentEntity.GetComponent[class_terminal_component]
            TerminalComp.GetPrompt()

class_terminal_component<public> := class<final_super>(component):

    @editable CustomPromptText<public> : string = "ACCESS CLASS PROTOCOL TERMINAL"
    @editable StartEnabled<public> : logic = true

    TerminalAccessedEvent<public> : event(agent) = event(agent){}

    TerminalPromptMsg<localizes>(Text : string) : message = "{Text}"

    var IsTerminalEnabled<private> : logic = true
    var CachedPrompt<private> : message = DefaultTerminalPrompt
    var InteractSubs<private> : []cancelable = array{}
    var CachedInteractables<private> : []interactable_component = array{}
    var CachedLights<private> : []light_component = array{}
    var CachedSounds<private> : []sound_component = array{}

    GetPrompt<public>()<reads> : message =
        CachedPrompt

    OnBeginSimulation<override>():void =
        (super:)OnBeginSimulation()
        if (CustomPromptText.Length > 0):
            set CachedPrompt = TerminalPromptMsg(CustomPromptText)

        CacheHierarchyComponents()
        BindInteractions()

        if (StartEnabled?):
            EnableTerminal()
        else:
            DisableTerminal()

    OnEndSimulation<override>():void =
        CancelSubscriptions()
        (super:)OnEndSimulation()

    CacheHierarchyComponents<private>():void =
        var FoundInteractables : []interactable_component = array{}
        if (RootInteractable := Entity.GetComponent[interactable_component]):
            set FoundInteractables += array{RootInteractable}
        for (Comp : Entity.FindDescendantComponents(interactable_component)):
            set FoundInteractables += array{Comp}
        set CachedInteractables = FoundInteractables

        var FoundLights : []light_component = array{}
        for (Comp : Entity.FindDescendantComponents(light_component)):
            set FoundLights += array{Comp}
        set CachedLights = FoundLights

        var FoundSounds : []sound_component = array{}
        for (Comp : Entity.FindDescendantComponents(sound_component)):
            set FoundSounds += array{Comp}
        set CachedSounds = FoundSounds

    BindInteractions<private>():void =
        CancelSubscriptions()
        var NewSubs : []cancelable = array{}
        for (Interactable : CachedInteractables):
            Sub := Interactable.SucceededEvent.Subscribe(OnPlayerInteract)
            set NewSubs += array{Sub}
        set InteractSubs = NewSubs

    CancelSubscriptions<private>():void =
        for (Sub : InteractSubs):
            Sub.Cancel()
        set InteractSubs = array{}

    EnableTerminal<public>():void =
        set IsTerminalEnabled = true
        for (Interactable : CachedInteractables):
            Interactable.Enable()
        for (Light : CachedLights):
            Light.Enable()

    DisableTerminal<public>():void =
        set IsTerminalEnabled = false
        for (Interactable : CachedInteractables):
            Interactable.Disable()
        for (Light : CachedLights):
            Light.Disable()

    OnPlayerInteract<private>(Agent : agent):void =
        if (not IsTerminalEnabled?):
            return
        for (Snd : CachedSounds):
            Snd.Play()
        TerminalAccessedEvent.Signal(Agent)
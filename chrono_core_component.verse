using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }
using { /Verse.org/SceneGraph/KeyframedMovement }

DefaultCorePrompt<localizes> : message = "SECURE TIME CORE"

chrono_core_interactable<public> := class(basic_interactable_component):

    InteractMessage<override>(Agent : agent)<reads><decides> : message =
        if (CoreComp := Entity.GetComponent[chrono_core_component]):
            CoreComp.GetPrompt()
        else:
            ParentEntity := Entity.GetParent[]
            CoreComp := ParentEntity.GetComponent[chrono_core_component]
            CoreComp.GetPrompt()

chrono_core_component<public> := class<final_super>(component):

    @editable TimeBonusSeconds<public> : float = 30.0
    @editable RespawnDelaySeconds<public> : float = 45.0
    @editable StartActive<public> : logic = false

    CoreSecuredEvent<public> : event(tuple(agent, float)) = event(tuple(agent, float)){}
    CoreSpawnedEvent<public> : event() = event(){}

    CorePromptMsg<localizes>(Seconds : int) : message = "SECURE TIME CORE (+{Seconds}s)"

    StateChangedEvent<private> : event() = event(){}
    var DesiredState<private> : ?logic = false
    var IsCoreActive<private> : logic = false
    var PendingRespawn<private> : logic = false
    var CachedPrompt<private> : message = DefaultCorePrompt
    var InteractSubs<private> : []cancelable = array{}

    var CachedInteractables<private> : []interactable_component = array{}
    var CachedToggleMeshes<private> : []mesh_component = array{}
    var CachedParticleSystems<private> : []particle_system_component = array{}
    var CachedLights<private> : []light_component = array{}
    var CachedSounds<private> : []sound_component = array{}

    GetPrompt<public>()<reads> : message =
        CachedPrompt

    OnBeginSimulation<override>():void =
        (super:)OnBeginSimulation()
        if (Rounded := Round[TimeBonusSeconds]):
            set CachedPrompt = CorePromptMsg(Rounded)

        CacheHierarchyComponents()
        BindInteractions()

        ShouldActivate := if (Explicit := DesiredState?) then Explicit else StartActive
        if (ShouldActivate?):
            ActivateCore()
        else:
            DeactivateCore()

    OnSimulate<override>()<suspends>:void =
        loop:
            if (PendingRespawn? and not IsCoreActive? and RespawnDelaySeconds > 0.0):
                race:
                    block:
                        Sleep(RespawnDelaySeconds)
                        if (PendingRespawn? and not IsCoreActive?):
                            set PendingRespawn = false
                            SpawnCore()
                    StateChangedEvent.Await()
            else:
                StateChangedEvent.Await()

    OnEndSimulation<override>():void =
        set IsCoreActive = false
        set PendingRespawn = false
        StateChangedEvent.Signal()
        CancelSubscriptions()
        (super:)OnEndSimulation()

    CacheHierarchyComponents<private>():void =
        var FoundInteractables : []interactable_component = array{}
        for (Comp : Entity.FindDescendantComponents(interactable_component)):
            set FoundInteractables += array{Comp}
        set CachedInteractables = FoundInteractables

        var FoundMeshes : []mesh_component = array{}
        for (Comp : Entity.FindDescendantComponents(mesh_component)):
            if (Comp.Visible?):
                if (not Comp.Collidable? or Comp.Entity.GetComponent[keyframed_movement_component]):
                    set FoundMeshes += array{Comp}
        set CachedToggleMeshes = FoundMeshes

        var FoundVFX : []particle_system_component = array{}
        for (Comp : Entity.FindDescendantComponents(particle_system_component)):
            set FoundVFX += array{Comp}
        set CachedParticleSystems = FoundVFX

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

    ResetCore<public>():void =
        set DesiredState = option{false}
        set PendingRespawn = false
        set IsCoreActive = false
        StateChangedEvent.Signal()
        if (IsSimulating[]):
            DeactivateCore()

    SpawnCore<public>():void =
        set DesiredState = option{true}
        set PendingRespawn = false
        StateChangedEvent.Signal()
        if (IsSimulating[]):
            ActivateCore()

    ActivateCore<private>():void =
        set IsCoreActive = true

        for (Mesh : CachedToggleMeshes):
            Mesh.Enable()

        for (Light : CachedLights):
            Light.Enable()

        for (VFX : CachedParticleSystems):
            VFX.Enable()
            VFX.Play()

        for (Snd : CachedSounds):
            Snd.Enable()
            Snd.Play()

        for (Interactable : CachedInteractables):
            Interactable.Enable()

        CoreSpawnedEvent.Signal()

    DeactivateCore<private>():void =
        set IsCoreActive = false

        for (Interactable : CachedInteractables):
            Interactable.Disable()

        for (Snd : CachedSounds):
            Snd.Stop()
            Snd.Disable()

        for (VFX : CachedParticleSystems):
            VFX.Stop()
            VFX.Disable()

        for (Light : CachedLights):
            Light.Disable()

        for (Mesh : CachedToggleMeshes):
            Mesh.Disable()

    OnPlayerInteract<private>(Agent : agent):void =
        if (not IsCoreActive?):
            return

        set DesiredState = option{false}
        set IsCoreActive = false
        if (IsSimulating[]):
            DeactivateCore()

        CoreSecuredEvent.Signal((Agent, TimeBonusSeconds))

        if (RespawnDelaySeconds > 0.0):
            set PendingRespawn = true
            StateChangedEvent.Signal()
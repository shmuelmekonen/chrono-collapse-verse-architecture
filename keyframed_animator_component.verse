using { /Verse.org/Simulation }
using { /Verse.org/SceneGraph }
using { /Verse.org/SceneGraph/KeyframedMovement }

keyframed_animator_component<public> := class<final_super>(component):

    @editable
    Keyframes<public> : []keyframed_movement_delta = array{}

    @editable
    AutoPlayOnBegin<public> : logic = true

    @editable
    PingPongPlayback<public> : logic = false

    OnBeginSimulation<override>():void =
        (super:)OnBeginSimulation()
        if (AutoPlayOnBegin?):
            StartAnimation()

    OnEndSimulation<override>():void =
        StopAnimation()
        (super:)OnEndSimulation()

    StartAnimation<public>():void =
        if:
            Keyframes.Length > 0
            KeyframedComp := Entity.GetComponent[keyframed_movement_component]
        then:
            Mode : keyframed_movement_playback_mode =
                if (PingPongPlayback?):
                    pingpong_keyframed_movement_playback_mode{}
                else:
                    loop_keyframed_movement_playback_mode{}
            KeyframedComp.SetKeyframes(Keyframes, Mode)
            KeyframedComp.Play()

    StopAnimation<public>():void =
        if (KeyframedComp := Entity.GetComponent[keyframed_movement_component]):
            KeyframedComp.Stop()
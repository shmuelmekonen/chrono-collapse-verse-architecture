using { /Verse.org/Simulation }

player_profile := class<final><persistable>:
    Version : int = 1
    TotalTimeStolen : float = 0.0
    Wins : int = 0
    HasSavedLoadout : logic = false
    TotalEliminations : int = 0

summary_player_data := struct:
    Player : player
    PlayerName : string
    ClassName : string
    TimeGained : float
    TimeSurvived : float
    Eliminations : int
player_class<public> := enum:
    None
    Phantom
    Juggernaut
    Netrunner
    ChronoLeech

GetClassDisplayName<public>(Class : player_class) : string =
    case(Class):
        player_class.Phantom => "PHANTOM"
        player_class.Juggernaut => "JUGGERNAUT"
        player_class.Netrunner => "NETRUNNER"
        player_class.ChronoLeech => "CHRONO-LEECH"
        _ => "NONE"

GetClassBannerTitle<public>(Class : player_class) : string =
    case(Class):
        player_class.Phantom => "⚡ PHANTOM"
        player_class.Juggernaut => "🛡️ JUGGERNAUT"
        player_class.Netrunner => "👁️ THE NETRUNNER"
        player_class.ChronoLeech => "🧛 CHRONO-LEECH"
        _ => "NO CLASS"

GetClassDescription<public>(Class : player_class) : string =
    case(Class):
        player_class.Phantom => "FAST & SNEAKY | 1.3x Movement Speed & No Fall Damage!"
        player_class.Juggernaut => "HEAVY TANK | 30% Less Time Drain, but Slower Movement!"
        player_class.Netrunner => "MASTER HACKER | Auto-scans up to 3 closest enemies within 40m every 12s through walls (Other Netrunners immune)!"
        player_class.ChronoLeech => "TIME VAMPIRE | Steal 1.5X more time, but Storm hurts 2X more!"
        _ => ""

match_player_state<public> := class:
    var CurrentTime<public> : float = 0.0
    var MaxTime<public> : float = 180.0
    var ActiveClass<public> : player_class = player_class.None
    var IsActive<public> : logic = false
    var LastDamagedBy<public> : ?player = false
    
    var RoundTimeGained<public> : float = 0.0
    var RoundTimeLost<public> : float = 0.0
    var TimeSurvived<public> : float = 0.0
    var RoundEliminations<public> : int = 0
    
    var DamageSub<public> : ?cancelable = false
    var ElimSub<public> : ?cancelable = false

    var IsLowTimeWarningPlaying<public> : logic = false
    var LastDamagedTime<public> : float = 0.0
    var HasRoundLoadout<public> : logic = false
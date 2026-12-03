using { /Verse.org/Simulation }
using { /Fortnite.com/Devices }

game_coordinator := class(creative_device):
    
    @editable Logger : logger_device = logger_device{}
    
    @editable MatchManager : match_manager = match_manager{}
    @editable DataManager : data_manager = data_manager{}
    @editable UIManager : ui_manager = ui_manager{}
    @editable LoadoutManager : loadout_manager = loadout_manager{} 
    @editable TimeCoreManager : time_core_manager = time_core_manager{}
    @editable SonarManager<public> : sonar_manager = sonar_manager{}

    Log(Str: string):void = PrintLog(Str, ?Channel := log_channel.GameCoordinator)

    OnBegin<override>()<suspends>:void=
        if:
            CurrentSession := GetSession()
            set GlobalLogger[CurrentSession] = Logger
        then:
            Print("🎛️ [LOGGER] Global Printer Online.")

        set MatchManager.Coordinator = option{Self}
        set DataManager.Coordinator = option{Self}
        set UIManager.Coordinator = option{Self}
        set LoadoutManager.Coordinator = option{Self} 
        set TimeCoreManager.Coordinator = option{Self}
        set SonarManager.Coordinator = option{Self}

        Log("⚙️ SYS: Dependencies injected. Booting managers...")

        LoadoutManager.BootManager()
        TimeCoreManager.BootManager()
        SonarManager.BootManager()
        
        spawn{ MatchManager.BootManager() }

        Log("✅ SYS: All Systems Operational. Game is LIVE.")
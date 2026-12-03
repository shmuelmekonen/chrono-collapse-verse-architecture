using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

log_channel<public> := enum:
    General
    GameCoordinator
    MatchManager
    DataManager
    LoadoutManager
    UIManager
    SonarManager

ToString<public>(Channel: log_channel): string =
    if (Channel = log_channel.GameCoordinator) then return "Coordinator"
    if (Channel = log_channel.MatchManager) then return "Match_Manager"
    if (Channel = log_channel.DataManager) then return "Data_Manager"
    if (Channel = log_channel.LoadoutManager) then return "Loadout_Manager"
    if (Channel = log_channel.UIManager) then return "UI_Manager"
    if (Channel = log_channel.SonarManager) then return "Sonar_Manager"
    return "General"

FormatLogMessage<localizes>(Prefix: string, Msg: message): message = "{Prefix} {Msg}"

var GlobalLogger : weak_map(session, logger_device) = map{}

logger_device<public> := class(creative_device):

    @editable LogAll : logic = false
    @editable LogGeneral : logic = false
    @editable LogGameCoordinator : logic = false
    @editable LogMatchManager : logic = false
    @editable LogDataManager : logic = false
    @editable LogLoadoutManager : logic = false
    @editable LogUIManager : logic = false
    @editable LogSonarManager : logic = false

    OnBegin<override>()<suspends>:void=
        if:
            CurrentSession := GetSession()
            set GlobalLogger[CurrentSession] = Self
        then:
            Print("🎛️ [LOGGER] Global Printer Online.")

    IsChannelEnabled<public>(Channel: log_channel)<transacts>:logic=
        if (LogAll?) then return true
        if (Channel = log_channel.GameCoordinator) then return LogGameCoordinator
        if (Channel = log_channel.MatchManager) then return LogMatchManager
        if (Channel = log_channel.DataManager) then return LogDataManager
        if (Channel = log_channel.LoadoutManager) then return LogLoadoutManager
        if (Channel = log_channel.UIManager) then return LogUIManager
        if (Channel = log_channel.SonarManager) then return LogSonarManager
        return LogGeneral

PrintLog<public>(Str: string, ?Channel: log_channel = log_channel.General):void=
    if:
        CurrentSession := GetSession()
        Logger := GlobalLogger[CurrentSession]
        Logger.IsChannelEnabled(Channel)?
    then:
        ChannelName := ToString(Channel)
        Print("[{ChannelName}] {Str}")

PrintLog<public>(Msg: message, ?Channel: log_channel = log_channel.General):void=
    if:
        CurrentSession := GetSession()
        Logger := GlobalLogger[CurrentSession]
        Logger.IsChannelEnabled(Channel)?
    then:
        ChannelName := ToString(Channel)
        Prefix := "[{ChannelName}]"
        FormattedMessage := FormatLogMessage(Prefix, Msg)
        Print(FormattedMessage)
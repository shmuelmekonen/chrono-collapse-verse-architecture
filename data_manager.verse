using { /Fortnite.com/Characters }
using { /Verse.org/Simulation }
using { /Fortnite.com/Devices }

var GlobalPlayerProfiles : weak_map(player, player_profile) = map{}

data_manager := class(creative_device):
    var Coordinator : ?game_coordinator = false
    
    Log(Str: string):void = PrintLog(Str, ?Channel := log_channel.DataManager)

    InitializePlayer<public>(Player: player):void=
        if (ExistingProfile := GlobalPlayerProfiles[Player]):
            Log("💾 Profile Loaded! Wins: {ExistingProfile.Wins}")
        else:
            if (set GlobalPlayerProfiles[Player] = player_profile{}):
                Log("💾 New Profile Created for Player!")

    AddStolenTime<public>(Player: player, Amount: float):void=
        if (OldProfile := GlobalPlayerProfiles[Player]):
            UpdatedProfile := player_profile:
                Version := OldProfile.Version
                TotalTimeStolen := OldProfile.TotalTimeStolen + Amount
                Wins := OldProfile.Wins
                HasSavedLoadout := OldProfile.HasSavedLoadout
                TotalEliminations := OldProfile.TotalEliminations
            if (set GlobalPlayerProfiles[Player] = UpdatedProfile){}

    AddWin<public>(Player: player):void=
        if (OldProfile := GlobalPlayerProfiles[Player]):
            UpdatedProfile := player_profile:
                Version := OldProfile.Version
                TotalTimeStolen := OldProfile.TotalTimeStolen
                Wins := OldProfile.Wins + 1
                HasSavedLoadout := OldProfile.HasSavedLoadout
                TotalEliminations := OldProfile.TotalEliminations
            if (set GlobalPlayerProfiles[Player] = UpdatedProfile){}
            Log("🏆 Win saved to persistent cloud!")

    AddElimination<public>(Player: player):void=
        if (OldProfile := GlobalPlayerProfiles[Player]):
            UpdatedProfile := player_profile:
                Version := OldProfile.Version
                TotalTimeStolen := OldProfile.TotalTimeStolen
                Wins := OldProfile.Wins
                HasSavedLoadout := OldProfile.HasSavedLoadout
                TotalEliminations := OldProfile.TotalEliminations + 1
            if (set GlobalPlayerProfiles[Player] = UpdatedProfile){}
            Log("💀 Lifetime Kill saved to cloud!")

    ForceSave<public>(Player: player):void=
        if (OldProfile := GlobalPlayerProfiles[Player]):
            UpdatedProfile := player_profile:
                Version := OldProfile.Version
                TotalTimeStolen := OldProfile.TotalTimeStolen
                Wins := OldProfile.Wins
                HasSavedLoadout := OldProfile.HasSavedLoadout
                TotalEliminations := OldProfile.TotalEliminations
            if (set GlobalPlayerProfiles[Player] = UpdatedProfile){}
            Log("☁️ Force synced player profile to cloud upon disconnect.")

    SetSavedLoadoutFlag<public>(Player: player):void=
        if (OldProfile := GlobalPlayerProfiles[Player]):
            UpdatedProfile := player_profile:
                Version := OldProfile.Version
                TotalTimeStolen := OldProfile.TotalTimeStolen
                Wins := OldProfile.Wins
                HasSavedLoadout := true
                TotalEliminations := OldProfile.TotalEliminations
            if (set GlobalPlayerProfiles[Player] = UpdatedProfile){}

    HasSavedLoadout<public>(Player: player):logic=
        if (Profile := GlobalPlayerProfiles[Player]):
            return Profile.HasSavedLoadout
        return false

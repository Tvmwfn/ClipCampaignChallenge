void GetCurrentPlayerInfo() {
    auto app = cast<CTrackMania>(GetApp());
    if (app is null) {
        print("App is null, will retry later");
        return;
    }
    
    auto network = cast<CTrackManiaNetwork>(app.Network);
    if (network is null) {
        print("Network is null, will retry later");
        return;
    }

    string localUser = network.PlayerInfo.WebServicesUserId;
    campaignData.currentPlayerAccountId = localUser;
    print("Got account from network: " + campaignData.currentPlayerAccountId);
}

bool CheckCurrentMap() {
    auto app = cast<CTrackMania>(GetApp());
    if (app is null) {
        sessionData.currentMapUid = "";
        return false;
    }
    auto map = app.RootMap;
    if (map is null) {
        sessionData.currentMapUid = "";
        return false;
    }
    string mapUid = map.MapInfo.MapUid;

    if (mapUid == "") {
        sessionData.currentMapUid = "";
        return false;
    }
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        if (campaignData.campaignMapUids[i] == mapUid) {
            // print("Entered campaign map: " + mapUid);
            sessionData.currentMapUid = mapUid;
            return true;
        }
    }
    sessionData.currentMapUid = "";
    return false;
}

void CheckIfNewPBAsync() {
    GetGamePBAsync();
    
    // Wait for the result (with timeout to avoid infinite loops)
    int timeout = 0;
    while(sessionData.currentGamePb == -1 && timeout < 50) { // 5 second timeout
        sleep(100);
        timeout++;
    }
    
    if(sessionData.currentGamePb == -1) {
        sessionData.pbCheckInProgress = false;
        return;
    }
    
    // Now check for new PB with the retrieved data
    try {
        if (!campaignData.playerRecords.Exists(sessionData.currentMapUid) && sessionData.currentGamePb > 0) {
            // First time record
            SubmitNewRecord();
        } else if (campaignData.playerRecords.Exists(sessionData.currentMapUid) && sessionData.currentGamePb > 0) {
            // Check if new time is better than existing record
            int existingPB = int(campaignData.playerRecords[sessionData.currentMapUid]);
            if (sessionData.currentGamePb < existingPB) {
                SubmitNewRecord();
            }
        }
    } catch {
        print("Error checking for new PB");
    }
    
    // Reset for next check (but don't reset sessionData - that's for SubmitNewPBAsync)
    sessionData.pbCheckInProgress = false;
}

void GetGamePBAsync(){
    try {
        string mapUid = cast<CTrackMania>(GetApp()).RootMap.MapInfo.MapUid;
        auto app = cast<CTrackMania>(GetApp());
        auto network = cast<CTrackManiaNetwork>(app.Network);
        
        if (network is null || network.ClientManiaAppPlayground is null) {
            sessionData.currentGamePb = -1;
            print("network not ready");
            return;
        }
        
        auto scoreMgr = network.ClientManiaAppPlayground.ScoreMgr;
        auto userMgr = network.ClientManiaAppPlayground.UserMgr;
        
        if (scoreMgr is null || userMgr is null || userMgr.Users.Length == 0) {
            sessionData.currentGamePb = -1;
            print("managers not ready");
            return;
        }
        
        MwId userId = userMgr.Users[0].Id;
        int gamePB = scoreMgr.Map_GetRecord_v2(userId, mapUid, "PersonalBest", "", "TimeAttack", "");
        
        sessionData.currentGamePb = gamePB;
        sessionData.currentMapUid = mapUid;
        // print("found pb: "+sessionData.currentGamePb+ " and map: "+sessionData.currentMapUid);
    } catch {
        print("Error getting game PB");
        sessionData.currentGamePb = -1;
        sessionData.currentMapUid = "";
    }
}

void SubmitNewRecord() {
    print("sending record for submission");
    sessionData.pendingMapUid = sessionData.currentMapUid;
    sessionData.pendingTimeMs = sessionData.currentGamePb;
    sessionData.submissionInProgress = true;
    startnew(SubmitNewPBAsync);
}

string FormatTime(uint timeMs) {
    if (timeMs == 0) return "0:00.000";
    
    uint totalMs = timeMs;
    uint minutes = totalMs / 60000;
    totalMs %= 60000;
    uint seconds = totalMs / 1000;
    uint milliseconds = totalMs % 1000;
    
    return minutes + ":" + Text::Format("%02d", seconds) + "." + Text::Format("%03d", milliseconds);
}

string GetPlayerDisplayName(const string &in accountId) {
    if (displayNames.Exists(accountId)) {
        return string(displayNames[accountId]);
    }
    
    try {
        string displayName = NadeoServices::GetDisplayNameAsync(accountId);
        if (displayName != "") {
            displayNames[accountId] = displayName;
            return displayName;
        }
    } catch {
        print("Error fetching single display name for: " + accountId);
    }
    
    return accountId; // Fallback to account ID
}

uint CalculateMapScore(uint playerTime, MapData@ mapInfo) {
    uint mapTier = GetMapTier(mapInfo.mapUid);
    
    uint medalType = GetMedalType(playerTime, mapInfo);
    
    uint score = SCORING_TABLE[mapTier][medalType];
    
    return score;
}

uint GetMapTier(const string &in mapUid) {
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        if (campaignData.campaignMapUids[i] == mapUid) {
            uint tier = i / 5;
            if (tier > 4) tier = 4;
            return tier;
        }
    }
    
    print("Map " + mapUid + " not found in campaign, defaulting to White tier");
    return 0;
}

uint GetMedalType(uint playerTime, MapData@ mapInfo) {
    if (playerTime <= mapInfo.authorTime) return 0;
    if (playerTime <= mapInfo.goldTime) return 1;
    if (playerTime <= mapInfo.silverTime) return 2;
    if (playerTime <= mapInfo.bronzeTime) return 3;
    return 4;
}

string GetMedalTextOnly(uint medalType) {
    switch (medalType) {
        case 0: return "Author";
        case 1: return "Gold";
        case 2: return "Silver";
        case 3: return "Bronze";
        case 4: return "Finished";
    }
    return "Unknown";
}

void UpdatePlayerNamesInLeaderboard() {
    for (uint i = 0; i < campaignData.leaderboard.Length; i++) {
        string accountId = campaignData.leaderboard[i].accountId;
        if (displayNames.Exists(accountId)) {
            campaignData.leaderboard[i].playerName = string(displayNames[accountId]);
        }
    }
    print("Updated player names in leaderboard");
}

string GetScoreColor(uint score) {
    CalculateScoreRange();
    
    float t = 0.0f;
    if (g_maxScore > g_minScore) {
        t = float(score - g_minScore) / float(g_maxScore - g_minScore);
    }
    
    // Interpolate from gray (0.4, 0.4, 0.4) to bright green (0.2, 1.0, 0.2)
    float r = Lerp(0.4f, 0.2f, t);
    float g = Lerp(0.4f, 1.0f, t);
    float b = Lerp(0.4f, 0.2f, t);
    
    // Convert to hex color string format for Trackmania
    uint rHex = uint(r * 15.0f);
    uint gHex = uint(g * 15.0f);
    uint bHex = uint(b * 15.0f);
    
    // Clamp to valid hex range (0-15)
    if (rHex > 15) rHex = 15;
    if (gHex > 15) gHex = 15;
    if (bHex > 15) bHex = 15;
    
    // Format as hex string
    return "\\$" + HEX_CHARS[rHex] + HEX_CHARS[gHex] + HEX_CHARS[bHex];
}

float Lerp(float a, float b, float t) {
    return a + (b - a) * t;
}

void CalculateScoreRange() {
    if (g_scoresCalculated) return;
    
    g_minScore = 999;
    g_maxScore = 0;
    
    for (uint tier = 0; tier < 5; tier++) {
        for (uint medal = 0; medal < 5; medal++) {
            uint score = SCORING_TABLE[tier][medal];
            if (score < g_minScore) g_minScore = score;
            if (score > g_maxScore) g_maxScore = score;
        }
    }
    
    g_scoresCalculated = true;
}

string GetTierColorCode(uint tier) {
    if (tier == 0) return "\\$eee";      // White
    else if (tier == 1) return "\\$8f8"; // Green
    else if (tier == 2) return "\\$48f"; // Blue  
    else if (tier == 3) return "\\$f44"; // Red
    else if (tier == 4) return "\\$444"; // Black
    return "\\$fff";
}

UI::Texture@ GetMedalTexture(uint medalType) {
    switch (medalType) {
        case 0: return AuthorTex;      // Author medal
        case 1: return GoldTex;        // Gold medal
        case 2: return SilverTex;      // Silver medal
        case 3: return BronzeTex;      // Bronze medal
        case 4: return FinishTex;      // Finish (no medal)
    }
    return null; // No medal
}

void RenderMedalImage(uint medalType, float size = 48.0f) {
    if (medalType != 5) {
       UI::Texture@ tex = GetMedalTexture(medalType);
       UI::Image(tex, vec2(size, size));
    } else {
         UI::Text("\\$444○");
    }
}

uint GetPlayerMedal(const string &in mapUid) {
    if (campaignData.currentPlayerAccountId == "" || !campaignData.playerRecords.Exists(mapUid)) return 5;

    MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
    uint playerTime = uint(campaignData.playerRecords[mapUid]);

    return GetMedalType(playerTime, mapInfo);
}

string GetMapButtonWithMedal(const string &in mapUid, uint mapNumber) {
    string mapName = "Map " + mapNumber;
    if (campaignData.mapData.Exists(mapUid)) {
        MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
        mapName = mapInfo.name;
        
        if (mapName.Length > 10) {
            mapName = mapName.SubStr(5, 27);
        }
    }
    
    return mapName;
}

vec3 GetMedalColorHSV(uint medalType) {
    switch (medalType) {
        case 0: return AUTH_BUTTON;
        case 1: return GOLD_BUTTON;
        case 2: return SILV_BUTTON;
        case 3: return BRON_BUTTON;
        case 4: return FINI_BUTTON;
        case 5: return NOFI_BUTTON;
    }
    return vec3(0.0f, 0.0f, 0.5f); // Default gray
}

void LoadMapDirectly(const string &in mapUid) {
    print("Loading map: " + mapUid);

    if (!campaignData.mapData.Exists(mapUid)) {
        print("Error: No map data found for UID: " + mapUid);
        return;
    }

    MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
    string mapId = mapInfo.mapId;

    if (mapId == "") {
        print("Error: No map ID available for: " + mapUid);
        return;
    }
    
    auto app = cast<CTrackMania>(GetApp());
    if (app is null) {
        print("Error: Could not get CTrackMania app");
        return;
    }
    if (!Permissions::PlayLocalMap()) {
        print("Error: Missing permission to play local maps.");
        return;
    }
    
    try {
        app.BackToMainMenu();
        
        while(!app.ManiaTitleControlScriptAPI.IsReady) {
            yield();
        }
        
        string mapUrl = "https://core.trackmania.nadeo.live/maps/" + mapId + "/file";
        
        app.ManiaTitleControlScriptAPI.PlayMap(mapUrl, "", "");
        
        print("Map loading initiated: " + mapUid);
        
    } catch {
        print("Error loading map: " + mapUid);
    }
}

void SortLeaderboardByScore() {
    if (campaignData is null || campaignData.leaderboard.Length <= 1) {
        return;
    }
    
    for (uint i = 0; i < campaignData.leaderboard.Length - 1; i++) {
        for (uint j = 0; j < campaignData.leaderboard.Length - 1 - i; j++) {
            if (campaignData.leaderboard[j].totalScore < campaignData.leaderboard[j + 1].totalScore) {
                PlayerScore temp = campaignData.leaderboard[j];
                campaignData.leaderboard[j] = campaignData.leaderboard[j + 1];
                campaignData.leaderboard[j + 1] = temp;
            }
        }
    }
}

bool CanRefreshLeaderboard() {
    return (Time::Stamp - campaignData.lastLeaderboardUpdate) >= LEADERBOARD_COOLDOWN;
}

uint GetLeaderboardCooldownSeconds() {
    if (CanRefreshLeaderboard()) return 0;
    return uint(LEADERBOARD_COOLDOWN - (Time::Stamp - campaignData.lastLeaderboardUpdate));
}
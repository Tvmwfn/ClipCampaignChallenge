void UpdateCurrentPlayerStats() {
    campaignData.currentPlayerScore = 0;
    campaignData.currentPlayerRank = 0;
    
    // print("Looking for player with ID: '" + campaignData.currentPlayerAccountId + "' in " + campaignData.leaderboard.Length + " players");
    
    for (uint i = 0; i < campaignData.leaderboard.Length; i++) {
        // print("Player " + i + ": '" + campaignData.leaderboard[i].accountId + "'");
        if (campaignData.leaderboard[i].accountId == campaignData.currentPlayerAccountId) {
            campaignData.currentPlayerScore = campaignData.leaderboard[i].totalScore;
            campaignData.currentPlayerRank = i + 1;
            // print("Found current player! Score: " + campaignData.currentPlayerScore + ", Rank: " + campaignData.currentPlayerRank);
            break;
        }
    }
    
    if (campaignData.currentPlayerRank == 0) {
        print("Current player not found in leaderboard!");
    }
}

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
    // print(localUser);
    
    // if (localUser !is null) {
    //     campaignData.currentPlayerAccountId = localUser;
    //     print("Got account ID from UserMgr: " + campaignData.currentPlayerAccountId);
    // } else {
    //     print("Got account from network.PlayerInfo.Id.GetName()");
    // }
    
    // // Alternative method if the above doesn't work
    // if (campaignData.currentPlayerAccountId == "" || campaignData.currentPlayerAccountId == "0") {
    //     // Try getting from menu manager
    // auto menuMgr = app.MenuManager;
    // if (menuMgr !is null && menuMgr.MenuCustom_CurrentManiaApp !is null) {
    //     auto maniaApp = menuMgr.MenuCustom_CurrentManiaApp;
    //     auto userMgr = maniaApp.UserMgr;
    //     if (userMgr !is null && userMgr.Users.Length > 0) {
    //         campaignData.currentPlayerAccountId = userMgr.Users[0].Id.GetName();
    //         print("Got account ID from MenuManager: " + campaignData.currentPlayerAccountId);
    //     }
    // }
    // }
    
    // print("Final current player account ID: '" + campaignData.currentPlayerAccountId + "'");
}

void CheckCurrentMap() {
    auto app = cast<CTrackMania>(GetApp());
    if (app is null) return;
    
    auto map = app.RootMap;
    if (map is null) {
        isInCampaignMap = false;
        overlayVisible = false;
        return;
    }
    
    string mapUid = map.EdChallengeId;
    
    // Check if this is one of our campaign maps
    bool isCampaignMap = false;
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        if (campaignData.campaignMapUids[i] == mapUid) {
            isCampaignMap = true;
            break;
        }
    }
    
    if (isCampaignMap != isInCampaignMap || mapUid != currentMapUid) {
        isInCampaignMap = isCampaignMap;
        currentMapUid = mapUid;
        overlayVisible = isCampaignMap;
        
        if (isCampaignMap) {
            print("Entered campaign map: " + mapUid);
        }
    }
}

void BuildFullLeaderboard() {
    if (campaignData.isLoading) {
        print("Leaderboard build already in progress...");
        return;
    }
    
    campaignData.isLoading = true;
    print("Starting full leaderboard build...");
    
    startnew(BuildLeaderboardAsync);
}

void BuildLeaderboardAsync() {
    print("Getting campaign maps...");
    if (!GetCampaignMaps()) {
        campaignData.isLoading = false;
        return;
    }
    
    print("Getting map information and medal times...");
    if (!GetMapsInformation()) {
        campaignData.isLoading = false;
        return;
    }
    
    print("Collecting records from all maps...");
    if (!GetAllMapRecords()) {
        campaignData.isLoading = false;
        return;
    }
    
    print("Calculating scores and building leaderboard...");
    CalculateLeaderboard();
    
    UpdatePlayerNamesInLeaderboard();
    
    print("Saving leaderboard to file...");
    SaveLeaderboardToFile();
    
    campaignData.lastUpdate = Time::Stamp;
    campaignData.isLoading = false;
    print("Leaderboard build completed!");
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

void CalculateLeaderboard() {
    print("Calculating player scores...");
    
    campaignData.leaderboard.RemoveRange(0, campaignData.leaderboard.Length);
    dictionary playerScores; // accountId -> PlayerScore
    
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        string mapUid = campaignData.campaignMapUids[i];
        
        if (!campaignData.allRecords.Exists(mapUid)) continue;
        if (!campaignData.mapData.Exists(mapUid)) continue;
        
        auto@ records = cast<array<PlayerRecord>>(campaignData.allRecords[mapUid]);
        auto@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
        
        for (uint j = 0; j < records.Length; j++) {
            PlayerRecord@ record = records[j];
            
            PlayerScore@ playerScore = null;
            if (playerScores.Exists(record.accountId)) {
                @playerScore = cast<PlayerScore>(playerScores[record.accountId]);
            } else {
                string displayName = GetPlayerDisplayName(record.accountId);
                @playerScore = PlayerScore(record.accountId, displayName);
                playerScores[record.accountId] = @playerScore;
            }
            
            uint mapScore = CalculateMapScore(record.recordTime, mapInfo);
            playerScore.totalScore += mapScore;
            playerScore.completedMaps++;
            playerScore.mapTimes[mapUid] = record.recordTime;
        }
    }
    
    auto keys = playerScores.GetKeys();
    for (uint i = 0; i < keys.Length; i++) {
        auto@ playerScore = cast<PlayerScore>(playerScores[keys[i]]);
        campaignData.leaderboard.InsertLast(playerScore);
    }
    
    campaignData.leaderboard.Sort(function(a, b) {
        const PlayerScore@ scoreA = a;
        const PlayerScore@ scoreB = b;
        return scoreB.totalScore < scoreA.totalScore;
    });
    
    UpdateCurrentPlayerStats();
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
    if (campaignData.currentPlayerAccountId == "") return 5;
    
    for (uint i = 0; i < campaignData.leaderboard.Length; i++) {
        if (campaignData.leaderboard[i].accountId == campaignData.currentPlayerAccountId) {
            if (campaignData.leaderboard[i].mapTimes.Exists(mapUid)) {
                uint playerTime = uint(campaignData.leaderboard[i].mapTimes[mapUid]);
                
                if (campaignData.mapData.Exists(mapUid)) {
                    MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
                    return GetMedalType(playerTime, mapInfo);
                }
            }
            break;
        }
    }
    
    return 5; // Not completed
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


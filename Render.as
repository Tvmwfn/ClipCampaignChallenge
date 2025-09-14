void Render() {
    CheckCurrentMap();
    
    if (showOverlay && CheckCurrentMap()) {
        RenderOverlay();
    }
    
    if (showLeaderboard) {
        RenderLeaderboardWindow();
    }

    if(showPluginmenu){
        RenderPluginMenu();
    }
}

void RenderOverlay() {
    UI::SetNextWindowPos(int(overlayPos.x), int(overlayPos.y), UI::Cond::FirstUseEver);
    UI::SetNextWindowSize(int(overlaySize.x), int(overlaySize.y), UI::Cond::FirstUseEver);
    
    int windowFlags = UI::WindowFlags::NoCollapse | UI::WindowFlags::AlwaysAutoResize | UI::WindowFlags::NoTitleBar;
    
    if (UI::Begin("Campaign Progress", showOverlay, windowFlags)) {
        UI::Text("\\$f80Campaign Score: \\$fff" + campaignData.currentPlayerScore);
        
        if (campaignData.currentPlayerRank > 0) {
            UI::Text("\\$8f0Rank: \\$fff#" + campaignData.currentPlayerRank);
        }
        
        if (CheckCurrentMap()) {
            uint currentMapMedal = GetPlayerMedal(currentMapUid);
            if (currentMapMedal < 5) {
                UI::Text("\\$8f0Current map medal:");
                UI::SameLine();
                RenderMedalImage(currentMapMedal, 32.0f);
            }
        }
        
        if (campaignData.isLoading) {
            UI::Text("\\$ff0Updating leaderboard...");
        }
    }
    UI::End();
}

void RenderLeaderboardWindow() {
    UI::SetNextWindowPos(int(leaderboardPos.x), int(leaderboardPos.y), UI::Cond::FirstUseEver);
    UI::SetNextWindowSize(int(leaderboardSize.x), int(leaderboardSize.y), UI::Cond::FirstUseEver);
    
    if (UI::Begin("Campaign Leaderboard", showLeaderboard)) {
        if (!initialLoadComplete) {
            UI::Text("Plugin initializing, please wait...");
        } else if (campaignData.isLoading) {
            UI::Text("Refreshing leaderboard, please wait...");
        } else if (campaignData.leaderboard.Length == 0) {
            UI::Text("No leaderboard data available.");
            UI::Text("Connection status: " + (sessionData.sessionToken == "" ? "Not connected" : "Connected"));
        } else {
            if (UI::BeginTable("leaderboard", 4, UI::TableFlags::Borders | UI::TableFlags::RowBg)) {
                UI::TableSetupColumn("Rank", UI::TableColumnFlags::WidthFixed, 50);
                UI::TableSetupColumn("Player", UI::TableColumnFlags::WidthStretch);
                UI::TableSetupColumn("Score", UI::TableColumnFlags::WidthFixed, 80);
                UI::TableSetupColumn("Finished", UI::TableColumnFlags::WidthFixed, 60);
                UI::TableHeadersRow();
                
                for (uint i = 0; i < campaignData.leaderboard.Length; i++) {
                    PlayerScore@ player = campaignData.leaderboard[i];
                    
                    UI::TableNextRow();
                    UI::TableSetColumnIndex(0);
                    
                    if (player.accountId == campaignData.currentPlayerAccountId) {
                        UI::Text("\\$f80" + (i + 1));
                    } else {
                        UI::Text("" + (i + 1));
                    }
                    
                    UI::TableSetColumnIndex(1);
                    if (player.accountId == campaignData.currentPlayerAccountId) {
                        UI::Text("\\$f80" + player.playerName);
                    } else {
                        UI::Text(player.playerName);
                    }
                    
                    UI::TableSetColumnIndex(2);
                    if (player.accountId == campaignData.currentPlayerAccountId) {
                        UI::Text("\\$f80" + player.totalScore);
                    } else {
                        UI::Text("" + player.totalScore);
                    }
                    
                    UI::TableSetColumnIndex(3);
                    if (player.accountId == campaignData.currentPlayerAccountId) {
                        UI::Text("\\$f80" + player.completedMaps);
                    } else {
                        UI::Text("" + player.completedMaps);
                    }
                }
                
                UI::EndTable();
            }
        }
        
        UI::Separator();
        
        // Refresh button with cooldown info
        bool canRefresh = CanRefreshLeaderboard();
        if (!canRefresh) {
            UI::BeginDisabled();
        }
        
        if (UI::Button("Refresh Leaderboard")) {
            ManualRefreshLeaderboard();
        }
        
        if (!canRefresh) {
            UI::EndDisabled();
            UI::SameLine();
            UI::Text("(" + GetLeaderboardCooldownSeconds() + "s cooldown)");
        }
        
        if (campaignData.lastLeaderboardUpdate > 0) {
            UI::Text("Last updated: " + Time::FormatString("%Y-%m-%d %H:%M:%S", campaignData.lastLeaderboardUpdate));
        }
        
        // Connection status
        UI::Separator();
        string status = "Disconnected";
        string color = "\\$f40";
        if (sessionData.sessionToken != "") {
            if (Time::Stamp < sessionData.tokenExpiry) {
                status = "Connected";
                color = "\\$8f0";
            } else {
                status = "Token expired";
                color = "\\$ff0";
            }
        }
        UI::Text(color + "Status: " + status);
    }
    UI::End();
}

void RenderPluginMenu() {
    UI::SetNextWindowPos(int(pluginPos.x), int(pluginPos.y), UI::Cond::FirstUseEver);
    UI::SetNextWindowSize(int(pluginSize.x), int(pluginSize.y), UI::Cond::FirstUseEver);

    if(UI::Begin("Clip Campaign Challenge", showPluginmenu)){

        UI::BeginTabBar("TabBar", UI::TabBarFlags::None);
        if(UI::BeginTabItem("Campaign Challenge Settings", UI::TabItemFlags::None)){

            if (UI::Button("Open Leaderboard")) {
                showLeaderboard = true;
            }
            
            if (UI::Button("Refresh Leaderboard")) {
                ManualRefreshLeaderboard();
            }
            
            UI::Separator();
            
            UI::Text("Campaign Status:");
            UI::Text("Maps in campaign: " + campaignData.campaignMapUids.Length);
            UI::Text("Your current score: " + campaignData.currentPlayerScore);
            if (campaignData.currentPlayerRank > 0) {
                UI::Text("Your current rank: #" + campaignData.currentPlayerRank);
            }
            
            if (campaignData.lastLeaderboardUpdate > 0) {
                UI::Text("Last leaderboard update: " + Time::FormatString("%Y-%m-%d %H:%M:%S", campaignData.lastLeaderboardUpdate));
            }
            
            UI::Separator();
            UI::Text("Backend Status:");
            
            if (sessionData.sessionToken == "") {
                UI::Text("\\$f40Connection: Disconnected");
            } else if (Time::Stamp < sessionData.tokenExpiry) {
                UI::Text("\\$8f0Connection: Connected");
                uint hoursLeft = uint((sessionData.tokenExpiry - Time::Stamp) / (60 * 60 * 1000));
                UI::Text("Token expires in: " + hoursLeft + " hours");
            } else {
                UI::Text("\\$ff0Connection: Token expired");
            }
            
            if (!initialLoadComplete) {
                UI::Text("\\$ff0Status: Initializing...");
            } else if (campaignData.isLoading) {
                UI::Text("\\$ff0Status: Refreshing data...");
            } else {
                UI::Text("\\$8f0Status: Ready");
            }
            
            UI::EndTabItem();
        }

        if(UI::BeginTabItem("Scoring Table", UI::TabItemFlags::None)){
            RenderScoringTable();
            UI::EndTabItem();
        }

#if TMNEXT
        if (hasPermissions){
            if(UI::BeginTabItem("Campaign Maps", UI::TabItemFlags::None)){
                RenderCampaignMapsGrid();
                UI::EndTabItem();
            }
        }
#endif
        UI::EndTabBar();
    }
    UI::End();
}

void RefreshPlayerRecordsAsync() {
    if (RefreshPlayerRecords()) {
        SaveLeaderboardToFile();
        print("Player records refreshed successfully");
    }
}

void RenderScoringTable() {
    UI::Text("\\$fffScoring System:");
    UI::Text("\\$888Points awarded based on medal achieved and map difficulty tier");
    
    UI::Separator();
    
    if (UI::BeginTable("ScoringTable", 6, UI::TableFlags::Borders | UI::TableFlags::RowBg | UI::TableFlags::SizingFixedFit)) {
        UI::TableSetupColumn("Tier\\Medal", UI::TableColumnFlags::WidthFixed, 80);
        UI::TableSetupColumn("Author", UI::TableColumnFlags::WidthFixed, 70);
        UI::TableSetupColumn("Gold", UI::TableColumnFlags::WidthFixed, 70);
        UI::TableSetupColumn("Silver", UI::TableColumnFlags::WidthFixed, 70);
        UI::TableSetupColumn("Bronze", UI::TableColumnFlags::WidthFixed, 70);
        UI::TableSetupColumn("Finish", UI::TableColumnFlags::WidthFixed, 70);
        
        UI::TableHeadersRow();
        
        for (uint tier = 0; tier < 5; tier++) {
            UI::TableNextRow();
            
            UI::TableSetColumnIndex(0);
            string tierColor = "\\$fff";
            if (tier == 0) tierColor = "\\$eee";      // White 
            else if (tier == 1) tierColor = "\\$8f8"; // Green
            else if (tier == 2) tierColor = "\\$48f"; // Blue  
            else if (tier == 3) tierColor = "\\$f44"; // Red
            else if (tier == 4) tierColor = "\\$444"; // Black
            
            UI::Text(tierColor + TIER_NAMES[tier]);
            
            for (uint medal = 0; medal < 5; medal++) {
                UI::TableSetColumnIndex(medal + 1);
                
                uint score = SCORING_TABLE[tier][medal];
                string scoreColor = GetScoreColor(score);
                
                UI::Text(scoreColor + score);
            }
        }
        
        UI::EndTable();
    }
    
    uint totalPossibleScore = 0;
    array<uint> tierMaxScores = {0, 0, 0, 0, 0};
    
    for (uint tier = 0; tier < 5; tier++) {
        tierMaxScores[tier] = SCORING_TABLE[tier][0];
    }
    
    for (uint tier = 0; tier < 5; tier++) {
        totalPossibleScore += tierMaxScores[tier] * 5;
    }
    
    UI::Separator();
    
    if (campaignData.currentPlayerScore > 0 && totalPossibleScore > 0) {
        float completionPercent = (float(campaignData.currentPlayerScore) / float(totalPossibleScore)) * 100.0f;
        UI::Text("\\$48fYour current completion: \\$fff" + Text::Format("%.1f", completionPercent) + "%");
        
        uint remainingPoints = totalPossibleScore - campaignData.currentPlayerScore;
        UI::Text("\\$888Points remaining: \\$fff" + remainingPoints);
    }
    
    UI::Unindent();
}

void RenderCampaignMapsGrid() {
    UI::Text("\\$fffQuick Launch Campaign Maps:");
    UI::Text("\\$888Click any map to load it directly");
    
    if (campaignData.campaignMapUids.Length == 0) {
        UI::Text("\\$f80No campaign maps loaded. Please check your connection.");
        return;
    }
    
    UI::Separator();

    for (uint row = 0; row < 5; row++) {
        for (uint tier = 0; tier < 5; tier++) {
            uint mapIndex = row + (tier * 5);
        
            if (mapIndex >= campaignData.campaignMapUids.Length) {
                UI::BeginDisabled();
                UI::Button("Empty##" + row + "_" + tier);
                UI::EndDisabled();
            } else {
                string mapUid = campaignData.campaignMapUids[mapIndex];
                uint playerMedal = GetPlayerMedal(mapUid);
            
                UI::BeginGroup();
            
                string buttonLabel = Text::Format("%02d", mapIndex + 1);
            
                vec3 medalColorHSV = GetMedalColorHSV(playerMedal);
                if (UI::ButtonColored(buttonLabel, medalColorHSV.x, medalColorHSV.y, medalColorHSV.z)) {
                    LoadMapDirectly(mapUid);
                }
            
                UI::EndGroup();
            
                if (UI::IsItemHovered()) {
                    RenderMapTooltip(mapUid, playerMedal);
                }
            }
        
            if (tier < 4) UI::SameLine();
        }
    }
}

void RenderMapTooltip(const string &in mapUid, uint playerMedal) {
    UI::BeginTooltip();
    
    if (campaignData.mapData.Exists(mapUid)) {
        MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
        
        UI::Text("\\$fff" + mapInfo.name);
        UI::Separator();
        UI::Text("\\$8f0Author: " + FormatTime(mapInfo.authorTime));
        UI::Text("\\$fd0Gold: " + FormatTime(mapInfo.goldTime));
        UI::Text("\\$cccSilver: " + FormatTime(mapInfo.silverTime));
        UI::Text("\\$c83Bronze: " + FormatTime(mapInfo.bronzeTime));
        
        UI::Separator();
        
        if (playerMedal < 5) {
            UI::Text("Your medal:");
            UI::SameLine();
            RenderMedalImage(playerMedal, 16.0f);
            UI::SameLine();
            UI::Text(GetMedalTextOnly(playerMedal));
            
            uint mapTier = GetMapTier(mapUid);
            uint score = SCORING_TABLE[mapTier][playerMedal];
            UI::Text("Points earned: " + score);
        } else {
            UI::Text("\\$888Not completed");
            UI::Text("\\$888Potential points: " + SCORING_TABLE[GetMapTier(mapUid)][4]);
        }
    } else {
        UI::Text("\\$888Map UID: " + mapUid);
        UI::Text("\\$f80No map data available");
    }
    
    UI::EndTooltip();
}

void RenderMenu(){
    if (UI::MenuItem("\\$fd0" + Icons::Trophy + " \\$fffClip Campaign Challenge")) {
        showPluginmenu = !showPluginmenu;
    }
}
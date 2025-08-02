void Render() {
    CheckCurrentMap();
    
    if (showOverlay && overlayVisible && isInCampaignMap) {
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
        
        if (isInCampaignMap && currentMapUid != "") {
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
        
        if (campaignData.lastUpdate > 0) {
            UI::Text("\\$888Last updated: " + Time::FormatString("%H:%M", campaignData.lastUpdate));
        }
    }
    UI::End();
}

void RenderLeaderboardWindow() {
    UI::SetNextWindowPos(int(leaderboardPos.x), int(leaderboardPos.y), UI::Cond::FirstUseEver);
    UI::SetNextWindowSize(int(leaderboardSize.x), int(leaderboardSize.y), UI::Cond::FirstUseEver);
    
    if (UI::Begin("Campaign Leaderboard", showLeaderboard)) {
        if (campaignData.isLoading) {
            UI::Text("Building leaderboard, please wait...");
        } else if (campaignData.leaderboard.Length == 0) {
            UI::Text("No leaderboard data available.");
            UI::Text("Click 'Rebuild Leaderboard' to fetch data.");
        } else {
            if (UI::BeginTable("leaderboard", 4, UI::TableFlags::Borders | UI::TableFlags::RowBg)) { // IMPROVE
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
        
        if (UI::Button("Rebuild Leaderboard")) {
            BuildFullLeaderboard();
        }
        
        if (campaignData.lastUpdate > 0) {
            UI::Text("Last updated: " + Time::FormatString("%Y-%m-%d %H:%M:%S", campaignData.lastUpdate));
        }
    }
    UI::End();
}

void RenderPluginMenu() {
    UI::SetNextWindowPos(int(pluginPos.x), int(pluginPos.y), UI::Cond::FirstUseEver);
    UI::SetNextWindowSize(int(pluginSize.x), int(pluginSize.y), UI::Cond::FirstUseEver);

    if(UI::Begin("Clip Campaign Challenge", showPluginmenu)){

        UI::BeginTabBar("TabBar", UI::TabBarFlags::None);
        if(UI::BeginTabItem("Clip Campaign Challenge Settings", UI::TabItemFlags::None)){

            if (UI::Button("Open Leaderboard")) {
                showLeaderboard = true;
            }
            
            if (UI::Button("Rebuild Leaderboard")) {
                BuildFullLeaderboard();
            }
            
            UI::Separator();
            
            UI::Text("Campaign Status:");
            UI::Text("Maps in campaign: " + campaignData.campaignMapUids.Length);
            UI::Text("Your current score: " + campaignData.currentPlayerScore);
            if (campaignData.currentPlayerRank > 0) {
                UI::Text("Your current rank: #" + campaignData.currentPlayerRank);
            }
            
            if (campaignData.lastUpdate > 0) {
                UI::Text("Last update: " + Time::FormatString("%Y-%m-%d %H:%M:%S", campaignData.lastUpdate));
            }
            
            if (campaignData.isLoading) {
                UI::Text("\\$ff0Status: Building leaderboard...");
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

//     if (UI::CollapsingHeader("Clip Campaign Challenge Settings")) {
//         showOverlay = UI::Checkbox("Show Score Overlay", showOverlay);
        
//         UI::Separator();
        
        
//     }
    
//     if (UI::CollapsingHeader("Scoring Table")) {
//         RenderScoringTable();
//     }
// #if TMNEXT
//     if (!hasPermissions) return;
// #endif
//     if (UI::CollapsingHeader("Campaign Maps")) {
//     RenderCampaignMapsGrid();
//     }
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
        UI::Text("\\$f80No campaign maps loaded. Please rebuild the leaderboard first.");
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
    
    // for (uint tier = 0; tier < 5; tier++) {
    //     UI::Text(GetTierColorCode(tier) + TIER_NAMES[tier] + " Tier:");
        
    //     for (uint mapInTier = 0; mapInTier < 5; mapInTier++) {
    //         uint mapIndex = (tier * 5) + mapInTier;
            
    //         if (mapIndex >= campaignData.campaignMapUids.Length) {
    //             UI::BeginDisabled();
    //             UI::Button("Empty##" + tier + "_" + mapInTier);
    //             UI::EndDisabled();
    //         } else {
    //             string mapUid = campaignData.campaignMapUids[mapIndex];
    //             uint playerMedal = GetPlayerMedal(mapUid);
                
    //             UI::BeginGroup();
                
    //             string buttonLabel = GetMapButtonWithMedal(mapUid, mapIndex + 1);
                
    //             vec3 medalColorHSV = GetMedalColorHSV(playerMedal);

    //             if (UI::ButtonColored(buttonLabel + "##" + tier + "_" + mapInTier, medalColorHSV.x, medalColorHSV.y, medalColorHSV.z)) {
    //                 LoadMapDirectly(mapUid);
    //             }
                
    //             UI::EndGroup();
                
    //             // Show tooltip with map info on hover
    //             if (UI::IsItemHovered()) {
    //                 RenderMapTooltip(mapUid, playerMedal);
    //             }
    //         }
            
    //         // Keep buttons on same line (except last one)
    //         if (mapInTier < 4) UI::SameLine();
    //     }
        
    //     UI::Separator();
    // }
}

void RenderMapTooltip(const string &in mapUid, uint playerMedal) {
    UI::BeginTooltip();
    
    if (campaignData.mapData.Exists(mapUid)) {
        MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
        
        UI::Text("\\$fff" + mapInfo.name);
        UI::Separator();
        UI::Text("\\$8f0Author: " + FormatTime(mapInfo.authorTime)); // _____________________ IMPROVE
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
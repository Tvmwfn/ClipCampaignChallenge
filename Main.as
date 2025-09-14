[Setting name="Show overlay in map"]
bool showOverlay = true;
[Setting name="Show leaderboard"]
bool showLeaderboard = false;
[Setting name="Show plugin menu"]
bool showPluginmenu = false;

void Main() {
    @AuthorTex = UI::LoadTexture("Assets/Author.png");
    @GoldTex = UI::LoadTexture("Assets/Gold.png");
    @SilverTex = UI::LoadTexture("Assets/Silver.png");
    @BronzeTex = UI::LoadTexture("Assets/Bronze.png");
    @FinishTex = UI::LoadTexture("Assets/Finish.png");
    print("Clip Campaign Challenge plugin loaded");
    sleep(1000);

    Net::HttpRequest@ req = Net::HttpRequest("https://openplanet.dev/plugin/clipcampaignchallenge/config/campaign_ids");
    req.Start();
    while(!req.Finished()){yield();};
    Json::Value@ response = req.Json();
    campaignData.clubId = response["CLUB_ID"];
    campaignData.campaignId = response["CAMPAIGN_ID"];
    print("Campaign ids loaded");
    
    LoadLeaderboardFromFile();
    
    // Get current player info and start initial setup
    GetCurrentPlayerInfo();
    startnew(InitialSetup);
    startnew(PBMonitoring);
}

// Initial setup on plugin load
void InitialSetup() {
    sleep(2000); // Wait for game to stabilize
    bool needsMapData = false;
    if (campaignData.campaignMapUids.Length == 0 || campaignData.mapData.GetSize() == 0) {
        print("No local map data found, fetching from Nadeo API...");
        needsMapData = true;
    }
    
    if (needsMapData) {
        if (GetCampaignMaps() && GetMapsInformation()) {
            print("Successfully loaded map data from Nadeo API");
            SaveLeaderboardToFile(); // Save the map data
        } else {
            print("Failed to load map data from Nadeo API");
            return;
        }
    }
    
    // Authenticate and get initial data
    if (AuthCall(true, true)) {
        print("Initial setup completed successfully");
        
        SaveLeaderboardToFile();
    } else {
        print("Failed to authenticate with Supabase backend");
    }
    
    initialLoadComplete = true;
}

void PBMonitoring() {
    while (true){
        try {
            while(true){
                if(!initialLoadComplete || campaignData.currentPlayerAccountId.Length == 0 || !CheckCurrentMap()){
                    sessionData.pbMonitoringStatus = "Waiting for startup";
                    sleep(2000);
                    continue;
                }
                
                if(!sessionData.submissionInProgress && !sessionData.pbCheckInProgress){
                    sessionData.pbCheckInProgress = true;
                    startnew(CheckIfNewPBAsync); // Make the whole thing async
                }
                sessionData.pbMonitoringStatus = "Active";
                sleep(500); // Don't hammer the loop
            }
        } catch {
            print("PB monitoring crashed, restarting in 5 seconds...");
            sessionData.pbMonitoringStatus = "Crashed - restarting...";
            sleep(5000);
        }
    }
}

void SubmitNewPBAsync() {
    print("record sent for submission");
    if (SubmitPersonalBest(sessionData.pendingMapUid, sessionData.pendingTimeMs, false)) {
        print("Successfully submitted PB to backend");

        SaveLeaderboardToFile();
    } else {
        print("Failed to submit PB to backend");
    }
    sessionData.pendingMapUid = "";
    sessionData.pendingTimeMs = 0;
    sessionData.submissionInProgress = false;
}

void ManualRefreshLeaderboard() {
    if (!initialLoadComplete) {
        print("Plugin still initializing, please wait...");
        return;
    }
    
    if (!CanRefreshLeaderboard()) {
        uint remaining = GetLeaderboardCooldownSeconds();
        print("Leaderboard refresh on cooldown. " + remaining + " seconds remaining.");
        return;
    }
    
    campaignData.isLoading = true;
    startnew(RefreshLeaderboardAsync);
}


void RefreshLeaderboardAsync() {
    if (RefreshLeaderboard()) {
        SaveLeaderboardToFile();
        print("Leaderboard refreshed successfully");
    } else {
        print("Failed to refresh leaderboard");
    }
    campaignData.isLoading = false;
}

// Update current player stats from leaderboard data
void UpdateCurrentPlayerStats() {
    campaignData.currentPlayerScore = 0;
    campaignData.currentPlayerRank = 0;
    
    for (uint i = 0; i < campaignData.leaderboard.Length; i++) {
        if (campaignData.leaderboard[i].accountId == campaignData.currentPlayerAccountId) {
            campaignData.currentPlayerScore = campaignData.leaderboard[i].totalScore;
            campaignData.currentPlayerRank = i + 1;
            break;
        }
    }
}
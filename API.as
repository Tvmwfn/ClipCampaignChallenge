// Authenticate with backend using Openplanet token
bool AuthCall(bool includeLeaderboard = false, bool includePlayerRecords = false) {
    if (sessionData.isAuthenticated){
        if (includeLeaderboard && includePlayerRecords){
            return RefreshLeaderboard() && RefreshPlayerRecords();
        }
        else if (includeLeaderboard){
            return RefreshLeaderboard();
        }
        else if (includePlayerRecords){
            return RefreshPlayerRecords();
        }
        return true;
    }
    print("Authenticating with backend...");

    // Get short-lived token from Openplanet
    auto tokenTask = Auth::GetToken();
    while (!tokenTask.Finished()) {
        yield();
    }

    string openplanetToken = tokenTask.Token();
    if (openplanetToken.Length == 0) {
        print("Failed to get Openplanet token");
        return false;
    }

    Net::HttpRequest@ req = Net::HttpRequest();
    req.Url = API_BASE_URL + "/auth";
    req.Method = Net::HttpMethod::Post;
    req.Headers["Authorization"] = "Bearer " + openplanetToken;
    req.Headers["Content-Type"] = "application/json";

    Json::Value authData = Json::Object();
    authData["token"] = openplanetToken;
    authData["include_leaderboard"] = includeLeaderboard;
    authData["include_player_records"] = includePlayerRecords;
    req.Body = Json::Write(authData);

    req.Start();
    while (!req.Finished()) yield();

    if (req.ResponseCode() != 200) {
        print("Authentication failed. Response code: " + req.ResponseCode());
        print("Response: " + req.String());
        return false;
    }
    
    Json::Value response = Json::Parse(req.String());
    if (response.GetType() != Json::Type::Object) {
        print("Invalid authentication response");
        return false;
    }
    
    sessionData.sessionToken = response.Get("token", "");
    if (sessionData.sessionToken == "") {
        print("No session token received");
        return false;
    }
    
    // Token expires in 24 hours
    sessionData.tokenExpiry = Time::Stamp + (24 * 60 * 60 * 1000);
    
    Json::Value player = response.Get("player", Json::Value());
    if (player.GetType() == Json::Type::Object) {
        campaignData.currentPlayerAccountId = player.Get("id", "");
        string playerName = player.Get("display_name", "");
        displayNames[campaignData.currentPlayerAccountId] = playerName;
    }
    
    Json::Value leaderboard = response.Get("leaderboard", Json::Value());
    if (leaderboard.GetType() == Json::Type::Array) {
        ProcessLeaderboardData(leaderboard);
        campaignData.lastLeaderboardUpdate = Time::Stamp;
    }
    
    Json::Value playerRecords = response.Get("player_records", Json::Value());
    if (playerRecords.GetType() == Json::Type::Array) {
        ProcessPlayerRecords(playerRecords);
    }
    
    print("Successfully authenticated with backend");
    return true;
}

bool TokenIsValid() {
    if (sessionData.sessionToken == "" || Time::Stamp >= sessionData.tokenExpiry) {
        return false;
    }
    return true;
}

bool SubmitPersonalBest(const string &in mapUid, uint timeMs, bool includeLeaderboard = false) {
    if (!TokenIsValid()) {
        print("Session token not valid for some reason, reauthenticating...");
        if(!AuthCall()){
            return false;
        }
    }

    if(!CanRefreshLeaderboard()){
        print("Too soon to refresh leaderboard.");
        includeLeaderboard = false;
    }
    
    print("Submitting PB: " + mapUid + " - " + FormatTime(timeMs));

    Net::HttpRequest@ req = Net::HttpRequest();
    req.Url = API_BASE_URL + "/submit";
    req.Method = Net::HttpMethod::Post;
    req.Headers["Content-Type"] = "application/json";
    req.Headers["Authorization"] = "Bearer " + sessionData.sessionToken;
    
    Json::Value requestBody = Json::Object();
    requestBody["map_uid"] = mapUid;
    requestBody["time_ms"] = int(timeMs);
    requestBody["include_leaderboard"] = includeLeaderboard;
    req.Body = Json::Write(requestBody);
    req.Start();
    
    while (!req.Finished()) yield();
    
    if (req.ResponseCode() == 401) {
        print("Failed to submit PB. Response code: " + req.ResponseCode());
        print("Response: " + req.String());
        return false;
    }
    
    if (req.ResponseCode() != 200) {
        print("Failed to submit PB. Response code: " + req.ResponseCode());
        print("Response: " + req.String());
        return false;
    }
    
    Json::Value response = Json::Parse(req.String());
    if (response.GetType() != Json::Type::Object) {
        print("Invalid PB submission response");
        return false;
    }
    
    Json::Value result = response.Get("result", Json::Value());
    print("Full response: " + Json::Write(response));
    ProcessSubmissionResult(result, mapUid, timeMs);
    
    // Process updated leaderboard if included
    Json::Value leaderboard = response.Get("leaderboard", Json::Value());
    if (leaderboard.GetType() == Json::Type::Array) {
        ProcessLeaderboardData(leaderboard);
        campaignData.lastLeaderboardUpdate = Time::Stamp;
    }
    
    return true;
}

// Check if we need to refresh the session token
bool EnsureValidToken() {
    if (sessionData.sessionToken == "" || Time::Stamp >= sessionData.tokenExpiry) {
        print("Token expired or missing, reauthenticating...");
        return AuthCall(false, false);
    }
    return true;
}

// Get current leaderboard from backend
bool RefreshLeaderboard(bool force = false) {
    if (!force && CanRefreshLeaderboard()) {
        print("Leaderboard refresh on cooldown. " + 
              GetLeaderboardCooldownSeconds() + " seconds remaining.");
        return false;
    }
    
    if (!EnsureValidToken()) {
        print("Failed to ensure valid token for leaderboard refresh");
        return false;
    }
    
    print("Refreshing leaderboard from backend...");
    
    Net::HttpRequest@ req = Net::HttpGet(API_BASE_URL + "/leaderboard");
    req.Headers["Authorization"] = "Bearer " + sessionData.sessionToken;
    req.Start();
    
    while (!req.Finished()) yield();
    
    if (req.ResponseCode() == 401) {
        print("Session expired during leaderboard refresh, reauthenticating...");
        if (AuthCall(true, false)) {
            return true;
        }
        return false;
    }
    
    if (req.ResponseCode() != 200) {
        print("Failed to refresh leaderboard. Response code: " + req.ResponseCode());
        return false;
    }
    
    Json::Value leaderboard = Json::Parse(req.String());
    if (leaderboard.GetType() == Json::Type::Array) {
        ProcessLeaderboardData(leaderboard);
        campaignData.lastLeaderboardUpdate = Time::Stamp;
        print("Successfully refreshed leaderboard");
        return true;
    }
    
    print("Invalid leaderboard response format");
    return false;
}

// Get player's current records from backend
bool RefreshPlayerRecords() {
    if (!EnsureValidToken()) {
        print("Failed to ensure valid token for player records refresh");
        return false;
    }
    
    print("Refreshing player records from backend...");
    
    Net::HttpRequest@ req = Net::HttpGet(API_BASE_URL + "/player-records");
    req.Headers["Authorization"] = "Bearer " + sessionData.sessionToken;
    req.Start();
    
    while (!req.Finished()) yield();
    
    if (req.ResponseCode() == 401) {
        print("Session expired during player records refresh, reauthenticating...");
        if (AuthCall(false, true)) {
            return true;
        }
        return false;
    }
    
    if (req.ResponseCode() != 200) {
        print("Failed to refresh player records. Response code: " + req.ResponseCode());
        return false;
    }
    
    Json::Value playerRecords = Json::Parse(req.String());
    if (playerRecords.GetType() == Json::Type::Array) {
        ProcessPlayerRecords(playerRecords);
        print("Successfully refreshed player records");
        return true;
    }
    
    print("Invalid player records response format");
    return false;
}

// Process leaderboard data from backend
void ProcessLeaderboardData(Json::Value@ leaderboard) {
    campaignData.leaderboard.RemoveRange(0, campaignData.leaderboard.Length);
    
    for (uint i = 0; i < leaderboard.Length; i++) {
        Json::Value entry = leaderboard[i];
        if (entry.GetType() != Json::Type::Object) continue;
        
        string playerId = entry.Get("player_id", "");
        string playerName = entry.Get("player_name", "Unknown");
        uint totalScore = uint(entry.Get("total_score", 0));
        uint completedMaps = uint(entry.Get("maps_completed", 0));
        uint rank = uint(entry.Get("rank", i + 1));
        
        if (playerId != "") {
            PlayerScore@ playerScore = PlayerScore(playerId, playerName);
            playerScore.totalScore = totalScore;
            playerScore.completedMaps = completedMaps;
            campaignData.leaderboard.InsertLast(playerScore);
            
            displayNames[playerId] = playerName;
        }
    }
    
    UpdateCurrentPlayerStats();
    print("Processed " + campaignData.leaderboard.Length + " leaderboard entries");
}

// Process player records data from backend
void ProcessPlayerRecords(Json::Value@ records) {   
    int count = 0; 
    for (uint i = 0; i < records.Length; i++) {
        Json::Value record = records[i];
        if (record.GetType() != Json::Type::Object) continue;
        
        string mapUid = record.Get("map_uid", "");
        uint timeMs = uint(record.Get("time_ms", 0));
        
        if (mapUid != "" && timeMs > 0) {
            count += 1;
            campaignData.playerRecords[mapUid] = timeMs;
        }
    }    
    print("Received " + count + " player records");
}

// Process the result of a PB submission
void ProcessSubmissionResult(Json::Value@ result, const string &in mapUid, uint timeMs) {
    if (result.GetType() != Json::Type::Object) {
        print("Invalid submission result format");
        return;
    }
    
    bool success = result.Get("success", false);
    if (!success) {
        string reason = result.Get("reason", "unknown");
        if (reason == "not_pb") {
            uint currentPB = uint(result.Get("current_pb", 0));
            print("Time " + FormatTime(timeMs) + " is not a PB. Current PB: " + FormatTime(currentPB));
        } else {
            string error = result.Get("error", "Unknown error");
            print("PB submission failed: " + error);
        }
        return;
    }
    
    bool isPB = result.Get("is_pb", false);
    bool isNewCompletion = result.Get("is_new_completion", false);
    uint previousTime = uint(result.Get("previous_time", 0));
    uint newTime = uint(result.Get("new_time", 0));
    uint previousMedal = uint(result.Get("previous_medal", 0));
    uint currentMedal = uint(result.Get("current_medal", 0));
    uint currentScore = uint(result.Get("current_score", 0));
    int scoreGained = int(result.Get("score_gained", 0));
    string mapName = result.Get("map_name", "Unknown Map");

    print("New time "+newTime+" accepted for map "+mapUid);
    campaignData.playerRecords[mapUid] = newTime;
    campaignData.currentPlayerScore = currentScore;
    bool done = false;
    for (uint i = 0; i < campaignData.leaderboard.Length; i++){
        if (campaignData.leaderboard[i].accountId == campaignData.currentPlayerAccountId){
            if (isNewCompletion) {
                campaignData.leaderboard[i].completedMaps = campaignData.leaderboard[i].completedMaps + 1;
            }
            campaignData.leaderboard[i].totalScore = currentScore;
            done = true;
            break;
        }
    };
    if (!done){
        string currentPlayerDisplayName = string(displayNames[campaignData.currentPlayerAccountId]);
        PlayerScore@ tempPlayerScore = PlayerScore(campaignData.currentPlayerAccountId, currentPlayerDisplayName);
        tempPlayerScore.totalScore = currentScore;
        tempPlayerScore.completedMaps = 1;
    };
    SortLeaderboardByScore();
}

bool GetCampaignMaps() {
    print("API call: Getting maps in campaign...");
    
    string url = NadeoServices::BaseURLLive()
        + "/api/token/club/" + campaignData.clubId + "/campaign/" + campaignData.campaignId;
    
    Net::HttpRequest@ req = NadeoServices::Get("NadeoLiveServices", url);
    req.Start();
    
    while(!req.Finished()) yield();
    
    if (req.ResponseCode() != 200) {
        print("Failed to get campaign maps. Response code: " + req.ResponseCode());
        return false;
    }
    
    Json::Value json = Json::Parse(req.String());
    if (json.GetType() != Json::Type::Object) {
        print("Failed to parse campaign response JSON");
        return false;
    }
    
    Json::Value campaign = json.Get('campaign', Json::Value());
    if (campaign.GetType() != Json::Type::Object) {
        print("No campaign object found in response");
        return false;
    }
    
    Json::Value playlist = campaign.Get('playlist', Json::Value());
    if (playlist.GetType() != Json::Type::Array) {
        print("No playlist array found in campaign");
        return false;
    }
    
    campaignData.campaignMapUids.RemoveRange(0, campaignData.campaignMapUids.Length);
    
    for (uint i = 0; i < playlist.Length; i++) {
        Json::Value entry = playlist[i];
        if (entry.GetType() == Json::Type::Object) {
            string mapUid = entry.Get('mapUid', "");
            if (mapUid != "") {
                campaignData.campaignMapUids.InsertLast(mapUid);
            }
        }
    }
    
    print("Successfully loaded " + campaignData.campaignMapUids.Length + " maps from campaign");
    return true;
}

bool GetMapsInformation() {
    print("API call: Getting map information and medal times...");
    
    if (campaignData.campaignMapUids.Length == 0) {
        print("No campaign maps to get information for");
        return false;
    }
    
    string mapUidList = "";
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        if (i > 0) mapUidList += ",";
        mapUidList += campaignData.campaignMapUids[i];
    }
    
    string url = NadeoServices::BaseURLLive()
        + "/api/token/map/get-multiple?mapUidList=" + mapUidList;
    
    Net::HttpRequest@ req = NadeoServices::Get("NadeoLiveServices", url);
    req.Start();
    
    while(!req.Finished()) yield();
    
    if (req.ResponseCode() != 200) {
        print("Failed to get map information. Response code: " + req.ResponseCode());
        return false;
    }
    
    Json::Value json = Json::Parse(req.String());
    if (json.GetType() != Json::Type::Object) {
        print("Failed to parse maps information response JSON - expected object");
        return false;
    }
    
    Json::Value mapList = json.Get('mapList', Json::Value());
    if (mapList.GetType() != Json::Type::Array) {
        print("Failed to get mapList array from response");
        return false;
    }
    
    campaignData.mapData.DeleteAll();
    
    for (uint i = 0; i < mapList.Length; i++) {
        Json::Value mapInfo = mapList[i];
        if (mapInfo.GetType() != Json::Type::Object) continue;
        
        string mapUid = mapInfo.Get('uid', "");
        string mapId = mapInfo.Get('mapId', "");
        string mapName = mapInfo.Get('name', "Unknown Map");
        
        uint authorTime = mapInfo.Get('authorTime', 0);
        uint goldTime = mapInfo.Get('goldTime', 0);
        uint silverTime = mapInfo.Get('silverTime', 0);
        uint bronzeTime = mapInfo.Get('bronzeTime', 0);
        
        if (mapUid != "" && authorTime > 0) {
            MapData@ mapData = MapData(mapUid, mapId, mapName, authorTime, goldTime, silverTime, bronzeTime);
            campaignData.mapData[mapUid] = @mapData;
        }
    }
    
    print("Successfully loaded information for " + campaignData.mapData.GetSize() + " maps");
    return campaignData.mapData.GetSize() > 0;
}
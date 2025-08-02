void LoadLeaderboardFromFile() {
    string filename = SAVE_LOC;
    
    try {
        if (!IO::FileExists(filename)) {
            print("No existing leaderboard file found: " + filename);
            return;
        }
        
        IO::File file(filename, IO::FileMode::Read);
        string jsonContent = file.ReadToEnd();
        file.Close();
        
        Json::Value root = Json::Parse(jsonContent);
        if (root.GetType() != Json::Type::Object) {
            print("Invalid leaderboard file format");
            return;
        }
        
        campaignData.lastUpdate = uint64(root.Get("lastUpdate", int64(0)));

        Json::Value campaignMapsArray = root.Get("campaignMapUids", Json::Value());
        if (campaignMapsArray.GetType() == Json::Type::Array) {
            campaignData.campaignMapUids.RemoveRange(0, campaignData.campaignMapUids.Length);
            
            for (uint i = 0; i < campaignMapsArray.Length; i++) {
                string mapUid = campaignMapsArray[i];
                if (mapUid != "") {
                    campaignData.campaignMapUids.InsertLast(mapUid);
                }
            }
            // print("Loaded " + campaignData.campaignMapUids.Length + " campaign map UIDs from file");
        }

        Json::Value displayNamesObj = root.Get("displayNames", Json::Value());
        if (displayNamesObj.GetType() == Json::Type::Object) {
            displayNames.DeleteAll();
            auto nameKeys = displayNamesObj.GetKeys();
            for (uint i = 0; i < nameKeys.Length; i++) {
                string accountId = nameKeys[i];
                string displayName = displayNamesObj.Get(accountId, "Unknown Player");
                displayNames[accountId] = displayName;
            }
            // print("Loaded " + nameKeys.Length + " display names from file");
        }
        
        Json::Value mapsArray = root.Get("maps", Json::Value());
        if (mapsArray.GetType() == Json::Type::Array) {
            campaignData.mapData.DeleteAll();
            
            for (uint i = 0; i < mapsArray.Length; i++) {
                Json::Value mapObj = mapsArray[i];
                if (mapObj.GetType() != Json::Type::Object) continue;
                
                string mapUid = mapObj.Get("mapUid", "");
                string mapId = mapObj.Get("mapId", "");
                string name = mapObj.Get("name", "");
                uint authorTime = uint(mapObj.Get("authorTime", 0));
                uint goldTime = uint(mapObj.Get("goldTime", 0));
                uint silverTime = uint(mapObj.Get("silverTime", 0));
                uint bronzeTime = uint(mapObj.Get("bronzeTime", 0));
                
                if (mapUid != "") {
                    MapData@ mapData = MapData(mapUid, mapId, name, authorTime, goldTime, silverTime, bronzeTime);
                    campaignData.mapData[mapUid] = @mapData;
                }
            }
        }
        
        // Load leaderboard
        Json::Value leaderboardArray = root.Get("leaderboard", Json::Value());
        if (leaderboardArray.GetType() == Json::Type::Array) {
            campaignData.leaderboard.RemoveRange(0, campaignData.leaderboard.Length);
            
            for (uint i = 0; i < leaderboardArray.Length; i++) {
                Json::Value playerObj = leaderboardArray[i];
                if (playerObj.GetType() != Json::Type::Object) continue;
                
                string accountId = playerObj.Get("accountId", "");
                string playerName = playerObj.Get("playerName", "");
                uint totalScore = uint(playerObj.Get("totalScore", 0));
                uint completedMaps = uint(playerObj.Get("completedMaps", 0));
                
                if (accountId != "") {
                    PlayerScore@ playerScore = PlayerScore(accountId, playerName);
                    playerScore.totalScore = totalScore;
                    playerScore.completedMaps = completedMaps;
                    
                    // Load map times
                    Json::Value mapTimesObj = playerObj.Get("mapTimes", Json::Value());
                    if (mapTimesObj.GetType() == Json::Type::Object) {
                        auto timeKeys = mapTimesObj.GetKeys();
                        for (uint j = 0; j < timeKeys.Length; j++) {
                            string mapUid = timeKeys[j];
                            uint time = uint(mapTimesObj.Get(mapUid, 0));
                            playerScore.mapTimes[mapUid] = time;
                        }
                    }
                    
                    campaignData.leaderboard.InsertLast(playerScore);
                }
            }
            
            // Update current player stats
            UpdateCurrentPlayerStats();
        }
        
        print("Loaded leaderboard from file: " + filename + " (" + campaignData.leaderboard.Length + " players)");
        
    } catch {
        print("Error loading leaderboard file: " + filename);
    }
}

void SaveLeaderboardToFile() {
    print("Saving leaderboard to file...");
    
    string filename = SAVE_LOC;
    
    Json::Value root = Json::Object();
    root["campaignId"] = CAMPAIGN_ID;
    root["clubId"] = CLUB_ID;
    root["lastUpdate"] = int64(campaignData.lastUpdate);
    root["totalMaps"] = int(campaignData.campaignMapUids.Length);

    Json::Value campaignMapsArray = Json::Array();
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        campaignMapsArray.Add(campaignData.campaignMapUids[i]);
    }
    root["campaignMapUids"] = campaignMapsArray;

    Json::Value displayNamesObj = Json::Object();
    auto nameKeys = displayNames.GetKeys();
    for (uint i = 0; i < nameKeys.Length; i++) {
        string accountId = nameKeys[i];
        string displayName = string(displayNames[accountId]);
        displayNamesObj[accountId] = displayName;
    }
    root["displayNames"] = displayNamesObj;
    
    Json::Value leaderboardArray = Json::Array();
    for (uint i = 0; i < campaignData.leaderboard.Length; i++) {
        PlayerScore@ player = campaignData.leaderboard[i];
        
        Json::Value playerObj = Json::Object();
        playerObj["accountId"] = player.accountId;
        playerObj["playerName"] = player.playerName;
        playerObj["totalScore"] = int(player.totalScore);
        playerObj["completedMaps"] = int(player.completedMaps);
        playerObj["rank"] = int(i + 1);
        
        Json::Value mapTimesObj = Json::Object();
        auto mapKeys = player.mapTimes.GetKeys();
        for (uint j = 0; j < mapKeys.Length; j++) {
            string mapUid = mapKeys[j];
            uint time = uint(player.mapTimes[mapUid]);
            mapTimesObj[mapUid] = int(time);
        }
        playerObj["mapTimes"] = mapTimesObj;
        
        leaderboardArray.Add(playerObj);
    }
    root["leaderboard"] = leaderboardArray;
    
    Json::Value mapsArray = Json::Array();
    auto mapKeys = campaignData.mapData.GetKeys();
    for (uint i = 0; i < mapKeys.Length; i++) {
        string mapUid = mapKeys[i];
        MapData@ mapInfo = cast<MapData>(campaignData.mapData[mapUid]);
        
        Json::Value mapObj = Json::Object();
        mapObj["mapUid"] = mapInfo.mapUid;
        mapObj["mapId"] = mapInfo.mapId;
        mapObj["name"] = mapInfo.name;
        mapObj["authorTime"] = int(mapInfo.authorTime);
        mapObj["goldTime"] = int(mapInfo.goldTime);
        mapObj["silverTime"] = int(mapInfo.silverTime);
        mapObj["bronzeTime"] = int(mapInfo.bronzeTime);
        
        mapsArray.Add(mapObj);
    }
    root["maps"] = mapsArray;
    
    try {
        IO::File file(filename, IO::FileMode::Write);
        file.WriteLine(Json::Write(root));
        file.Close();
        print("Leaderboard saved to: " + filename);
    } catch {
        print("Error saving leaderboard file: " + filename);
    }
}
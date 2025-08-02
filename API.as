bool GetCampaignMaps() {
    print("API call: Getting maps in campaign...");
    
    string url = NadeoServices::BaseURLLive()
        + "/api/token/club/" + CLUB_ID + "/campaign/" + CAMPAIGN_ID;
    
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
            
            // print("Loaded map: " + mapName + " (Author: " + FormatTime(authorTime) + ")");
        }
    }
    
    print("Successfully loaded information for " + campaignData.mapData.GetSize() + " maps");
    return campaignData.mapData.GetSize() > 0;
}

bool GetAllMapRecords() {
    print("API call: Getting all map records...");
    
    campaignData.allRecords.DeleteAll();
    
    for (uint i = 0; i < campaignData.campaignMapUids.Length; i++) {
        string mapUid = campaignData.campaignMapUids[i];
        
        // print("Getting records for map " + (i + 1) + "/" + campaignData.campaignMapUids.Length + ": " + mapUid);
        
        array<PlayerRecord> mapRecords;
        if (!GetMapLeaderboard(mapUid, mapRecords)) {
            print("Failed to get records for map: " + mapUid);
            continue;
        }
        
        campaignData.allRecords[mapUid] = mapRecords;
        // print("Collected " + mapRecords.Length + " records for map: " + mapUid);
        
        sleep(100);
    }
    
    print("Successfully collected records for " + campaignData.allRecords.GetSize() + " maps");
    return campaignData.allRecords.GetSize() > 0;
}

bool GetMapLeaderboard(const string &in mapUid, array<PlayerRecord> &out records) {
    const uint MAX_TOTAL_RECORDS = 1000;
    const uint RECORDS_PER_REQUEST = 100;
    const string GROUP_UID = "Personal_Best";
    
    records.RemoveRange(0, records.Length);
    
    for (uint offset = 0; offset < MAX_TOTAL_RECORDS; offset += RECORDS_PER_REQUEST) {
        string url = NadeoServices::BaseURLLive()
            + "/api/token/leaderboard/group/" + GROUP_UID + "/map/" + mapUid + "/top"
            + "?length=" + RECORDS_PER_REQUEST
            + "&onlyWorld=true"
            + "&offset=" + offset;
        
        Net::HttpRequest@ req = NadeoServices::Get("NadeoLiveServices", url);
        req.Start();
        
        while(!req.Finished()) yield();
        
        if (req.ResponseCode() != 200) {
            print("Failed to get leaderboard for map " + mapUid + " at offset " + offset + ". Response code: " + req.ResponseCode());
            if (offset == 0) {
                // If first request fails, return false
                return false;
            } else {
                // If later request fails, break and return what we have
                break;
            }
        }
        
        Json::Value json = Json::Parse(req.String());
        if (json.GetType() != Json::Type::Object) {
            print("Failed to parse leaderboard response JSON for map: " + mapUid);
            if (offset == 0) return false;
            break;
        }
        
        Json::Value tops = json.Get('tops', Json::Value());
        if (tops.GetType() != Json::Type::Array || tops.Length == 0) {
            if (offset == 0) {
                print("No leaderboard data found for map: " + mapUid);
                return false;
            }
            break;
        }
        
        Json::Value topGroup = tops[0];
        if (topGroup.GetType() != Json::Type::Object) {
            if (offset == 0) return false;
            break;
        }
        
        Json::Value top = topGroup.Get('top', Json::Value());
        if (top.GetType() != Json::Type::Array) {
            if (offset == 0) return false;
            break;
        }
        
        uint batchSize = 0;
        for (uint j = 0; j < top.Length; j++) {
            Json::Value entry = top[j];
            if (entry.GetType() != Json::Type::Object) continue;
            
            string accountId = entry.Get('accountId', "");
            string playerName = entry.Get('accountId', "Player");
            uint recordTime = entry.Get('score', 0);
            uint position = entry.Get('position', 0);
            
            if (accountId != "" && recordTime > 0) {
                PlayerRecord record(accountId, playerName, recordTime, position);
                records.InsertLast(record);
                batchSize++;
            }
        }
        
        //print("  Batch " + (offset/RECORDS_PER_REQUEST + 1) + ": " + batchSize + " records");
        
        if (batchSize < RECORDS_PER_REQUEST) {
            break;
        }
        
        sleep(50);
    }
    
    return records.Length > 0;
}
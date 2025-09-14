class MapData {
    string mapUid;
    string mapId;
    string name;
    uint authorTime;
    uint goldTime;
    uint silverTime;
    uint bronzeTime;
    
    MapData() {}
    
    MapData(const string &in uid, const string &in id, const string &in mapName, uint author, uint gold, uint silver, uint bronze) {
        mapUid = uid;
        mapId = id;
        name = mapName;
        authorTime = author;
        goldTime = gold;
        silverTime = silver;
        bronzeTime = bronze;
    }
}

class PlayerScore {
    string accountId;
    string playerName;
    uint totalScore;
    uint completedMaps;
    
    PlayerScore() {
        totalScore = 0;
        completedMaps = 0;
    }
    
    PlayerScore(const string &in id, const string &in name) {
        accountId = id;
        playerName = name;
        totalScore = 0;
        completedMaps = 0;
    }
}

class CampaignData {
    string clubId;
    string campaignId;
    array<string> campaignMapUids;
    dictionary mapData; // mapUid -> MapData
    dictionary playerRecords; // mapUid -> uint (pb)
    array<PlayerScore> leaderboard;
    string currentPlayerAccountId;
    uint currentPlayerScore;
    uint currentPlayerRank;
    uint64 lastLeaderboardUpdate;
    bool isLoading;
    
    CampaignData() {
        playerRecords = {};
        currentPlayerScore = 0;
        currentPlayerRank = 0;
        lastLeaderboardUpdate = 0;
        isLoading = false;
    }
}

class SessionData{
    string sessionToken;
    uint tokenExpiry;
    bool isAuthenticated;
    bool submissionInProgress;
    string pendingMapUid;
    uint pendingTimeMs;
    bool pbCheckInProgress;
    int currentGamePb;
    string currentMapUid;
    string pbMonitoringStatus;

    SessionData() {
        pbMonitoringStatus = "Not started";
        currentMapUid = "";
        currentGamePb = -1;
        pbCheckInProgress = false;
        sessionToken = "";
        isAuthenticated = false;
        submissionInProgress = false;
    }
}
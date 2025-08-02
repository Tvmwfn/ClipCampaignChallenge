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

class PlayerRecord {
    string accountId;
    string playerName;
    uint recordTime;
    uint position;
    
    PlayerRecord() {}
    
    PlayerRecord(const string &in id, const string &in name, uint time, uint pos) {
        accountId = id;
        playerName = name;
        recordTime = time;
        position = pos;
    }
}

class PlayerScore {
    string accountId;
    string playerName;
    uint totalScore;
    uint completedMaps;
    dictionary mapTimes; // mapUid -> uint (best time)
    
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
    array<string> campaignMapUids;
    dictionary mapData; // mapUid -> MapData
    dictionary allRecords; // mapUid -> array<PlayerRecord>
    array<PlayerScore> leaderboard;
    string currentPlayerAccountId;
    uint currentPlayerScore;
    uint currentPlayerRank;
    uint64 lastUpdate;
    bool isLoading;
    
    CampaignData() {
        currentPlayerScore = 0;
        currentPlayerRank = 0;
        lastUpdate = 0;
        isLoading = false;
    }
}
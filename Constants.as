const array<string> HEX_CHARS = {"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"};

const array<array<uint>> SCORING_TABLE = {
    {20,16,11,6,1},  // White maps
    {25,20,14,8,2},  // Green maps  
    {30,24,17,11,4}, // Blue maps
    {35,28,21,14,7}, // Red maps
    {40,33,25,18,10} // Black maps
};

const array<string> TIER_NAMES = {"White", "Green", "Blue", "Red", "Black"};
const array<string> MEDAL_NAMES = {"Author", "Gold", "Silver", "Bronze", "Finish"};

string SaveLoc(){
    return IO::FromStorageFolder("leaderboard_" + campaignData.clubId + "_" + campaignData.campaignId + ".json");
}

const vec3 AUTH_BUTTON = vec3(0.3, 0.9, 0.6);
const vec3 GOLD_BUTTON = vec3(0.15, 1, 0.7);
const vec3 SILV_BUTTON = vec3(0, 0, 0.6);
const vec3 BRON_BUTTON = vec3(0.1, 0.8, 0.5);
const vec3 FINI_BUTTON = vec3(0.56, 0.5, 0.7);
const vec3 NOFI_BUTTON = vec3(0, 0, 0);

bool overlayVisible = false;
const bool hasPermissions = OpenplanetHasPaidPermissions();
vec2 overlayPos = vec2(20, 200);
vec2 overlaySize = vec2(300, 120);
vec2 leaderboardPos = vec2(100, 100);
vec2 leaderboardSize = vec2(600, 400);
vec2 pluginPos = vec2(100,100);
vec2 pluginSize = vec2(600,400);

uint g_minScore = 0;
uint g_maxScore = 0;
bool g_scoresCalculated = false;

UI::Texture@ AuthorTex;
UI::Texture@ GoldTex;
UI::Texture@ SilverTex;
UI::Texture@ BronzeTex;
UI::Texture@ FinishTex;

dictionary displayNames;
CampaignData@ campaignData = CampaignData();
SessionData@ sessionData = SessionData();
string currentMapUid = "";
//  bool isInCampaignMap = false;
bool initialLoadComplete = false;

const string API_BASE_URL = "https://cwvjhptjqdfqfirvzbjx.supabase.co/functions/v1/clip_campaign";
const uint64 LEADERBOARD_COOLDOWN = 5 * 60; // 5 minutes in seconds
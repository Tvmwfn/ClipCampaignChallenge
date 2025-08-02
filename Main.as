[Setting name="Show overlay in map"]
bool showOverlay = true;
[Setting name="Show leaderboard"]
bool showLeaderboard = false;
[Setting name="Show plugin menu"]
bool showPluginmenu = false;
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
string currentMapUid = "";
bool isInCampaignMap = false;

void Main() {
    @AuthorTex = UI::LoadTexture("Assets/Author.png");
    @GoldTex = UI::LoadTexture("Assets/Gold.png");
    @SilverTex = UI::LoadTexture("Assets/Silver.png");
    @BronzeTex = UI::LoadTexture("Assets/Bronze.png");
    @FinishTex = UI::LoadTexture("Assets/Finish.png");
    print("Clip Campaign Challenge plugin loaded");

    GetCurrentPlayerInfo();    
    
    LoadLeaderboardFromFile();    
}
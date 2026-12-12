// JoeyDial: speed dial Joey (the mechanic) on one key and he brings your car to you, repaired.
//
// A ViceHook plugin (.asi). It remembers the car you last drove. Press the key (F11 by
// default, JoeyDial.ini [keys] call=) on foot and, after a short call, that car is parked
// beside you, fixed and clean. If the car is gone (despawned or wrecked), Joey brings a
// fresh one of the same model, as he does in the game. The model is kept in JoeyDial.ini,
// so it works after a restart too.
#include <windows.h>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

#include "main.h"
#include "natives.h"

namespace {

HMODULE g_module;
std::string g_ini;
int g_callKey = VK_F11;
DWORD g_ringMs = 2500;      // the call
DWORD g_driveMs = 3500;     // Joey on his way
volatile LONG g_pressed = 0;

Vehicle g_car{};            // the car Joey brings
uint64_t g_carModel = 0;    // its 64-bit model key, for a fresh one when it is gone
bool g_ownCar = false;      // we marked g_car as a mission entity (so it does not despawn)

Vector3 vec(float x, float y, float z) {
    Vector3 v;
    v.x = x, v.y = y, v.z = z;
    return v;
}

Ped me() { return PLAYER::PLAYER_PED_ID(); }
Vehicle myVehicle() { return PED::GET_VEHICLE_PED_IS_USING(me(), FALSE); }
// The 64-bit model key (the natives header's GET_ENTITY_MODEL is typed 32-bit).
uint64_t modelKey(Entity e) { return vh::invoke<uint64_t>(0x6DEF2C9A2589560Cull, e); }

bool alive(Vehicle v) { return v.valid() && ENTITY::DOES_ENTITY_EXIST(v) && !ENTITY::IS_ENTITY_DEAD(v); }

int parseKey(const char* s) {
    if (!s || !*s) return 0;
    if ((s[0] == 'F' || s[0] == 'f') && s[1] >= '1' && s[1] <= '9') {
        int n = atoi(s + 1);
        if (n >= 1 && n <= 24) return VK_F1 + n - 1;
    }
    if (_strnicmp(s, "NUMPAD", 6) == 0 && s[6] >= '0' && s[6] <= '9' && !s[7]) return VK_NUMPAD0 + (s[6] - '0');
    if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X')) return int(strtol(s, nullptr, 16));
    if (!s[1] && ((s[0] >= 'A' && s[0] <= 'Z') || (s[0] >= '0' && s[0] <= '9'))) return s[0];
    if (!s[1] && s[0] >= 'a' && s[0] <= 'z') return s[0] - 32;
    if (!_stricmp(s, "INSERT")) return VK_INSERT;
    if (!_stricmp(s, "HOME")) return VK_HOME;
    if (!_stricmp(s, "END")) return VK_END;
    if (!_stricmp(s, "DELETE")) return VK_DELETE;
    if (!_stricmp(s, "PRIOR")) return VK_PRIOR;
    if (!_stricmp(s, "NEXT")) return VK_NEXT;
    return 0;
}

void loadIni() {
    char buf[64];
    GetPrivateProfileStringA("keys", "call", "F11", buf, sizeof(buf), g_ini.c_str());
    if (int k = parseKey(buf)) g_callKey = k;
    g_ringMs = GetPrivateProfileIntA("joey", "ringMs", 2500, g_ini.c_str());
    g_driveMs = GetPrivateProfileIntA("joey", "driveMs", 3500, g_ini.c_str());
    GetPrivateProfileStringA("car", "model", "0", buf, sizeof(buf), g_ini.c_str());
    g_carModel = _strtoui64(buf, nullptr, 0);
    // Write the defaults once, so the file shows what can be changed.
    if (GetFileAttributesA(g_ini.c_str()) == INVALID_FILE_ATTRIBUTES) {
        WritePrivateProfileStringA("keys", "call", "F11", g_ini.c_str());
        WritePrivateProfileStringA("joey", "ringMs", "2500", g_ini.c_str());
        WritePrivateProfileStringA("joey", "driveMs", "3500", g_ini.c_str());
    }
}

void saveModel() {
    char buf[32];
    snprintf(buf, sizeof(buf), "0x%016llX", (unsigned long long)g_carModel);
    WritePrivateProfileStringA("car", "model", buf, g_ini.c_str());
}

// Remembers the car the player drives. It is kept from despawning (a mission entity of ours)
// unless a mission already owns it; the previous car is let go.
void track() {
    Vehicle v = myVehicle();
    if (!v.valid() || v == g_car) return;
    if (g_ownCar && alive(g_car)) ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED(reinterpret_cast<Any>(&g_car));
    g_car = v;
    g_ownCar = false;
    if (!ENTITY::IS_ENTITY_A_MISSION_ENTITY(v)) {
        ENTITY::SET_ENTITY_AS_MISSION_ENTITY(v, TRUE, TRUE);
        g_ownCar = true;
    }
    uint64_t m = modelKey(v);
    if (m && m != g_carModel) {
        g_carModel = m;
        saveModel();
    }
    char line[96];
    snprintf(line, sizeof(line), "JoeyDial: tracking car model 0x%016llX%s", (unsigned long long)m,
             g_ownCar ? "" : " (a mission's car)");
    logLine(line);
}

void repair(Vehicle v) {
    VEHICLE::SET_VEHICLE_FIXED(v);
    VEHICLE::SET_VEHICLE_ENGINE_HEALTH(v, 1000.f);
    VEHICLE::SET_VEHICLE_BODY_HEALTH(v, 1000.f);
    VEHICLE::SET_VEHICLE_PETROL_TANK_HEALTH(v, 1000.f);
    VEHICLE::SET_VEHICLE_DIRT_LEVEL(v, 0.f);
    for (int t = 0; t < 8; t++) VEHICLE::SET_VEHICLE_TYRE_FIXED(v, t);
}

bool groundZ(Vector3 at, float* z) {
    Vector3 normal;
    float found = 0;
    at.z += 50.f;
    if (!MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD(at, reinterpret_cast<Any>(&found), reinterpret_cast<Any>(&normal)))
        return false;
    *z = found;
    return true;
}

void callJoey() {
    if (myVehicle().valid()) return showNotification("Joey: You're already in a car, man.");
    if (!alive(g_car) && !g_carModel) {
        Vehicle last = PLAYER::GET_PLAYERS_LAST_VEHICLE();
        if (alive(last)) {
            g_car = last;
            g_carModel = modelKey(last);
            saveModel();
        }
    }
    if (!alive(g_car) && !g_carModel) return showNotification("Joey: Which car? Drive one first and I'll know.");

    showNotification("Calling Joey...");
    WAIT(g_ringMs);
    showNotification("Joey: Yeah, I got you. On my way.");
    WAIT(g_driveMs);
    if (myVehicle().valid()) return showNotification("Joey: Looks like you found a ride. Call me later.");

    Ped p = me();
    float heading = ENTITY::GET_ENTITY_HEADING(p);
    // Beside and a little behind the player, facing the same way.
    Vector3 at = ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(p, vec(3.0f, -2.0f, 0));
    float z;
    if (groundZ(at, &z)) at.z = z + 0.5f;

    Vehicle v = g_car;
    if (!alive(v)) {
        if (!spawnVehicle(g_carModel, at, heading, &v)) return showNotification("Joey: Can't get it out here, sorry.");
        ENTITY::SET_ENTITY_AS_MISSION_ENTITY(v, TRUE, TRUE);
        g_car = v;
        g_ownCar = true;
    } else {
        ENTITY::SET_ENTITY_COORDS(v, at, FALSE, FALSE, FALSE, FALSE, -1.0f);
        ENTITY::SET_ENTITY_HEADING(v, heading);
    }
    VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY(v, FALSE, 0, FALSE);
    repair(v);
    showNotification("Joey: Your ride's right here. Fixed it up too.");
    logLine("JoeyDial: car delivered");
}

void onKey(DWORD key, WORD, BYTE, BOOL, BOOL isWithAlt, BOOL wasDownBefore, BOOL isUpNow) {
    if (int(key) == g_callKey && !isUpNow && !wasDownBefore && !isWithAlt) InterlockedExchange(&g_pressed, 1);
}

void scriptMain() {
    for (;;) {
        if (PLAYER::PLAYER_PED_ID().valid()) {
            track();
            if (InterlockedExchange(&g_pressed, 0)) callJoey();
        } else {
            InterlockedExchange(&g_pressed, 0);
        }
        WAIT(100);
    }
}

}  // namespace

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        g_module = module;
        char path[MAX_PATH];
        DWORD n = GetModuleFileNameA(module, path, MAX_PATH);
        std::string s(path, n);
        size_t dot = s.find_last_of('.');
        g_ini = (dot == std::string::npos ? s : s.substr(0, dot)) + ".ini";
        loadIni();
        scriptRegister(module, scriptMain);
        keyboardHandlerRegister(onKey);
    } else if (reason == DLL_PROCESS_DETACH) {
        scriptUnregister(module);
        keyboardHandlerUnregister(onKey);
    }
    return TRUE;
}

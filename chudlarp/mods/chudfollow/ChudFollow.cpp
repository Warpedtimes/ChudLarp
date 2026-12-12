// ChudFollow: traffic follow for ChudLarp's smart keyboard throttle.
//
// While you drive, finds the car ahead in your lane (nearest vehicle at points
// ahead, checked to be in front, in the lane and going your way), and works out
// a gas cap (0..1) that keeps its speed with a gap of about 4 m + 1.4 s. The cap
// goes to larp through a small shared block ("Local\ChudLarpFollow"); larp
// applies it only while the gas key is tapped, never while it is held solid,
// and only with `smart_throttle = 1` and `traffic_follow = 1` in controls.ini.
// No car ahead: no cap. ChudFollow.ini: [follow] gapM, gapS, range.
#include <windows.h>
#include <cmath>
#include <cstdio>
#include <string>

#include "main.h"
#include "natives.h"

namespace {

#pragma pack(push, 1)
struct Block {
    uint32_t magic;  // "FOLW"
    uint32_t pad;
    uint64_t tickMs;
    float cap;       // 0..1, >= 1 = no cap
    float leadM;     // gap to the car ahead, m (0 = none)
};
#pragma pack(pop)

constexpr uint32_t kMagic = 0x574C4F46;
volatile Block* g_block = nullptr;
std::string g_ini;
float g_gapM = 4.0f, g_gapS = 1.4f, g_range = 55.0f;

float iniFloat(const char* key, float def) {
    char buf[32];
    char d[32];
    snprintf(d, sizeof(d), "%g", def);
    GetPrivateProfileStringA("follow", key, d, buf, sizeof(buf), g_ini.c_str());
    float v = static_cast<float>(atof(buf));
    return std::isfinite(v) && v > 0 ? v : def;
}

void publish(float cap, float lead) {
    if (!g_block) return;
    g_block->cap = cap;
    g_block->leadM = lead;
    g_block->tickMs = GetTickCount64();
    g_block->magic = kMagic;
}

Vector3 add(Vector3 a, Vector3 b, float k) { return Vector3{a.x + b.x * k, a.y + b.y * k, a.z + b.z * k}; }

struct Lead {
    bool found = false;
    float gap = 0;     // bumper to bumper, roughly
    float speed = 0;   // m/s along our heading
};

Lead findLead(Vehicle mine, Vector3 pos, Vector3 fwd) {
    Lead best;
    const float steps[] = {6, 10, 15, 21, 28, 36, 45, 55};
    for (float d : steps) {
        if (d > g_range) break;
        Vector3 at = add(pos, fwd, d);
        Vehicle v = VEHICLE::GET_CLOSEST_VEHICLE(at, 4.0f, 0, 70);
        if (!v.valid() || v == mine || !ENTITY::DOES_ENTITY_EXIST(v)) continue;
        Vector3 o = ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS(mine, ENTITY::GET_ENTITY_COORDS(v, FALSE));
        if (o.y < 2.5f || std::fabs(o.x) > 2.4f || o.y > g_range + 5) continue;  // not ahead in the lane
        Vector3 vf = ENTITY::GET_ENTITY_FORWARD_VECTOR(v);
        float same = vf.x * fwd.x + vf.y * fwd.y;
        if (same < 0.6f) continue;  // crossing or oncoming
        float gap = o.y - 4.8f;     // centre to centre, less about a car length
        if (!best.found || gap < best.gap) {
            best.found = true;
            best.gap = gap < 0 ? 0 : gap;
            best.speed = ENTITY::GET_ENTITY_SPEED(v) * same;
        }
        break;  // the nearest step with a lane car is the leader
    }
    return best;
}

void scriptMain() {
    float integ = 0.35f;
    ULONGLONG last = GetTickCount64();
    for (;;) {
        WAIT(0);
        ULONGLONG now = GetTickCount64();
        float dt = (now - last) / 1000.0f;
        last = now;
        if (dt > 0.2f) dt = 0.2f;
        Ped me = PLAYER::PLAYER_PED_ID();
        Vehicle car = me.valid() ? PED::GET_VEHICLE_PED_IS_USING(me, FALSE) : Vehicle{};
        if (!car.valid() || VEHICLE::GET_PED_IN_VEHICLE_SEAT(car, -1) != me) {
            publish(1.0f, 0);
            integ = 0.35f;
            continue;
        }
        Vector3 pos = ENTITY::GET_ENTITY_COORDS(car, FALSE);
        Vector3 fwd = ENTITY::GET_ENTITY_FORWARD_VECTOR(car);
        float v = ENTITY::GET_ENTITY_SPEED(car);
        Lead lead = findLead(car, pos, fwd);
        if (!lead.found) {
            publish(1.0f, 0);
            integ = 0.35f;
            continue;
        }
        float want = g_gapM + g_gapS * v;
        float target = lead.speed + 0.35f * (lead.gap - want);
        if (target < 0) target = 0;
        if (target > lead.speed + 6) target = lead.speed + 6;
        float err = target - v;
        float cap;
        if (err < -3.0f || lead.gap < 2.0f) {
            cap = 0.0f;  // closing fast: off the gas (you brake)
            integ = 0.15f;
        } else {
            integ += 0.05f * err * dt;
            if (integ < 0.05f) integ = 0.05f;
            if (integ > 0.9f) integ = 0.9f;
            cap = integ + 0.10f * err;
            if (cap < 0) cap = 0;
            if (cap > 1) cap = 1;
        }
        publish(cap, lead.gap);
    }
}

}  // namespace

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        char path[MAX_PATH];
        DWORD n = GetModuleFileNameA(module, path, MAX_PATH);
        std::string s(path, n);
        size_t dot = s.find_last_of('.');
        g_ini = (dot == std::string::npos ? s : s.substr(0, dot)) + ".ini";
        g_gapM = iniFloat("gapM", g_gapM);
        g_gapS = iniFloat("gapS", g_gapS);
        g_range = iniFloat("range", g_range);
        HANDLE h = CreateFileMappingW(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE, 0, sizeof(Block), L"Local\\ChudLarpFollow");
        if (h) g_block = static_cast<volatile Block*>(MapViewOfFile(h, FILE_MAP_WRITE, 0, 0, sizeof(Block)));
        publish(1.0f, 0);
        scriptRegister(module, scriptMain);
    } else if (reason == DLL_PROCESS_DETACH) {
        scriptUnregister(module);
    }
    return TRUE;
}

# JoeyDial

A ViceHook plugin: press **F11** on foot to call Joey, who brings the last car you drove to you
(repaired, placed beside you). If that car is gone, Joey brings the same model.

- Needs ViceHook 0.6.1 (github.com/0x000NULL/vicehook). Put `ViceHook.dll` and `JoeyDial.asi` in larp's `mods` folder.
- `JoeyDial.ini` (made on first run): `[keys] call=` key, `[joey] ringMs/driveMs` delays, `[car] model` saved model.
- In ChudLarp, soft triggers moved to Shift+F11 so plain F11 is free.

Build (VS 2022): `cmake -B build -DVH_SDK=<vicehook>/SDK && cmake --build build --config Release`

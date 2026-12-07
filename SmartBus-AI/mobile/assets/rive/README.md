# Rive Exported Assets Directory

All 9 Rive CLI source projects live in `../rive_projects/` and have been verified (`0 errors, 0 warnings`) with `rive <project> --verify`:
- `smartbus_logo`
- `bus_route_drive`
- `onboarding_hero`
- `login_character`
- `gps_pulse`
- `loading_bus`
- `success_check`
- `empty_state`
- `notification_bell`

Exporting signed `.riv` binaries requires a Rive account session (`rive login`). Once authenticated, run:
```powershell
cd mobile/rive_projects
foreach ($p in @("smartbus_logo","bus_route_drive","onboarding_hero","login_character","gps_pulse","loading_bus","success_check","empty_state","notification_bell")) {
  rive $p --publish=local --output-dir=../assets/rive
}
```
The Flutter `RiveAnimationWidget` automatically loads `assets/rive/<name>.riv` when present and renders a matching interactive vector animation fallback otherwise.

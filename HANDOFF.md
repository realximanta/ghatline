# GHATLINE M9 — vehicle collection

- Active branch `feat/m9-vehicles`, stacked on M8 commit `94f939c`. No merge or release.
- Existing Kaveri plus Nilgiri crossover, Satpura off-road SUV and Konkan touring hatchback. Original visual silhouettes and RPM-driven sound loops. The M9.1 detailed visual pass remains separate.
- Park and switch off before using the vehicle selector in the existing menu; no switching while walking, moving, cranking, flooded, or carrying a rider. Each vehicle holds its own fuel, tyres, wear and battery for the session. Satpura uses 2H/rear drive by default; stop and press 7 for 4H. No menu redesign.
- Local verified: original M2 physics stdout unchanged vs M8, existing M5–M8 scene checks passed, 55 comparative dynamics checks and 44 identity checks. See `docs/testing/M9.md` for integrated verification and the PC playtest.
- Owner authorizes M9.1 only after M9 checks pass, with six GPT-6.2 Astra Ultra workers. After M9.1, wait for the owner's physical playtest and explicit approval; no merge or release without approval.

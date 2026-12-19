# GHATLINE M14 — Windows release preparation

- Baseline: `feat/m13-optimization-qa`. Milestone candidates are parallel work delivered in a dependency-ordered PR stack. No merge or release without owner approval.
- Implemented: Standalone portable archive with exact source identity, required notices, dependency inventory and file-integrity manifest; original asset audit and native clean extraction/relaunch test.
- Verification: 14 archive tests and 10 audit policy tests passed locally; CI validates the exact Windows ZIP, clean launch and preserved saved Career.
- Pending: The owner tests M12, M13 and M14 separately. Physical wheel and HD 4600 timings and separate release approval are not provided by hosted CI.
- The owner intends to test each milestone’s Windows ZIP individually after its checks pass. No individual pre-build playtest gate was requested for these three milestones. Do not infer physical hardware compatibility or publish an official Windows release.

# Changelog

## 0.1.0 - Milestone 1 (2026-12-08)

- Godot 4.7 project, landscape, mobile renderer.
- Data model: series, teams, drivers (stats, traits, morale, contracts,
  pre-contracts, injuries), car parts, tracks, staff, sponsors, career state.
- Content: Meridian Formula Championship with 10 teams, 20 race drivers,
  8 free agents, 4 youth prospects, 9 tracks, an 11-round calendar, 6 part
  types, 60 staff, 9 sponsors.
- Story start: you inherit Brannigan Racing from your jailed uncle.
- Points: 25-18-15-12-10-8-6-4-2-1 plus 1 point for the fastest lap if the
  driver finishes in the top 10. Count-back tie-break.
- Injuries in three tiers (light, serious, career-ending), with news headlines
  for the serious ones.
- Seeded random numbers that survive save and load.
- Save/load: 6 career slots, backup copy, refuses saves from newer versions,
  autosave when the app goes to the background.
- Mod folders can add or override content.
- Placeholder menu: new career, load, delete, team overview.
- Headless unit tests and GitHub Actions that run them and build a debug APK.

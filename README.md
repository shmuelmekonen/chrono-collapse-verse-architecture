# Chrono Collapse — UEFN & Verse Multiplayer Architecture

**Live Island Code:** `6143-0484-5050`  
**Engine & Stack:** Unreal Editor for Fortnite (UEFN), Verse, Scene Graph, UMG & Custom UI Materials

---

## Overview

**Chrono Collapse** is a fast-paced 16-player Free-For-All (FFA) competitive arena built in UEFN. Instead of a traditional health bar, every player spawns with a live **180-second countdown clock**. Combat revolves around stealing time from opponents, securing map objectives (**Time Cores**), and utilizing 4 distinct classes to outlast the lobby before time runs out.

This repository showcases the core Verse gameplay architecture, Scene Graph components, custom HUD state management, and performance optimizations powering the experience.

---

## System Architecture

The codebase follows a **Mediator (Coordinator-Managers)** pattern with deterministic initialization to prevent circular dependencies and startup race conditions:

- **`game_coordinator.verse`**: Central entry point (`OnBegin`). Injects dependencies and boots all subsystems in a deterministic order before spawning the main match loop concurrently.
- **`match_manager.verse`**: Core game state machine (`Waiting` -> `Setup` -> `Active` -> `Ended`), combat time-stealing math, kill attribution windows, storm phase escalation, and `QuickSort` end-of-round leaderboard ranking.
- **`ui_manager.verse`**: Controls custom UMG widgets (`WBP_TimeHUD`, `WBP_ClassSelection`, `WBP_CyberPopup`, `WBP_MatchSummary`) using **Version Tokens** to prevent async timer race conditions on overlapping popups.
- **`data_manager.verse` & `data_types.verse`**: Manages cross-session persistent player data (`<persistable>` immutable profiles stored in `weak_map` to prevent memory leaks).
- **`sonar_manager.verse`**: Handles the _Netrunner_ class wall-hack pulse using squared distance checks (`DistanceSquared`) and VFX object pooling with target deduplication.
- **`time_core_manager.verse` & `chrono_core_component.verse`**: Scene Graph component logic for interactive map objectives with component hierarchy caching and async respawn cycles.
- **`loadout_manager.verse` & `loadout_station.verse`**: Scene Graph save/load loadout pads integrated with persistent player flags.
- **`scene_graph_auditor.verse`**: Automated runtime validation tool verifying Scene Graph entity hierarchies, colliders, animations, and light components on startup.
- **`logger.verse`**: Channel-based debug logging system toggleable per subsystem directly from the UEFN editor.

---

## Key Technical Highlights

- **Memory Safety:** Per-player runtime states and persistent cloud profiles use `weak_map(player, ...)` for automatic garbage collection upon player disconnect.
- **Async Concurrency:** Round loops, respawn timers, and UI animations run via structured concurrency (`spawn`, `race`, `Sleep`) with cancellation token cleanup (`cancelable`).
- **Performance Optimization:** Scene Graph descendant queries are cached once during `OnBeginSimulation`, and spatial proximity scans avoid expensive square-root operations via `DistanceSquared`.

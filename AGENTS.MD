# \# AGENTS.md — Master Mind

# 

# \## 1. Game Overview

# \* \*\*Working Title:\*\* Master Mind

# \* \*\*Genre:\*\* Autobattler-style tactics (inspired by \*Teamfight Tactics\*) with chess-based combat that is \*\*manual by default\*\*.

# \* \*\*Perspective \& Visuals:\*\* 3D top-down view using handcrafted 2D billboarded sprites.

# \* \*\*Target Platforms:\*\* Web, Windows, Linux, macOS, Console, Mobile.

# \* \*\*Current Milestone:\*\* Design \*(Next: Prototype)\*

# \* \*\*Core Loop:\*\* Buy troops → merge \*\*3x identical troops\*\* (1★ → 2★ → 3★) → stack tag synergies → fight manual chess combat with \*\*Agility-based move order\*\* → earn gold → upgrade/reorganize across \*\*regular, elite, and boss stages\*\*.

# 

# \## 2. Tech Stack

# \* \*\*Engine:\*\* Godot 4.8

# \* \*\*Language:\*\* GDScript

# 

# \## 3. Project Structure

# \* Organize by \*\*major system\*\*, co-locating each object's scene and script (e.g., `enemies/pawn/pawn.tscn` + `pawn.gd`).

# \* \*\*Assets:\*\* All art and music live in `assets/`.

# \* \*\*Data:\*\* Game configs (troops, stars, synergies, shop odds, stages) live in JSON (e.g., `data/`).

# \* \*\*Autoloads:\*\* Keep global singletons minimal (e.g., `EventBus` for cross-system signals).

# 

# \## 4. Architecture \& Hard Invariants

# 

# \### Hard Invariants (Never Break)

# \* \*\*Editor-First Scenes:\*\* All world, board, and UI hierarchies must be authored in `.tscn` scenes—never instantiate grids or layouts purely in code.

# \* \*\*Scope Lock:\*\* Only edit files required for the assigned task; report any removed/changed public APIs or compatibility shims.

# \* \*\*Non-Destructive Assets:\*\* Agents may add new placeholder art/music under `assets/`, but never modify, overwrite, or delete existing assets.

# \* \*\*Release-Safe Wiring:\*\* Never rely on `assert()` inside runtime getters/methods; validate required nodes once on startup with `push\_error()` + early return.

# \* \*\*Occupancy Lifecycle:\*\* Separate reserved/intended tile occupancy from visual animation so async moves/attacks cannot desync state.

# 

# \### Architecture \& Extraction

# \* \*\*Composition + State Machines:\*\* Prefer composed nodes communicating via signals; use State Machines for complex entities/flows (units, combat, AI, rounds).

# \* \*\*Extracted Components:\*\* When splitting a god class or bloated scene, mount a `Components` container (`Node3D` or `Node`) under the owner and co-locate extracted components under `components/<name>/` (`.tscn`/`.gd`).

# \* \*\*Pure Rules Exception:\*\* Keep stateless logic (move legality, pathing, synergy math, merge checks) in `RefCounted` helpers rather than scene nodes.

# \* \*\*Size Budgets:\*\* Soft target \~150–200 lines per script (review trigger \~300); split unrelated state dictionaries or `##` sections.

# 

# \### Coordinators \& Wiring

# \* \*\*Anti-Facade:\*\* Do not wrap every child getter/setter in 1-line forwarding methods; expose component references (e.g., `occupancy`, `highlighter`) for low-level queries and keep only high-level commands on the parent.

# \* \*\*Wiring \& Lifecycle:\*\* Declare scene/component slots under `@export\_group("Scene References")` with fallback `get\_node\_or\_null(^"...")` resolution in a helper. Keep `\_ready()` declarative (fallback → validate → ordered `setup()` → connect signals → emit `\*\_ready`), and keep `EventBus` emissions in coordinators rather than leaf helpers.

# \* \*\*Cross-Platform:\*\* Account for mouse, touch, console, UI scaling, and Web/Mobile constraints.

# 

# \## 5. Zip Delivery \& Verification Handoff

# \* \*\*Workflow:\*\* Unpack the project `.zip`, edit in place, re-pack into a `.zip`, and return it with a concise summary of changed files and any API/shim changes.

# \* \*\*Verification:\*\* Human playtesting is required; every handoff must include a step-by-step \*\*Verification Checklist\*\* for Godot.


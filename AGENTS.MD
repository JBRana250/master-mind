# AGENTS.md — Master Mind

## 1\. Game Overview

* **Working Title:** Master Mind
* **Genre:** Autobattler-style tactics (inspired by *Teamfight Tactics*) with chess-based combat that is **manual by default**.
* **Perspective \& Visuals:** 3D top-down view using handcrafted 2D billboarded sprites.
* **Target Platforms:** Web, Windows, Linux, macOS, Console, Mobile.
* **Current Milestone:** Design *(Next: Prototype)*
* **Core Loop:**

  1. Buy troops from the shop.
  2. Merge **3x identical troops** to upgrade them (1-star → 2-star → 3-star).
  3. Build synergies between troops sharing the same tag/grouping for powerful effects.
  4. Enter chess-style combat — move order is determined by each unit's **Agility stat** rather than strict alternating turns.
  5. Defeat the opponent, earn gold, return to the shop to upgrade/reorganize.
  6. Repeat across **regular stages**, **elite stages**, and **boss stages** until the end.

## 2\. Tech Stack

* **Engine:** Godot 4.8
* **Language:** GDScript

## 3\. Project Structure

* Organize by **major system**, co-locating each object's scene and script inside its subdirectory.

  * Example:

    * `enemies/pawn/pawn.tscn`
    * `enemies/pawn/pawn.gd`
* **Assets:** All art and music live inside `assets/`.
* **Data:** Game data (troops, synergies, stages, stats, shop tables, etc.) lives in **JSON** files.

## 4\. Architecture \& Conventions

* **Composition over Inheritance:** Use the Composition pattern. Communicate between components via **signals/events** to keep nodes decoupled.
* **State Machines:** Use State Machines to drive behavior for complex objects (e.g., units, combat flow, AI, shop/round phases).
* **Editor-First \& Scene-Driven (Hard Rule):**

  * Everything must be editable in the Godot editor and visually represented with actual scenes—do **not** build world/UI hierarchies purely in code.
  * *Example:* Do not instantiate an entire board/grid in code. Create a scene containing the actual `MeshInstance3D` nodes.
* **Cross-Platform Awareness:** Keep Web, Mobile, Console, and Desktop targets in mind for input, UI scaling, and performance.

Single Responsibility \& No God Classes: Each script/component owns one clear concern. Orchestrators coordinate child components; they do not embed domain rules (e.g., Board should not compute chess move/capture offsets).



Size \& Complexity Budgets (Soft Targets): Aim to keep scripts around \~150–200 lines (hard review trigger at \~300 lines) and functions focused on one step. If a script needs multiple unrelated ## doc sections or 3+ dictionaries of unrelated state, split it into composed child nodes/helpers.



Pure Rules vs. Scene State: Extract deterministic queries (movement legality, pathing, synergy math, merge checks) into small helper/service classes (RefCounted or pure functions) rather than Node3D scenes.



No Direct Autoload Coupling Inside Leaf Components: Prefer explicit wiring or signals from a parent coordinator; keep EventBus emissions in coordinator/controller scripts rather than scattered across helpers.



Explicit Occupancy Lifecycle: Separate reserved/intended occupancy from visual animation so async movement/attacks cannot desync \_units\_by\_tile.



Extracted Components Hierarchy: When extracting behavior from a god class or bloated scene, attach a Components container node (e.g., Node3D for 3D scenes, Node for generic/2D scenes) directly under the owner node, and place each extracted component as a child of Components.



Component Subdirectory Convention: Co-locate each extracted component’s scene and script under components/<component-name>/ (e.g., board/components/board\_highlighter/board\_highlighter.tscn + .gd, or board/components/board\_occupancy/board\_occupancy.gd).



Pure Rules Exception: Pure, stateless logic that needs no scene tree (like chess move/capture math) can stay as a RefCounted helper class rather than a Components child node, while stateful/visual/tree-bound extractions must live under Components.



Coordinator Wiring: The parent node finds/exports references to its Components/\* children and coordinates them via signals—components should not reach up with brittle get\_parent().get\_parent() paths.

## 5\. Assets \& Boundaries

* **Scope:** Only modify files strictly required for the assigned task. Do not refactor, rename, or touch unrelated systems.
* **Art \& Music:** Agents may generate **new** placeholder/initial art and music inside `assets/` when needed for a task, but **must never modify, overwrite, or delete existing assets**.

## 6\. Agent Delivery Workflow (Zip-Based)

1. Receive the project `.zip` archive from the developer.
2. Unpack the archive and make edits directly inside the project structure.
3. Re-pack the updated project into a `.zip` and return it.
4. Provide a concise summary of what changed (files added/modified).

## 7\. Verification \& Testing

* **Human-Verified:** The human developer handles all playtesting and in-editor verification.
* **Required Handoff:** For every task completed, the agent must include a **Verification Checklist**—a clear, step-by-step list of criteria for the developer to test in Godot to confirm the feature or fix works as intended.


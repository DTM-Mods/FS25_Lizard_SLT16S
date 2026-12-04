---

description: "Task list for the SLT 16G-X baseline (retro-spec of shipped 1.2.2.0)"
---

# Tasks: Lizard SLT 16G-X Auto-Telescope (baseline)

**Input**: Design documents from `/specs/001-slt16s-baseline/`

**Prerequisites**: plan.md, spec.md

Checked tasks are done in source 1.2.2.0. Unchecked tasks are open work.

## Phase 1: Setup

- [x] T001 Procedural model build in blender/build_lizard_slt16s.py
- [x] T002 Headless export (blender/export_i3d.py) and finalize (blender/finalize_i3d_and_xml.py)
- [x] T003 Verified runtime zip and install (blender/install_verified_zip.py using shared build_zip.py)

## Phase 2: Foundational

- [x] T004 Two-component telescoping frame with component joint (xml template in finalize_i3d_and_xml.py)
- [x] T005 Vehicle type and specializations registered in modDesc.xml

## Phase 3: User Story 1 - Self-load and transport (P1)

- [x] T006 [US1] Fold animation: hood 0-1 s, then swing and lift 1-11 s (finalize_i3d_and_xml.py `foldingLift`)
- [x] T007 [US1] Implement sizing and telescope timed to the swing segment (scripts/AutoTelescopeSensor.lua, swingStart/EndFoldTime)
- [x] T008 [US1] Full retraction when empty, ignoring stale targets (scripts/AutoTelescopeSensor.lua)
- [x] T009 [US1] Strap lock for folded loads (scripts/HeaderStrapLock.lua, HeaderStrapLockEvent.lua)
- [x] T010 [US1] Hood-gated power-pack sound (scripts/PowerPackSound.lua)
- [ ] T011 [US1] In-game test: full load cycle with header, forage header and 3-point implement; log.txt clean

## Phase 4: User Story 2 - Hitch choice (P1)

- [x] T012 [US2] Gooseneck auto-level while unhitched, frozen when attached (scripts/AutoTelescopeSensor.lua)
- [x] T013 [US2] Ball / Pin tongue: one welded mesh, 1.45 m straight tube, coupler, link chains (build_lizard_slt16s.py 1E-3)
- [x] T014 [US2] Hitch configurations with objectChanges and per-config hose sets (finalize_i3d_and_xml.py)
- [ ] T015 [US2] In-game test: Ball / Pin on pickup, tractor low hitch, tractor pin hitch; tight-turn wheel clearance
- [ ] T016 [US2] In-game test: Gooseneck on pickup and semi

## Phase 5: User Story 3 - LiDAR pod (P2)

- [x] T017 [US3] Pod post lift, active glow, black lens and 12 Hz strobe (scripts/SensorPod.lua; build_pod/build_pod_strobe)
- [ ] T018 [US3] In-game test on both hitch types (dark idle, lit/strobing unfolded, Ball / Pin rise and fall)

## Phase 6: User Story 4 - Shop configuration (P3)

- [x] T019 [US4] Tires, beacons, DOT stripes, frame/accent/rim colours (finalize_i3d_and_xml.py)
- [x] T020 [US4] Delete paths tolerate half-loaded shop previews (scripts/HeaderStrapLock.lua deleteStraps)
- [ ] T021 [US4] In-game test: 30+ rapid option switches with no freeze

## Phase 7: Polish & Release

- [x] T022 Remove coplanar faces: coupler vs nose, crank bar vs grip
- [ ] T023 Scan the whole model for remaining coplanar or z-fighting faces
- [ ] T024 Fix log warnings: topArm#color -> materialTemplateName; topArm file should be the .xml not the .i3d
- [ ] T025 ModHub release prep: full GIANTS-template description, at least 3 in-game 1600x900 screenshots, GIANTS TestRunner pass

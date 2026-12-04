# Implementation Plan: Centre telescope rod always stays inside its barrel

**Branch**: `002-center-rod-tracking` | **Date**: 2026-12-04 | **Spec**: [spec.md](spec.md)

## Summary

The rod (`centerTelescopeRod_vis`) is on the front component, and the barrel (`telescopeLockCyls_vis`) is
on the rear component. Any joint drift between the two makes the rod leave the barrel. Fix: mount the rod
on a pivot node at its front anchor, and make that pivot a Cylindered `movingPart` with
`isActiveDirty="true"`. Its `referencePoint` (`centerRodRef`) sits on the barrel axis on the rear
component, so the game re-aims the rod into the barrel every frame.

## Technical Context

- **Base-game support**: Cylindered.lua movingPart `#referencePoint`, `#referenceFrame`,
  `#isActiveDirty` (permanently updated, with a distance threshold so idle frames are skipped).
  Verified in gameSource.zip, Cylindered.lua l.274-311.
- **Files**: `blender/build_lizard_slt16s.py` (pivot `centerRodPivot` with rotation 0 180 0 so local +Z
  points rearward; rod mesh rebuilt in pivot space; `centerRodRef` on `rearFrame_vis_group`) and
  `blender/finalize_i3d_and_xml.py` (movingPart entry).

## Constitution Check

| Principle | Status |
|---|---|
| III. Reproducible build | PASS: changes made in the build script and the finalize template only |
| IV. Robust scripts | PASS: no Lua; base-game feature |
| V. Clean geometry | PASS: this is the fix for a geometry-crossing defect |
| VI. Verify | Check in Blender that the aimed rod axis passes through the barrel axis at 0 and 5 m extension; XML/mapping checks |

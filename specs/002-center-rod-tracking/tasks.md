# Tasks: Centre telescope rod always stays inside its barrel

- [x] T001 [US1] Add `centerRodPivot` (front anchor, rotation 0 180 0) and rebuild the rod mesh in pivot space (blender/build_lizard_slt16s.py)
- [x] T002 [US1] Add `centerRodRef` on the barrel axis on the rear component (blender/build_lizard_slt16s.py)
- [x] T003 [US1] Add movingPart `centerRodPivot` with referencePoint/referenceFrame `centerRodRef` and isActiveDirty (blender/finalize_i3d_and_xml.py)
- [x] T004 [US1] Build, export and finalize; verify pivot rotation, mappings and that the rod geometry is unchanged in world space
- [x] T005 [US1] Version 1.2.3.0 and PATCH_NOTES entry
- [ ] T006 [US1] In-game test: rough-ground drive with a load, tight turns, full extend/retract

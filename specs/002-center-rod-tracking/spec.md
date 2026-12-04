# Feature Specification: Centre telescope rod always stays inside its barrel

**Feature Branch**: `002-center-rod-tracking`

**Created**: 2026-12-04

**Status**: Implemented (1.2.3.0), untested in game

**Input**: User description: "Fix this so the rod stops drifting outside of the tube. The tube is a solid piece and the rod running through it is a solid piece; they cannot cross."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Rod never leaves the barrel (Priority: P1)

Wherever the trailer is (driving, turning, on rough ground, extending or retracting, loaded or empty), the
chrome centre rod enters the barrel mouth on the rear half dead-centre and runs inside it. It is never
seen beside, above or through the barrel wall.

**Why this priority**: The user has reported this many times. It is a visible defect on the main
telescoping feature.

**Independent Test**: Drive the loaded trailer over rough ground and through tight turns, and
extend/retract it. Watch the barrel mouth: the rod stays centred.

**Acceptance Scenarios**:

1. **Given** the front and rear halves flex or offset relative to each other, **When** the trailer moves,
   **Then** the rod re-aims every frame so its axis passes through the barrel's axis.
2. **Given** the frame telescopes 0 to 5 m, **Then** the rod stays inside the barrel through the whole
   stroke.
3. **Given** the trailer is parked and idle, **Then** the rod tracking costs nothing noticeable, and the
   vehicle can still go to sleep.

### Edge Cases

- After loading a save with the two halves slightly skewed, the rod still enters the barrel.
- In multiplayer, every client aims the rod locally from the synced component positions.

## Requirements *(mandatory)*

- **FR-001**: The rod MUST be aimed every frame at a reference point on the barrel axis (rear component),
  pivoting at its front anchor (front component).
- **FR-002**: The rod's radius and clearances MUST stay inside the barrel bore and the front guide sleeves.
- **FR-003**: No new network traffic; only base-game Cylindered behaviour is used.

## Success Criteria *(mandatory)*

- **SC-001**: Zero frames with the rod visibly outside the barrel during a 10-minute rough-ground drive
  with a load.

## Assumptions

- The two halves are separate physics components joined by a component joint. Physics solvers allow small
  joint drift, so visual-only meshes on different components cannot be made "solid" against each other
  with collisions. Collisions between the two components would also fight the joint and shake the
  trailer. The rod must therefore follow the barrel instead.

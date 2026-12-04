# Feature Specification: Lizard SLT 16G-X Auto-Telescope (baseline)

**Feature Branch**: `001-slt16s-baseline`

**Created**: 2026-12-04

**Status**: Implemented (1.2.2.0). This is a retro-spec: it describes the shipped mod so that future
changes can be specified against it.

**Input**: User description: "Convert this to the GitHub SDD spec kit."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Self-load and transport a header (Priority: P1)

The player parks the trailer behind a header, forage header or 3-point implement and presses X. The
power-pack hood opens, then the lift arm swings out to the rear and the player attaches the implement.
Pressing X again lifts and swings the implement forward onto the bed. The frame telescopes to fit the
implement's length, and the hood closes once everything is folded. The straps then lock the load for the
road.

**Why this priority**: Loading and carrying headers is the reason the trailer exists.

**Independent Test**: Buy the trailer, attach a header, run one full unfold, attach and fold cycle, and
drive it on a road.

**Acceptance Scenarios**:

1. **Given** the trailer is folded and empty, **When** the player presses X, **Then** the hood opens fully
   before the lift starts moving, and the lift swings out to the loading position.
2. **Given** a header is attached at the rear, **When** the player folds, **Then** the lift swings it
   forward. The frame extends just enough for the header (0 to +5.0 m, with a 0.5 m margin) in step with
   the swing, and the hood closes only after the lift is completely folded.
3. **Given** the trailer is unloaded and folded empty, **Then** the frame retracts fully to its shortest
   length with all sliding ribs stacked.
4. **Given** a load is folded onto the bed, **Then** the straps lock it, and they release before the
   next unfold.

---

### User Story 2 - Choose how the trailer hitches (Priority: P1)

In the shop, the player picks the hitch type. **Gooseneck / Kingpin** (default, free) connects to a pickup
bed ball or a semi fifth wheel. **Ball / Pin Hitch** (+$1,200) replaces the whole gooseneck with an
A-frame tongue that connects to a pickup ball, a tractor low hitch or a tractor pin hitch.

**Why this priority**: It decides which vehicles can tow the trailer at all.

**Independent Test**: Buy one trailer of each type, then hitch each to every supported vehicle class.

**Acceptance Scenarios**:

1. **Given** Gooseneck is selected, **When** a pickup with a bed ball approaches, **Then** the neck
   auto-levels to the hitch height while unhitched, and freezes its angle once attached.
2. **Given** Ball / Pin is selected, **Then** no gooseneck part is visible. The tongue, coupler, safety
   chains, its own electric cable and an extinguisher on the left tongue leg are shown instead.
3. **Given** Ball / Pin is hitched to a tractor, **When** the tractor turns sharply, **Then** its rear
   wheels do not clip the A-frame, because the straight tongue is about 1.45 m long.
4. **Given** either type is hitched, **Then** the electric hose connects to the right point for that type.

---

### User Story 3 - LiDAR pod shows the sensor working (Priority: P2)

The LiDAR pod shows when the auto-length sensor is working. It is dark when not in use. While the lift is
unfolded, or the fold or telescope is moving, it glows and gives a faint, visible strobe (about 12 Hz). The pod
also rises on a round post and lowers again after folding: 0.45 m out of the support-stand housing on the
Ball / Pin version, and 0.20 m out of the neck on the Gooseneck version (added in 1.2.3.0).

**Why this priority**: It gives feedback and character, but loading works without it.

**Independent Test**: Run an unfold and fold cycle on each hitch type and watch the pod.

**Acceptance Scenarios**:

1. **Given** the trailer is folded and idle, **Then** both pod types are dark (black lens) and the
   Ball / Pin pod is down.
2. **Given** the player presses X, **Then** the pod lights and strobes, and the Ball / Pin pod rises in
   about 1 s.
3. **Given** the lift is unfolded, **Then** the pod stays up, lit and strobing.
4. **Given** the lift finishes folding, **Then** about 1.5 s later the strobe stops, the glow turns off
   and the Ball / Pin pod slides back down.

---

### User Story 4 - Configure the trailer in the shop (Priority: P3)

The player can choose:
- tires: HybridTrac or CrossTrac (+$500)
- warning beacons
- DOT stripes
- main frame colour
- accent colour
- rim colour, including Chrome (+$1,000)

**Independent Test**: Click through every option in the shop quickly. The preview updates each time, and
the game never freezes.

**Acceptance Scenarios**:

1. **Given** the shop preview is open, **When** options are switched rapidly, **Then** half-loaded preview
   copies are deleted cleanly, with no error loop.

### Edge Cases

- A vehicle deleted before `onLoad` completes, such as a shop preview, must delete without errors.
- Save and multiplayer join must restore the telescope length, the frozen gooseneck angle and the strap
  state, without reusing stale load targets.
- People on foot and unpowered objects never trigger the gooseneck auto-level.
- The power-pack engine sound plays only while the hood is open, and only if the Beans & Alpacas DLC is
  installed. Without it, the game logs one warning and nothing breaks.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The trailer MUST measure the attached implement and extend the frame 0 to 5.0 m to fit it
  (+0.5 m margin), timed with the swing part of the fold.
- **FR-002**: The fold sequence MUST open the hood before any lift motion, and close it only after the
  lift is fully folded.
- **FR-003**: The shop MUST offer the hitch choice Gooseneck / Kingpin (semitrailerCar, semitrailer) or
  Ball / Pin (trailerCar, trailerLow, trailer). Each choice shows only its own parts and uses its own
  electric hose set.
- **FR-004**: The gooseneck MUST auto-level only while unhitched and only for powered, drivable vehicles
  with a compatible hitch. Its angle MUST be frozen once attached.
- **FR-005**: The LiDAR pod MUST be dark when inactive, and lit with a faint 12 Hz strobe while the lift
  is unfolded or moving. The Ball / Pin pod MUST also rise and lower.
- **FR-006**: Straps MUST lock a folded load and release before unfolding.
- **FR-007**: The power-pack sound MUST play only with the hood open, and only from the owner's
  installed DLC.
- **FR-008**: Every script's delete path MUST tolerate partially loaded vehicles.
- **FR-009**: Visible meshes MUST NOT z-fight or clip, including against towing vehicles in normal turns.

### Key Entities

- **Hitch configuration**: the selected input-attacher-joint configuration. It decides which parts are
  visible, the joint types and the hose set.
- **Fold state**: the normalized fold animation time. 0 = folded for transport; 0 to 0.09 is the
  hood-only segment; 0.09 to 0.64 is the swing and telescope; 1 = unfolded for loading.
- **Implement size**: the store size of the attached implement, which sets the target frame extension.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A full load cycle (unfold, attach, fold, strap) works for a header, a forage header and a
  3-point implement, with zero Lua errors in log.txt.
- **SC-002**: Both hitch types connect to every supported vehicle class on the first try.
- **SC-003**: Rapid shop option switching (30+ changes) causes no freeze and no errors.
- **SC-004**: The mod passes the GIANTS TestRunner and the ModHub checklist in the constitution.

## Assumptions

- Target: FS25 1.25.1.x on PC, singleplayer and multiplayer. This is not a crossplay or console variant,
  because it uses extra Lua scripts.
- English is the only shipped language for now.
- In-game verification of 1.2.x is still pending; see `PATCH_NOTES.md`.

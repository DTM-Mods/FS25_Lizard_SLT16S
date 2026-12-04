# 1.2.5.0 - 2026-12-04 - Centre rod set can never pass through itself

- The red swing ram no longer clips through the black swing carriage beam. The beam sweeps over the ram, so the ram and its base mount now run under it (centre Y 0.835, was 0.94). The grease fittings moved to the side of the ram and the base pin was shortened. A Blender sweep check over 0-90 deg in 5 deg steps finds no overlap between the ram, rod or hardware and any other part.
- The centre rod can no longer pass through its guides, ribs or barrel. The barrel now rides on the front frame, moved by the same telescope animation as the ribs, and the rod is fixed straight. They are one rigid set, so they stay aligned whatever the physics does to the rear half. The old rod aiming (1.2.3.0) followed the rear half and swung the rod out of the guides, so it has been removed.

# 1.2.4.0 - 2026-12-04 - Tight telescope fit, solid centre section, black rod caps

- Inner sliding rails are now 0.184 x 0.224 m in the 0.19 x 0.23 m sleeve, about 3 mm per side (was 7.5 mm).
- The wear-shoe collar at the telescope mouth has a 0.189 x 0.229 m bore that fits around the rail (was a 0.238 x 0.278 m hole). Rib sleeves, rail sensor strip and index bosses were resized to clear it.
- New collisions for the inner rails (full length, including the part exposed when extended), the front deck, the centre rod and the rear barrel. You can no longer walk through the centre section.
- Fixed the flicker where the centre tube seemed to bend or pass through itself depending on where you stood (z-fighting from gaps of 1-2 mm). The barrel bore is now 56 mm round the 48 mm rod (was 50), the guide and rib bores are 58 mm (was 52), the wiper ring is 55 mm (was 49), and the outer sleeve now ends inside the collar instead of overlapping its bore.
- The centre rod's end caps, collars and bolts are now black, separate from the chrome rod.

# 1.2.3.0 - 2026-12-04 - Centre rod can no longer leave its barrel

- LiDAR strobe easier to see: bright white flash at 8 Hz (was faint cyan at 12 Hz).
- Gooseneck LiDAR pod now rises 0.20 m (about 8 in) on a round post out of the neck while active, and lowers when the lift is folded.
- The chrome centre telescope rod is now re-aimed every frame into its barrel on the rear half (base-game Cylindered movingPart, isActiveDirty), so flex or drift between the two frame halves can no longer put it outside the tube. Spec: specs/002-center-rod-tracking.

Untested in game. Rod world geometry unchanged at rest (verified in Blender); XML and mappings pass.

# 1.2.2.0 - 2026-12-04 - Tongue rework, LiDAR and hood timing

- Ball / Pin tongue: one welded frame with rounded seams and a tapered nose; straight tongue tube lengthened so the A-frame starts about 1.45 m behind the hitch (tractor rear wheels no longer clip it in tight turns).
- Real safety chains with interlocking links.
- Fixed flickering (z-fighting) where the tongue met the coupler and at the end of the support-stand crank grip.
- LiDAR pod stays up and strobing the whole time the lift is unfolded; both pods are dark (black lens) when not in use; strobe flash brighter.
- Power-pack hood opens before the lift starts moving and closes only after the lift is completely folded (fold sequence now 11 s; auto-telescope timing adjusted to match).

Untested in game. Lua syntax, telescope/gooseneck regression tests and simulated pod sequences pass.

# 1.2.1.0 - 2026-12-04 - Fix shop freeze

- Fix an endless error loop that froze the game in the shop: when a preview trailer was removed before it finished loading, the strap clean-up crashed on missing lists, the removal never completed and the game retried every frame (HeaderStrapLock.lua deleteStraps).

# 1.2.0.0 - 2026-12-04 - Ball / pin hitch option and LiDAR strobe

- New shop option "Hitch": Gooseneck / Kingpin (default, free) or Ball / Pin Hitch (+$1,200).
- Ball / Pin Hitch replaces the whole gooseneck with an A-frame tongue, ball coupler and safety chains; hooks to pickup balls (trailerCar), tractor low hitches (trailerLow) and pin hitches (trailer). The fire extinguisher sits on the left tongue leg, and the electric cable has its own coil and hose point on the tongue.
- Ball / Pin version: the LiDAR pod sits on a round post in the support-stand housing; it rises 0.45 m while loading/unloading (X fold/swing or frame telescoping) and slides back down 1.5 s after movement stops.
- Both versions: the pod gives a faint cyan strobe while in use (rapid ~12 Hz flicker).

Untested in game. Lua syntax and a simulated fold sequence (lift, strobe, drop) pass; XML parses; all new nodes are mapped. Source only; no ZIP.

# 1.1.4.0 - 2026-12-03 - Fully retract the empty trailer

- Retract the empty trailer to its shortest length, with the sliding ribs fully stacked.
- Clear the departing load from length detection immediately; discard stale load targets from saves or multiplayer initialization on the next update.
- Finish retraction at exactly zero instead of leaving a small residual extension.

Untested in game. Lua syntax, 46 empty/load/fold/save/network regression assertions, the 1,015 attached-gooseneck assertions, and XML/file-reference/node-mapping checks pass. Engine animation and physics are mocked in controller tests. Source only; no ZIP or installation performed.

Installed to the mods folder at user request on 2026-12-03; verified archive and installed SHA-256 readback.

# 1.1.3.0 ? 2026-12-03 ? Freeze the gooseneck once attached

- Capture and hold the current gooseneck angle as soon as the trailer connects to a truck.
- Stop height detection, spring settling and proximity-driven adjustment while attached.
- Ignore people on foot and unpowered objects; the unhitched sensor considers only powered, drivable vehicles with compatible semitrailer hitches.
- Preserve the attached angle through save/network initialization and allow pre-hitch adjustment again after detaching.

All Lua syntax checks and 1,015 regression assertions pass, including 1,000 attached updates with stale targets and varying update intervals: zero attached height scans or gooseneck animation writes. Frame extension remains available. In-game loaded near/away reproduction still needs testing. No ZIP or installation performed.

# 1.1.2.0 ? 2026-12-03 ? Restore the hood back and proper hinges

- Close the missing hinge-side hood panel.
- Replace the two loose hinge barrels with attached leaves, interleaved knuckles, pins and fasteners at the original hood pivot.
- Keep the existing louvers, rubber stops, sounds and opening motion.

Verified closed-panel coverage and 46 opening positions with no added-part intersections against the fixed hinges, pins, engine or tray. Scope check confirms 234 existing objects unchanged; scripts/textures match installed 1.1.1.0 byte-for-byte and vehicle settings are unchanged apart from node mappings. Export/XML/reference/mapping checks passed. Actual game testing pending. No ZIP or installation performed.

# 1.1.1.0 ? 2026-12-03 ? Rubber boots on all four valve levers

- Add a black accordion dust boot where each of the four lever shafts enters the valve block.
- Give each boot six rounded ribs, a seated base flange and a narrow upper shaft collar.

Verified four closed hollow boot meshes, shaft/neighbor clearance and exported black-rubber material assignments. Export/XML/reference/mapping checks pass. In-game appearance remains untested. No ZIP or installation performed.

# 1.1.0.0 ? 2026-12-03 ? Hood stops, ventilation and power-pack audio

- Add four rubber stops between the red engine tray and closed hood so the cover has visible support.
- Replace the marked front panel with five angled louvers and real ventilation gaps.
- Run the Beans & Alpacas Cargo Tricycle engine loop while the lid is raised, with a 5,600 RPM audio target; stop it when the lid closes.
- Reference the installed DLC sound directly. No DLC audio files are included in this mod; the matching expansion must be installed and mounted for that sound.

Verified four closed-hood contact points, five clear vent gaps, and stop clearance from 5 to 45 degrees. All Lua syntax and 13 sound lifecycle/RPM assertions pass with mocked audio functions; XML/references/mappings pass. Actual audible sound, GLS RPM response and in-game behavior remain untested. No ZIP or installation performed.

# 1.0.9.0 ? 2026-12-03 ? Detailed fire extinguisher

- Rebuild the extinguisher as a smooth pressure bottle with a curved heel, domed shoulder and narrow neck.
- Add a brass valve, pressure gauge with printed dial, sculpted squeeze lever, rounded carry handle, safety pin and wire pull ring.
- Replace the angular hose with a smooth flexible hose and hollow discharge nozzle.
- Use thin hollow retaining straps with metal buckle frames and release tabs.
- Add a curved ABC extinguisher instruction label and fixed red paint independent of trailer accent colors.

Model, gooseneck clearances, UVs and exported material/texture assignments verified. Export and XML/reference/mapping checks passed. In-game appearance remains untested. No ZIP or installation performed.

# 1.0.8.0 ? 2026-12-03 ? Add the two marked shaft guides

- Add matching hollow guide housings to the two bare front crossmembers marked in the screenshot.
- Seat both housings on mounting feet around the centre shaft, matching the existing sliding guides.
- Keep a 4 mm radial shaft clearance; shaft and moving ribs clear both added housings at 21 extension positions across the full 5 metres.

Export and XML/reference/mapping checks passed. These are model supports on the front frame; actual loaded in-game operation remains untested. No ZIP or installation performed.

# 1.0.7.0 ? 2026-12-03 ? Clear the swing cylinder's base mount

- Replace the solid pedestal intrusion with an open clevis and bored upper/lower pivot supports.
- Lower the pedestal below the cylinder's swept space and connect its foot to the chassis crossmember.
- Support the upper clevis ear from behind the cylinder sweep.

All three moving cylinder meshes checked against the mount at 91 positions through the 90-degree swing: no surface intersections. Export and XML/reference/mapping checks pass. Dynamic in-game appearance remains untested. No ZIP or installation performed.

# 1.0.6.0 ? 2026-12-03 ? Blue filter and black reservoir bands

- Change the circled hydraulic filter canister to fixed blue paint.
- Make both thin tank bands solid black around all four sides.
- Keep these finishes independent of configurable trailer accent colors.

Exported material assignments/colors, two closed four-sided band meshes, XML/references/mappings verified. In-game appearance remains untested. No ZIP or installation performed.

# 1.0.5.0 ? 2026-12-03 ? Strengthen the telescoping frame connection

- Give the rear chassis its own matching joint anchor so loading a shifted or tilted component does not define its anchor from the front body's current pose.
- Increase solver iterations on both chassis bodies from 30 to 128 to improve loaded constraint stability.
- Explicitly lock translation and rotation on all axes with unlimited constraint force, a nonbreakable joint, and no collision between the overlapping frame halves.

Untested under load in game. Native game Lua joint-loader/constructor checks pass for 15 extension/offset/tilt cases. XML, file references and mappings pass. No ZIP or installation performed.

# 1.0.4.0 ? 2026-12-03 ? Continuous rounded jack crank

- Replace the crank's square arm and overlapping shaft pieces with one continuous round bar.
- Both elbows now have smooth 40 mm centreline bends; the rubber grip and outboard support remain in place.
- Closed mesh verified; full rotation still clears all 36 fixed front meshes at 181 sampled positions. Export, XML, reference and mapping checks passed. In-game operation remains untested.

# 1.0.3.0 ? 2026-12-03 ? Give the landing-jack crank room to turn

- Move the crank arm and rubber grip out beyond the front apron and valve tray.
- Extend the shaft with an outboard bearing bracket and a bored jack output support.
- Full 360-degree rotation checked at 181 positions against all 36 fixed front visual meshes, with no surface intersections. In-game use remains untested.

# 1.0.2.0 ? 2026-12-03 ? Release straps before unloading

- Pressing X removes the attached cargo straps immediately before the swivel starts.
- Attached cargo can be strapped and locked only when the arm is stopped in the lengthwise travel position.
- Returning to travel automatically secures the load after the folding motion stops.
- Clear stale locks and native deck belts when an attached load is outside travel position; Q no longer shows the cargo strap warning there.
- Multiplayer uses the server-accepted lock state, including rejected requests to strap cargo outside travel position.

Untested in game. All Lua syntax checks and 23 regression assertions pass using native game folding and belt functions with mocked engine/network operations. XML, 49 resource references, and 218 mappings pass. No ZIP or installation performed.

# 1.0.1.0 ? 2026-12-03 ? Four photographed visual repairs

- Square the engine hood lid to its enclosure.
- Clear the central chrome rod from fixed crossmembers and sliding ribs; add open guide sleeves on lowered saddles.
- Replace the exposed apron crank with a short supported jack crank and grip. Add a full valve mounting tray with supported brackets and inward hose routing.
- Move the reservoir filter away from the tower, add a round filter head and fittings, and detail the stepped filler cap.

- Correct material references to the installed DDS textures.

Untested in game. Export, XML/resource/mapping checks, sampled rod motion geometry and rendered visual verification passed; details in HANDOFF.md.

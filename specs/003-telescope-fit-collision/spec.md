# Feature Specification: Tight telescope fit and solid centre section

**Status**: Implemented in source 1.2.4.0, untested in game. **Input**: "That inside sleeve should have zero gap that we can see... make sure it all has a collision... I can walk right through that whole center section." Also: "make that end cap black... not the same color as the tube."

- **FR-001**: The inner rails MUST fit the outer sleeves and the mouth collar with a gap of 3 mm or less per side, with no shared face planes.
- **FR-002**: The inner rails (full length), front deck, centre rod and barrel MUST have collision, so players and objects cannot pass through them.
- **FR-003**: The rod's end caps and bolts MUST use a black material (tank_band_black_mat), not the rod chrome.
- **Test (T001, open)**: In game, extend the frame fully and walk into the centre section from each side. Check the collar gap at full and zero extension.
- **FR-004**: Surfaces that face each other inside the rod, barrel and sleeve area MUST be at least 6 mm apart, or one MUST end inside the other part, so there is no view-dependent flicker (user: 'it's proximity based').
- **FR-005 (NON-NEGOTIABLE)**: The centre rod, guides, rib sleeves and barrel MUST never pass through each other, ever, for any reason. They all sit on the front component, and the barrel is moved by the telescopeFrame animation. This replaces the rod aiming from spec 002.
- **FR-006 (NON-NEGOTIABLE)**: No moving part may ever clip through another part, at any point of its travel. Every moving assembly is checked by a sweep test (blender sweep script, 5 deg steps) before handover, with zero overlaps.

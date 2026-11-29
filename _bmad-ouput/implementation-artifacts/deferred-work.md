- source_spec: `_bmad-ouput/implementation-artifacts/spec-mobile-delivery-5km-goong.md`
  summary: Make post-create device-stock refresh best-effort so a completed order is never reported as failed.
  evidence: `OrdersApiService.quickReorder` awaited `refreshDevice` after a successful create before this story; a refresh failure can invite a duplicate retry even though the backend already created the order.
- source_spec: `_bmad-ouput/implementation-artifacts/spec-mobile-delivery-5km-goong.md`
  summary: Separate successful reorder creation from subsequent order-list refresh failure.
  evidence: `OrderProvider.quickReorder` awaited `loadOrders()` after creation before this story, so a list-refresh failure can be shown as an order failure and release the screen duplicate-tap guard.
- source_spec: `_bmad-ouput/implementation-artifacts/spec-redraw-sequence-diagrams.md`
  summary: Render or export corrected SEQ 12 through a pinned diagrams.net tool and inspect the new outer alt fragment for overlap or clipping.
  evidence: XML, page, cell, and geometry invariants pass, but the environment could not render diagrams.net output; visual inspection of SEQ 12 would settle this medium-impact unverified risk.
- source_spec: `_bmad-ouput/implementation-artifacts/spec-streamline-low-risk-fast-path.md`
  summary: Add an executable routing-conformance check for lightweight, Build-short, diagnosis, and epic routes.
  evidence: The current routing examples are narrative walkthroughs; a small deterministic checker could detect contradictory gate wording or missing expected route outcomes, but implementing it is separate from this documentation-only harness refinement.

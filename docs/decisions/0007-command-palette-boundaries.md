# 0007: Command palette boundaries and lifecycle

Status: Accepted, implemented in the unreleased checkout.

## Context

Searchable actions need Core data for headless consumers, while sheet/panel lifecycle requires SwiftUI and AppKit. Putting the palette in ShortcutKitUI would require settings UI dependencies; a separate package would require public integration seams and separate release coordination. Input cancellation follows [ADR 0001](0001-event-matching-fixes-belong-in-shortcutfield.md): matcher behavior remains upstream.

## Decision

Ship ShortcutKitCommands as an optional fourth library in the same package/release. Core owns Sendable Command and CommandList data, filtering, and action metadata. Commands owns synchronous main-actor providers, aggregation, presentation sessions, SwiftUI sheet integration, and AppKit panel hosting. Commands directly depends on ShortcutField 2.5.0 for window-scoped keyboard ownership. Core never depends outward on presentation products.

## Contracts

Registry actions use structured ActionRef identities; custom sources require unique stable namespaces and command IDs. Registry-first source order is preserved for empty queries and score ties. Providers enumerate fast in-memory snapshots without mutation or blocking I/O and explicitly invalidate after external data changes. Registry notifications publish after mutation.

Every presentation owns its snapshot, selection, subscription, debounce generation, and actual-window ownership token. Teardown cancels old work and releases ownership. Upstream interruption cancels sequences/throttling and queued continuous work without synthesizing terminal-zero delivery; unrelated monitors and Carbon hotkeys are unaffected.

Execution synchronously resolves fresh eligibility, invokes while local activation exists, then dismisses only the captured generation. Registry dispatch targets the current active handler, not the originating window. Applications requiring isolated window targets use separate registries or explicit custom closures. Continuous actions receive one magnitude-1 tick. Existing programmatic events and hint policy remain intact.

The public presentation surface is a sheet modifier with SwiftUI onDismiss and a retained panel. Replacement sheets consume pending intent from onDismiss. A standalone embedded view, async sources, history/frecency, grouping, and nested navigation are outside v1. Sheet environment inheritance and standalone panel app/system defaults are distinct contracts.

## Consequences

Adopters can use headless command data without installing presentation UI. Independent sessions can coexist without shared selection or observation lifetimes. Real IME, accessibility, external-app focus, Spaces/full-screen, and macOS 13 acceptance require platform verification in addition to deterministic tests; no simulated check establishes those runtime claims.

# Architecture (planned)
SwiftUI, SwiftData, TMDB, Keychain. Separate metadata, ownership, purchase transactions, viewing events, queues and universe orders. Preserve stable IDs and manual overrides. Use migrations and backups; never reset user data. No required account or telemetry. Detailed schema pending 0.1.
Build 1: iOS 17 minimum, XcodeGen project, SwiftData models MediaTitle, Ownership, ViewingEvent, Purchase with UUID links and integer minor-unit money. Manual test entry, owned-only library, all-title tracker. Explicit migration strategy and referential integrity checks pending.

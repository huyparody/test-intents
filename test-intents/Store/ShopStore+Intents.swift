import Foundation

// This POC's own adapters. In a real project this file is what you replace —
// see `Intents/PortingExample.swift` for the same thing against a different
// codebase. Note that `ShopStore`'s synchronous methods satisfy the protocol's
// `async` requirements without any changes.

extension ShopStore: ShopIntentsDataSource {}
extension AppNavigation: ShopIntentsRouter {}

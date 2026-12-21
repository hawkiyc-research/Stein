import Foundation

extension Homebrew {
    // Never let an implicit dependency update a live participant, or install an
    // additional item outside the consent dialog. The caller owns process checks.
    @MainActor package func replace(_ change: Update, by caller: SteinComponent,
                                    whenIdle: @MainActor () throws -> Void) async throws {
        let expected: SteinComponent = caller == .application ? .updater : .application
        guard Bundle.main.bundleIdentifier == caller.identifier, change.item.component == expected,
              inventory.prefix.path == change.item.prefix, !change.item.pinned,
              change.target.range(of:#"^[0-9]+\.[0-9]+\.[0-9]+$"#, options:.regularExpression) != nil,
              change.target.compare(change.item.version,options:.numeric) == .orderedDescending else {
            throw Preview.unsafe
        }
        let before = try await inventory.read()
        guard before.contains(change.item), before.contains(where: { $0.component == caller }) else { throw Preview.unsafe }
        let plan = try await preview(change,installed:before)
        guard plan.root == change, plan.dependencies.isEmpty,
              try inventory.component(expected) == change.item else { throw Preview.unsafe }
        try whenIdle()
        try await apply(change)
        try await verify(change,installed:inventory.read())
    }
}

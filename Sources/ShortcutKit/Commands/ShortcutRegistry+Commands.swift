import Foundation

package extension ShortcutRegistry {
    func registryCommands() -> [Command] {
        activeBindings().groups.flatMap { group in
            group.entries.filter(\.includeInPalette).map { entry in
                let ref = ActionRef(contextID: entry.contextID, actionID: entry.actionID)
                return Command(
                    id: .action(ref),
                    displayName: String(localized: entry.displayName),
                    subtitle: String(localized: entry.description ?? group.displayName),
                    keywords: entry.searchKeywords.map { String(localized: $0) },
                    shortcut: entry.effectiveShortcuts.first
                ) { [weak self] in
                    guard let self,
                          activeBindings().groups.contains(where: { group in
                              group.contextID == ref.contextID && group.entries.contains {
                                  $0.actionID == ref.actionID && $0.includeInPalette
                              }
                          })
                    else { return }
                    dispatch(ref)
                }
            }
        }
    }
}

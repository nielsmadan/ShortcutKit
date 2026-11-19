import SwiftUI

public extension View {
    func commandPalette(isPresented: Binding<Bool>, palette: CommandPalette,
                        onDismiss: (() -> Void)? = nil) -> some View
    {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            CommandPaletteSheet(palette: palette, isPresented: isPresented)
        }
    }
}

@MainActor
private struct CommandPaletteSheet: View {
    @StateObject private var session: CommandPresentationSession
    @State private var opening: UUID?

    init(palette: CommandPalette, isPresented: Binding<Bool>) {
        _session = StateObject(wrappedValue: CommandPresentationSession(palette: palette) {
            isPresented.wrappedValue = false
        })
    }

    var body: some View {
        CommandPaletteView(session: session)
            .onAppear {
                session.begin()
                opening = session.generation
            }
            .onDisappear {
                if let opening {
                    session.end(generation: opening)
                }
            }
    }
}

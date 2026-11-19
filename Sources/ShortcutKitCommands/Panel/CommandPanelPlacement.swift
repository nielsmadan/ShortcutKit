import Foundation

enum CommandPanelPlacement {
    static func screenIndex(frames: [CGRect], keyWindowIndex: Int?, pointer: CGPoint,
                            mainIndex: Int?) -> Int?
    {
        if let keyWindowIndex, frames.indices.contains(keyWindowIndex) {
            return keyWindowIndex
        }
        if let index = frames.firstIndex(where: { $0.contains(pointer) }) {
            return index
        }
        if let mainIndex, frames.indices.contains(mainIndex) {
            return mainIndex
        }
        return frames.indices.first
    }

    static func frame(in visibleFrame: CGRect, size: CGSize = CGSize(width: 560, height: 400)) -> CGRect {
        let width = min(max(0, size.width), visibleFrame.width)
        let height = min(max(0, size.height), visibleFrame.height)
        let x = visibleFrame.midX - width / 2
        let y = min(max(visibleFrame.minY, visibleFrame.maxY - visibleFrame.height * 0.3 - height / 2),
                    visibleFrame.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }
}

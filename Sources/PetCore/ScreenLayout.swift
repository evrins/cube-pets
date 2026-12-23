import CoreGraphics

/// Pure geometry for moving a pet across multiple displays.
/// Rects are `NSScreen.visibleFrame`s in global desktop coordinates
/// (origin bottom-left), so `minY` is the walkable floor of each screen.
public struct ScreenLayout: Equatable, Sendable {
    public var screens: [CGRect]

    public init(screens: [CGRect]) {
        self.screens = screens
    }

    public var isEmpty: Bool { screens.isEmpty }

    /// Bounding box of every screen; keeps a dragged pet from getting lost.
    public var unionFrame: CGRect? {
        screens.reduce(nil) { result, rect in
            result.map { $0.union(rect) } ?? rect
        }
    }

    /// Screen containing a point, inclusive on every edge.
    public func screenIndex(containing point: CGPoint) -> Int? {
        screens.firstIndex { rect in
            point.x >= rect.minX && point.x <= rect.maxX
                && point.y >= rect.minY && point.y <= rect.maxY
        }
    }

    /// Nearest screen to a point (zero distance when inside).
    public func nearestScreenIndex(to point: CGPoint) -> Int? {
        guard !screens.isEmpty else { return nil }
        return screens.indices.min { a, b in
            distanceSquared(from: point, to: screens[a]) < distanceSquared(from: point, to: screens[b])
        }
    }

    /// Screen under a pet whose horizontal center is `x` and whose feet are at
    /// `feetY`. A seam belongs to the screen on the right.
    public func screenIndex(forCenterX x: CGFloat, feetY: CGFloat) -> Int? {
        guard !screens.isEmpty else { return nil }
        let horizontal = screens.indices.filter { x >= screens[$0].minX && x < screens[$0].maxX }
        let candidates = horizontal.isEmpty ? [nearestScreenIndex(forX: x)!] : horizontal
        if let exact = candidates.first(where: {
            feetY >= screens[$0].minY - 1 && feetY < screens[$0].maxY
        }) {
            return exact
        }
        return candidates.min { a, b in
            abs(screens[a].minY - feetY) < abs(screens[b].minY - feetY)
        }
    }

    /// Nearest screen by horizontal distance only.
    public func nearestScreenIndex(forX x: CGFloat) -> Int? {
        guard !screens.isEmpty else { return nil }
        return screens.indices.min { a, b in
            horizontalDistance(from: x, to: screens[a]) < horizontalDistance(from: x, to: screens[b])
        }
    }

    /// Screen touching `index` on the given side (`direction` is -1 or +1)
    /// with vertical overlap at the pet's floor. Stacks sharing one edge
    /// resolve to the screen covering the current floor.
    public func neighborIndex(of index: Int, direction: Int) -> Int? {
        guard screens.indices.contains(index) else { return nil }
        let rect = screens[index]
        let candidates = screens.indices.filter { other in
            guard other != index else { return false }
            let candidate = screens[other]
            let touchesEdge = direction > 0
                ? abs(candidate.minX - rect.maxX) <= 1
                : abs(candidate.maxX - rect.minX) <= 1
            return touchesEdge && candidate.maxY > rect.minY + 1
        }
        if let covering = candidates.first(where: {
            screens[$0].minY <= rect.minY && screens[$0].maxY >= rect.minY
        }) {
            return covering
        }
        return candidates.min { a, b in
            abs(screens[a].minY - rect.minY) < abs(screens[b].minY - rect.minY)
        }
    }

    /// Horizontal extent of the chain of touching screens reachable from `index`.
    public func horizontalChainBounds(containing index: Int) -> (minX: CGFloat, maxX: CGFloat) {
        guard screens.indices.contains(index) else { return (0, 0) }
        var visited: Set<Int> = [index]
        var queue = [index]
        var minX = screens[index].minX
        var maxX = screens[index].maxX
        while let current = queue.popLast() {
            let rect = screens[current]
            for other in screens.indices where !visited.contains(other) {
                let candidate = screens[other]
                let touchesEdge = abs(candidate.minX - rect.maxX) <= 1
                    || abs(candidate.maxX - rect.minX) <= 1
                let overlapsVertically = min(candidate.maxY, rect.maxY) > max(candidate.minY, rect.minY) + 1
                if touchesEdge && overlapsVertically {
                    visited.insert(other)
                    queue.append(other)
                    minX = min(minX, candidate.minX)
                    maxX = max(maxX, candidate.maxX)
                }
            }
        }
        return (minX, maxX)
    }

    /// Farthest pet-center x reachable by walking from `index` in `direction`
    /// before hitting the outer edge of the screen chain.
    public func walkingLimit(from index: Int, direction: Int,
                             halfWidth: CGFloat, margin: CGFloat) -> CGFloat {
        var current = index
        var visited: Set<Int> = [current]
        while let next = neighborIndex(of: current, direction: direction),
              !visited.contains(next) {
            visited.insert(next)
            current = next
        }
        let rect = screens[current]
        return direction > 0
            ? rect.maxX - halfWidth - margin
            : rect.minX + halfWidth + margin
    }

    /// Where a falling pet lands: the highest screen floor at or below its
    /// feet among screens under its center, else the nearest screen.
    public func landing(forCenterX x: CGFloat, feetY: CGFloat) -> (index: Int, floorY: CGFloat)? {
        guard !screens.isEmpty else { return nil }
        let under = screens.indices.filter { x >= screens[$0].minX && x <= screens[$0].maxX }
        let candidates = under.isEmpty ? [nearestScreenIndex(forX: x)!] : under
        let below = candidates.filter { screens[$0].minY <= feetY + 1 }
        let pick = below.max { a, b in screens[a].minY < screens[b].minY }
            ?? candidates.min { a, b in screens[a].minY < screens[b].minY }
        guard let pick else { return nil }
        return (pick, screens[pick].minY)
    }

    private func horizontalDistance(from x: CGFloat, to rect: CGRect) -> CGFloat {
        if x < rect.minX { return rect.minX - x }
        if x > rect.maxX { return x - rect.maxX }
        return 0
    }

    private func distanceSquared(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = horizontalDistance(from: point.x, to: rect)
        let dy: CGFloat
        if point.y < rect.minY { dy = rect.minY - point.y }
        else if point.y > rect.maxY { dy = point.y - rect.maxY }
        else { dy = 0 }
        return dx * dx + dy * dy
    }
}

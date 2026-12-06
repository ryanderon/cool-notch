import Foundation

/// One tile in the tray: a single item, or everything from one drop stacked together.
struct TrayStack: Identifiable, Equatable {
    /// The drop's ID, or the item's own ID for trays saved before drops were tracked.
    let id: UUID
    let items: [TrayItem]

    /// A drop that is down to its last item reads as a plain file again.
    var isStacked: Bool { items.count > 1 }

    var itemIDs: Set<TrayItem.ID> { Set(items.map(\.id)) }

    /// Keeps the order things were added in; a stack sits where its first item was dropped.
    static func stacks(of items: [TrayItem]) -> [TrayStack] {
        var order: [UUID] = []
        var itemsByStack: [UUID: [TrayItem]] = [:]
        for item in items {
            let key = item.dropID ?? item.id
            if itemsByStack[key] == nil {
                order.append(key)
            }
            itemsByStack[key, default: []].append(item)
        }
        return order.map { TrayStack(id: $0, items: itemsByStack[$0] ?? []) }
    }
}

/// What the tray shelf lays out, left to right. Flat on purpose: an expanded stack contributes its items
/// one by one, so the lazy row still only builds the tiles that are on screen.
enum TrayShelfEntry: Identifiable, Equatable {
    enum ID: Hashable {
        case item(UUID)
        case stack(UUID)
        case handle(UUID)
    }

    case item(TrayItem)
    /// Several items shown as one tile.
    case stack(TrayStack)
    /// Sits in front of an expanded stack's items and folds them back together.
    case handle(TrayStack)
    case stackedItem(TrayItem)

    var id: ID {
        switch self {
        case .item(let item), .stackedItem(let item): .item(item.id)
        case .stack(let stack): .stack(stack.id)
        case .handle(let stack): .handle(stack.id)
        }
    }

    static func entries(for items: [TrayItem], expandedStackIDs: Set<TrayStack.ID>) -> [TrayShelfEntry] {
        TrayStack.stacks(of: items).flatMap { stack -> [TrayShelfEntry] in
            guard stack.isStacked else { return stack.items.map(TrayShelfEntry.item) }
            guard expandedStackIDs.contains(stack.id) else { return [.stack(stack)] }
            return [.handle(stack)] + stack.items.map(TrayShelfEntry.stackedItem)
        }
    }
}

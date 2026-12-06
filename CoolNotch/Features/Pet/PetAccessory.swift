import CoreGraphics

/// Something the pet can wear. Each one unlocks at a pet level, so regular care is rewarded.
enum PetAccessory: String, Codable, CaseIterable, Identifiable {
    case bow
    case glasses
    case cap
    case scarf
    case flower
    case crown

    var id: Self { self }

    var title: String {
        switch self {
        case .bow: "Bow"
        case .glasses: "Glasses"
        case .cap: "Cap"
        case .scarf: "Scarf"
        case .flower: "Flower"
        case .crown: "Crown"
        }
    }

    var unlockLevel: Int {
        switch self {
        case .bow: 2
        case .glasses: 3
        case .cap: 4
        case .scarf: 5
        case .flower: 6
        case .crown: 8
        }
    }

    func isUnlocked(atLevel level: Int) -> Bool {
        level >= unlockLevel
    }
}

/// Accessories as hand-placed pixel art. They are written after the pixel pass and the face, so they keep
/// their exact colors, sit on top of ears and fur, and get their own dark outline that reads on any body color.
/// Glasses are drawn around the eyes instead. These are the pet's own clothes, so unlike its props they keep
/// their colors under every lofi palette.
enum PetAccessoryDrawing {
    /// One accessory's pixels, top row first. `.` is transparent; the anchor pixel lands on the body point.
    private struct Stamp {
        let rows: [String]
        let anchorColumn: Int
        let anchorRow: Int
    }

    private static let colors: [Character: PetRGB] = [
        "R": PetPalette.heartRGB,
        "P": PetPalette.blushRGB,
        "Y": PetPalette.goldRGB,
        "W": PetPalette.whiteRGB,
        "B": PetRGB(hex: 0x5A8CF2),
        "D": PetRGB(hex: 0x3B63C9),
        "G": PetRGB(hex: 0x4CC37A),
        "K": PetRGB(hex: 0xC93A55)
    ]

    private static func stamp(for accessory: PetAccessory) -> Stamp? {
        switch accessory {
        case .bow:
            Stamp(rows: [".RR...RR.", "RRRRPRRRR", "RRRPPPRRR", "RRRRPRRRR", ".RR...RR."], anchorColumn: 4, anchorRow: 4)
        case .cap:
            Stamp(rows: ["...BBBB....", "..BBBBBB...", ".BBBWBBBB..", ".BBBBBBBB..", ".DDDDDDDDDD"],
                  anchorColumn: 5, anchorRow: 4)
        case .crown:
            Stamp(rows: ["Y...Y...Y", "YY.YYY.YY", "YYYYYYYYY", "YRYYWYYRY", "YYYYYYYYY"], anchorColumn: 4, anchorRow: 4)
        case .flower:
            Stamp(rows: [".WW.WW.", "WWWYWWW", "WWYYYWW", ".WWYWW.", "...G..."], anchorColumn: 3, anchorRow: 4)
        case .scarf:
            Stamp(rows: ["RRRRRRRRRRRRR", "KKKKKKKKKKKKK", "........RK...", "........RK..."],
                  anchorColumn: 6, anchorRow: 0)
        case .glasses:
            nil
        }
    }

    /// Where each accessory sits on the body, in local coordinates (bottom-center origin, y-down).
    private static func anchor(for accessory: PetAccessory, species: PetType) -> CGPoint {
        let size = PetBody.size(of: species)
        switch accessory {
        case .bow: return CGPoint(x: size.width * 0.28, y: -size.height + 2)
        case .cap: return CGPoint(x: 0, y: -size.height + 2.5)
        case .crown: return CGPoint(x: 0, y: -size.height + 1.5)
        case .flower: return CGPoint(x: -size.width * 0.3, y: -size.height + 3)
        // Below the mouth; the dog's mouth sits lower, so its scarf does too.
        case .scarf: return CGPoint(x: 0, y: species == .dog ? -1.2 : -size.height * 0.14)
        case .glasses: return .zero
        }
    }

    /// Pixels for one accessory, outline first, mirrored when the pet faces left.
    static func pixels(for accessory: PetAccessory, species: PetType, pose: PetPose, transform: CGAffineTransform)
        -> [PetPixelRect] {
        guard let stamp = stamp(for: accessory) else { return [] }
        let point = anchor(for: accessory, species: species).applying(transform)
        let rows = pose.isFacingLeft ? stamp.rows.map { String($0.reversed()) } : stamp.rows
        let width = rows.first?.count ?? 0
        let anchorColumn = pose.isFacingLeft ? width - 1 - stamp.anchorColumn : stamp.anchorColumn
        let origin = (x: Int(point.x.rounded()) - anchorColumn, y: Int(point.y.rounded()) - stamp.anchorRow)
        var filled: [PetPixelRect] = []
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                guard let color = colors[character] else { continue }
                filled.append(PetPixelRect(x: origin.x + column, y: origin.y + row, width: 1, height: 1, color: color))
            }
        }
        return filled.outlined(with: PetPalette.inkRGB)
    }

    /// Two square frames around the eyes and a bridge, written after the eyes so they sit on top.
    static func glassesPixels(leftEye: (x: Int, y: Int), rightEye: (x: Int, y: Int)) -> [PetPixelRect] {
        let ink = PetPalette.inkRGB
        var rects: [PetPixelRect] = []
        for eye in [leftEye, rightEye] {
            rects.append(PetPixelRect(x: eye.x - 2, y: eye.y - 2, width: 5, height: 1, color: ink))
            rects.append(PetPixelRect(x: eye.x - 2, y: eye.y + 2, width: 5, height: 1, color: ink))
            rects.append(PetPixelRect(x: eye.x - 2, y: eye.y - 1, width: 1, height: 3, color: ink))
            rects.append(PetPixelRect(x: eye.x + 2, y: eye.y - 1, width: 1, height: 3, color: ink))
        }
        let bridgeStart = min(leftEye.x, rightEye.x) + 3
        let bridgeEnd = max(leftEye.x, rightEye.x) - 3
        if bridgeEnd >= bridgeStart {
            rects.append(PetPixelRect(x: bridgeStart, y: min(leftEye.y, rightEye.y) - 1,
                                      width: bridgeEnd - bridgeStart + 1, height: 1, color: ink))
        }
        return rects
    }
}

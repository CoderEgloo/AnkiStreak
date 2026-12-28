import Foundation

public struct StreakSettings: Codable, Equatable, Sendable {
    public var collectionPath: String
    public var minReviews: Int
    public init(collectionPath: String, minReviews: Int = 1) {
        self.collectionPath = collectionPath; self.minReviews = minReviews
    }
}

public enum PanelAnchor: String, Codable, CaseIterable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight
    public var label: String {
        switch self {
        case .topLeft: return "Top left"
        case .topRight: return "Top right"
        case .bottomLeft: return "Bottom left"
        case .bottomRight: return "Bottom right"
        }
    }
}

public enum PanelLayer: String, Codable, CaseIterable, Sendable {
    case desktop, alwaysOnTop
    public var label: String { self == .desktop ? "Desktop (behind windows)" : "Always on top" }
}

public struct PanelSize: Codable, Equatable, Sendable {
    public var width: Double
    public var height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

public struct PanelSettings: Codable, Equatable, Sendable {
    public var displayID: UInt32?
    public var anchor: PanelAnchor
    public var offsetX: Double
    public var offsetY: Double
    public var layer: PanelLayer
    public var locked: Bool
    public var opacity: Double
    public var sizeOverride: PanelSize?
    /// When false, themes render a still frame (CSS animations paused, canvas loops stopped).
    public var animations: Bool

    public init(displayID: UInt32? = nil, anchor: PanelAnchor = .topRight, offsetX: Double = 24, offsetY: Double = 24,
                layer: PanelLayer = .desktop, locked: Bool = true, opacity: Double = 1, sizeOverride: PanelSize? = nil,
                animations: Bool = true) {
        self.displayID = displayID; self.anchor = anchor; self.offsetX = offsetX; self.offsetY = offsetY
        self.layer = layer; self.locked = locked; self.opacity = opacity; self.sizeOverride = sizeOverride
        self.animations = animations
    }

    // Tolerant decoding so settings.json written by older builds keeps loading.
    enum CodingKeys: String, CodingKey { case displayID, anchor, offsetX, offsetY, layer, locked, opacity, sizeOverride, animations }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PanelSettings()
        displayID = try c.decodeIfPresent(UInt32.self, forKey: .displayID)
        anchor = try c.decodeIfPresent(PanelAnchor.self, forKey: .anchor) ?? d.anchor
        offsetX = try c.decodeIfPresent(Double.self, forKey: .offsetX) ?? d.offsetX
        offsetY = try c.decodeIfPresent(Double.self, forKey: .offsetY) ?? d.offsetY
        layer = try c.decodeIfPresent(PanelLayer.self, forKey: .layer) ?? d.layer
        locked = try c.decodeIfPresent(Bool.self, forKey: .locked) ?? d.locked
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? d.opacity
        sizeOverride = try c.decodeIfPresent(PanelSize.self, forKey: .sizeOverride)
        animations = try c.decodeIfPresent(Bool.self, forKey: .animations) ?? d.animations
    }
}

/// A knob value as stored in settings and handed to the theme. Mirrors JSON scalars + string arrays.
public enum KnobValue: Codable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case stringList([String])
    case null

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let l = try? c.decode([String].self) { self = .stringList(l) }
        else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unsupported knob value") }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .stringList(let l): try c.encode(l)
        case .null: try c.encodeNil()
        }
    }

    public var stringValue: String? { if case .string(let s) = self { return s }; return nil }
    public var numberValue: Double? { if case .number(let n) = self { return n }; return nil }
    public var boolValue: Bool? { if case .bool(let b) = self { return b }; return nil }
    public var listValue: [String]? { if case .stringList(let l) = self { return l }; return nil }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var streak: StreakSettings
    public var panel: PanelSettings
    public var themeID: String
    /// themeID → knob key → value
    public var knobs: [String: [String: KnobValue]]
    public var hasCompletedFirstRun: Bool

    public init(streak: StreakSettings, panel: PanelSettings = PanelSettings(), themeID: String = "ascii-art",
                knobs: [String: [String: KnobValue]] = [:], hasCompletedFirstRun: Bool = false) {
        self.streak = streak; self.panel = panel; self.themeID = themeID; self.knobs = knobs
        self.hasCompletedFirstRun = hasCompletedFirstRun
    }
}

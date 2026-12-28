import Foundation

public enum KnobType: String, Codable, Sendable {
    case color, number, text, multiline, select, emojiList, image, bool
}

public struct ThemeKnob: Codable, Equatable, Sendable {
    public var key: String
    public var type: KnobType
    public var label: String
    public var `default`: KnobValue?
    public var min: Double?
    public var max: Double?
    public var step: Double?
    public var options: [String]?

    public init(key: String, type: KnobType, label: String, default: KnobValue? = nil,
                min: Double? = nil, max: Double? = nil, step: Double? = nil, options: [String]? = nil) {
        self.key = key; self.type = type; self.label = label; self.default = `default`
        self.min = min; self.max = max; self.step = step; self.options = options
    }
}

/// Heading an option is listed under in Settings. Derived from the knob, so themes don't declare it.
public enum KnobGroup: String, CaseIterable, Sendable {
    case text = "Text", colors = "Colors", layout = "Layout and effects", background = "Background image"
}

extension ThemeKnob {
    public var group: KnobGroup {
        if type == .image || key == "bgOverlay" { return .background }
        switch type {
        case .text, .multiline, .emojiList: return .text
        case .color: return .colors
        default: return .layout
        }
    }
}

/// `theme.json` at the root of a theme folder.
public struct ThemeManifest: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var author: String?
    public var version: Int?
    public var size: PanelSize
    public var shadow: Bool?
    public var knobs: [ThemeKnob]

    public init(id: String, name: String, author: String? = nil, version: Int? = nil, size: PanelSize,
                shadow: Bool? = nil, knobs: [ThemeKnob] = []) {
        self.id = id; self.name = name; self.author = author; self.version = version
        self.size = size; self.shadow = shadow; self.knobs = knobs
    }

    enum CodingKeys: String, CodingKey { case id, name, author, version, size, shadow, knobs }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        author = try c.decodeIfPresent(String.self, forKey: .author)
        version = try c.decodeIfPresent(Int.self, forKey: .version)
        size = try c.decode(PanelSize.self, forKey: .size)
        shadow = try c.decodeIfPresent(Bool.self, forKey: .shadow)
        knobs = try c.decodeIfPresent([ThemeKnob].self, forKey: .knobs) ?? []
        try validate()
    }

    public func validate() throws {
        let idPattern = "^[a-z0-9][a-z0-9-]{0,63}$"
        guard id.range(of: idPattern, options: .regularExpression) != nil else {
            throw ThemeManifestError.invalidID(id)
        }
        guard size.width >= 40, size.height >= 20, size.width <= 4000, size.height <= 4000 else {
            throw ThemeManifestError.invalidSize
        }
        var seen = Set<String>()
        for k in knobs {
            guard seen.insert(k.key).inserted else { throw ThemeManifestError.duplicateKnob(k.key) }
            if k.type == .select, (k.options ?? []).isEmpty { throw ThemeManifestError.selectWithoutOptions(k.key) }
        }
    }

    /// Effective knob values: defaults overlaid with the user's saved values.
    public func resolvedKnobs(overrides: [String: KnobValue]) -> [String: KnobValue] {
        var out: [String: KnobValue] = [:]
        for k in knobs {
            if let v = overrides[k.key] { out[k.key] = v }
            else if let d = k.default { out[k.key] = d }
            else { out[k.key] = .null }
        }
        return out
    }
}

public enum ThemeManifestError: LocalizedError, Equatable {
    case invalidID(String)
    case invalidSize
    case duplicateKnob(String)
    case selectWithoutOptions(String)
    case changedID(String)

    public var errorDescription: String? {
        switch self {
        case .invalidID(let id): return "Theme id \"\(id)\" must be lowercase letters, digits and dashes."
        case .invalidSize: return "Theme size must be between 40×20 and 4000×4000."
        case .duplicateKnob(let k): return "Knob \"\(k)\" is defined twice."
        case .selectWithoutOptions(let k): return "Select knob \"\(k)\" needs an options list."
        case .changedID(let id): return "Keep the id as \"\(id)\". Your settings for this theme are stored under it."
        }
    }
}

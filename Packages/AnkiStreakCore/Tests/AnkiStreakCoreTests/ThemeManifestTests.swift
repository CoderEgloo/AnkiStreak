import XCTest
@testable import AnkiStreakCore

final class ThemeManifestTests: XCTestCase {
    func decode(_ json: String) throws -> ThemeManifest {
        try JSONDecoder().decode(ThemeManifest.self, from: Data(json.utf8))
    }

    func testMinimalManifest() throws {
        let m = try decode(#"{"id":"minimal","name":"Minimal","size":{"width":200,"height":100}}"#)
        XCTAssertEqual(m.id, "minimal")
        XCTAssertTrue(m.knobs.isEmpty)
    }

    func testKnobsAndDefaults() throws {
        let m = try decode(#"""
        {"id":"x","name":"X","size":{"width":200,"height":100},
         "knobs":[
           {"key":"accent","type":"color","label":"Accent","default":"#ff0000"},
           {"key":"emojis","type":"emojiList","label":"Emojis","default":["🔥","📚"]},
           {"key":"speed","type":"number","label":"Speed","default":1.5,"min":0,"max":3},
           {"key":"glow","type":"bool","label":"Glow","default":true},
           {"key":"bg","type":"image","label":"Background"}
         ]}
        """#)
        XCTAssertEqual(m.knobs.count, 5)
        let resolved = m.resolvedKnobs(overrides: ["accent": .string("#00ff00")])
        XCTAssertEqual(resolved["accent"], .string("#00ff00"))
        XCTAssertEqual(resolved["emojis"], .stringList(["🔥", "📚"]))
        XCTAssertEqual(resolved["speed"], .number(1.5))
        XCTAssertEqual(resolved["glow"], .bool(true))
        XCTAssertEqual(resolved["bg"], .null)
    }

    func testInvalidIDRejected() {
        XCTAssertThrowsError(try decode(#"{"id":"My Theme","name":"X","size":{"width":200,"height":100}}"#))
    }

    func testDuplicateKnobRejected() {
        XCTAssertThrowsError(try decode(#"""
        {"id":"x","name":"X","size":{"width":200,"height":100},
         "knobs":[{"key":"a","type":"text","label":"A"},{"key":"a","type":"text","label":"B"}]}
        """#))
    }

    func testSelectNeedsOptions() {
        XCTAssertThrowsError(try decode(#"""
        {"id":"x","name":"X","size":{"width":200,"height":100},
         "knobs":[{"key":"a","type":"select","label":"A"}]}
        """#))
    }

    func testKnobGroups() {
        func group(_ key: String, _ type: KnobType) -> KnobGroup { ThemeKnob(key: key, type: type, label: key).group }
        XCTAssertEqual(group("bgColor", .color), .colors)
        XCTAssertEqual(group("caption", .text), .text)
        XCTAssertEqual(group("speed", .number), .layout)
        XCTAssertEqual(group("bgImage", .image), .background)
        XCTAssertEqual(group("bgOverlay", .number), .background)
    }

    func testKnobValueRoundTrip() throws {
        let values: [String: KnobValue] = ["s": .string("x"), "n": .number(2), "b": .bool(false), "l": .stringList(["a"]), "z": .null]
        let data = try JSONEncoder().encode(values)
        let back = try JSONDecoder().decode([String: KnobValue].self, from: data)
        XCTAssertEqual(back, values)
    }
}

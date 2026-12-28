#!/usr/bin/env swift
//
//  theme-shots.swift — render every theme to a PNG.
//
//  Usage:  swift Tools/theme-shots.swift [output-dir] [--theme <id>] [--scale 1]
//                                              [--state safe|atRisk|broken|open|error] [--streak 12]
//
//  snapshotWidth is in points, so on a Retina display --scale 1 already yields a 2x PNG.
//
//  Stages the bundled themes plus the theme SDK into a temp folder (so the
//  `../_sdk/…` imports resolve exactly as they do at runtime), loads each one in
//  a WKWebView at its manifest size with a fixed sample snapshot, and writes
//  <output-dir>/<id>.png. Used for the README gallery and for theme thumbnails.
//
import AppKit
import WebKit

let fm = FileManager.default
let repo = URL(fileURLWithPath: fm.currentDirectoryPath)
let themesSrc = repo.appendingPathComponent("AnkiStreak/Resources/Themes")
let sdkSrc = repo.appendingPathComponent("AnkiStreak/Resources/theme-sdk")

guard fm.fileExists(atPath: themesSrc.path) else {
    FileHandle.standardError.write(Data("Run this from the repository root.\n".utf8))
    exit(1)
}

var args = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    let v = args[i + 1]
    args.removeSubrange(i...(i + 1))
    return v
}
let only = option("--theme")
let scale = Double(option("--scale") ?? "1") ?? 1
let state = option("--state") ?? "safe"
let streakDays = Int(option("--streak") ?? "12") ?? 12
let studiedToday = state == "safe" || state == "open"
let outDir = URL(fileURLWithPath: args.first ?? "docs/images", relativeTo: repo)
try? fm.createDirectory(at: outDir, withIntermediateDirectories: true)

// Stage themes + SDK the way the app installs them.
let stage = fm.temporaryDirectory.appendingPathComponent("ankistreak-shots-\(UUID().uuidString)")
try fm.createDirectory(at: stage, withIntermediateDirectories: true)
for entry in try fm.contentsOfDirectory(atPath: themesSrc.path) where !entry.hasPrefix(".") {
    try fm.copyItem(at: themesSrc.appendingPathComponent(entry), to: stage.appendingPathComponent(entry))
}
try fm.copyItem(at: sdkSrc, to: stage.appendingPathComponent("_sdk"))
defer { try? fm.removeItem(at: stage) }

// A fixed snapshot so screenshots are reproducible: a healthy 12-day streak unless --state/--streak say otherwise.
func samplePayload(for manifest: [String: Any]) -> String {
    let cal = Calendar.current
    let today = Date()
    var history: [[String: Any]] = []
    for i in stride(from: 90, through: 0, by: -1) {
        let day = cal.date(byAdding: .day, value: -i, to: today)!
        let iso = ISO8601DateFormatter.dateOnly.string(from: day)
        // Dense recent activity, a few gaps further back, so heatmaps/charts look real.
        let missed = (i == 0 && !studiedToday) || (i == 1 && state == "broken")
        let count = missed ? 0 : i < 12 ? 20 + (i * 7) % 60 : (i % 5 == 0 ? 0 : (i * 13) % 90)
        history.append(["date": iso, "count": count])
    }
    var config: [String: Any] = [:]
    for knob in manifest["knobs"] as? [[String: Any]] ?? [] {
        if let key = knob["key"] as? String, let def = knob["default"] { config[key] = def }
    }
    let obj: [String: Any] = [
        "streak": state == "broken" ? 0 : streakDays, "longestStreak": max(31, streakDays), "todayReviews": studiedToday ? 42 : 0, "totalReviews": 4821,
        "lastStudied": ISO8601DateFormatter.dateOnly.string(from: today), "status": ["atRisk", "broken"].contains(state) ? state : "safe",
        "ankiRunning": state == "open", "dbReadable": state != "error", "error": state == "error" ? "Collection not found" : NSNull(), "computedAt": ISO8601DateFormatter().string(from: today),
        "rollover": 4, "minReviews": 1, "history": history,
        "todayDate": ISO8601DateFormatter.dateOnly.string(from: today), "config": config,
        "theme": ["id": manifest["id"] ?? "", "name": manifest["name"] ?? ""],
        "panel": ["width": 0, "height": 0, "locked": true, "layer": "desktop", "animated": true],
    ]
    let data = try! JSONSerialization.data(withJSONObject: obj)
    return String(decoding: data, as: UTF8.self)
}

extension ISO8601DateFormatter {
    static let dateOnly: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withFullDate]; f.timeZone = .current; return f
    }()
}

final class Shooter: NSObject, WKNavigationDelegate {
    var done: (() -> Void)?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { done?() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        print("  load failed: \(error.localizedDescription)")
        done?()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

var queue = try fm.contentsOfDirectory(atPath: stage.path)
    .filter { !$0.hasPrefix("_") && !$0.hasPrefix(".") }
    .filter { fm.fileExists(atPath: stage.appendingPathComponent("\($0)/theme.json").path) }
    .sorted()
if let only { queue = queue.filter { $0 == only } }

// A real (but transparent, offscreen) window: WKWebView only paints when hosted in one.
// navigationDelegate is weak: hold the current delegate here or callbacks never arrive.
var currentShooter: Shooter?

let window = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: 400, height: 400),
                      styleMask: [.borderless], backing: .buffered, defer: false)
window.isOpaque = false
window.backgroundColor = .clear
window.alphaValue = 0.01
window.orderFrontRegardless()

func shoot(_ remaining: [String]) {
    guard let id = remaining.first else {
        print("\nWrote \(queue.count) screenshot(s) to \(outDir.path)")
        exit(0)
    }
    let dir = stage.appendingPathComponent(id, isDirectory: true)
    let manifest = (try? JSONSerialization.jsonObject(with: Data(contentsOf: dir.appendingPathComponent("theme.json")))) as? [String: Any] ?? [:]
    let size = manifest["size"] as? [String: Any] ?? [:]
    let w = (size["width"] as? Double) ?? 260, h = (size["height"] as? Double) ?? 130

    let config = WKWebViewConfiguration()
    config.userContentController.addUserScript(
        WKUserScript(source: "window.streak = \(samplePayload(for: manifest));",
                     injectionTime: .atDocumentStart, forMainFrameOnly: true))
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: w, height: h), configuration: config)
    web.setValue(false, forKey: "drawsBackground")
    let shooter = Shooter()
    currentShooter = shooter
    web.navigationDelegate = shooter
    window.contentView = web
    window.setContentSize(NSSize(width: w, height: h))

    shooter.done = {
        // Let fonts, canvases and CSS animations settle before snapshotting.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            let cfg = WKSnapshotConfiguration()
            cfg.rect = CGRect(x: 0, y: 0, width: w, height: h)
            cfg.snapshotWidth = NSNumber(value: w * scale)
            web.takeSnapshot(with: cfg) { image, error in
                if let image, let tiff = image.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    let out = outDir.appendingPathComponent("\(id).png")
                    try? png.write(to: out)
                    print("  \(id).png  \(Int(w))×\(Int(h)) @\(Int(scale))x")
                } else {
                    print("  \(id): FAILED \(error?.localizedDescription ?? "")")
                }
                shoot(Array(remaining.dropFirst()))
            }
        }
    }
    web.loadFileURL(dir.appendingPathComponent("index.html"), allowingReadAccessTo: stage)
}

setvbuf(stdout, nil, _IOLBF, 0)
print("Rendering \(queue.count) theme(s)…")
DispatchQueue.main.async { shoot(queue) }
app.run()

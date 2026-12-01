// Rendert App-Icon und Startbild aus `IronmileMark`.
// Aufruf: swiftc -parse-as-library tools/RenderIcon.swift Ironmile/Features/Shared/IronmileMark.swift -o /tmp/render && /tmp/render <ausgabeordner>
import SwiftUI
import AppKit

struct AppIconView: View {
    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.035, blue: 0.045)
            RadialGradient(
                colors: [Brand.blue.opacity(0.32), .clear],
                center: UnitPoint(x: 0.3, y: 0.22), startRadius: 0, endRadius: 720
            )
            RadialGradient(
                colors: [Brand.green.opacity(0.22), .clear],
                center: UnitPoint(x: 0.78, y: 0.86), startRadius: 0, endRadius: 620
            )
            IronmileMark()
                .fill(Brand.gradient)
                .frame(width: 600, height: 600)
                .shadow(color: .black.opacity(0.45), radius: 30, y: 18)
        }
        .frame(width: 1024, height: 1024)
    }
}

struct LaunchMarkView: View {
    var body: some View {
        IronmileMark()
            .fill(Brand.gradient)
            .frame(width: 360, height: 360)
    }
}

@main
struct Render {
    @MainActor
    static func main() throws {
        let out = URL(fileURLWithPath: CommandLine.arguments[1])
        try write(AppIconView(), to: out.appendingPathComponent("AppIcon.png"))
        try write(LaunchMarkView(), to: out.appendingPathComponent("LaunchMark.png"))
    }

    @MainActor
    static func write(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        guard let image = renderer.cgImage else { throw CocoaError(.fileWriteUnknown) }
        let rep = NSBitmapImageRep(cgImage: image)
        try rep.representation(using: .png, properties: [:])!.write(to: url)
    }
}

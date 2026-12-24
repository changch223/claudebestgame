import SwiftUI
import UIKit

// MARK: - 色トークン（ライト／ダーク）

extension Color {
    init(light: UInt32, dark: UInt32) {
        self = Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1)
        })
    }
}

extension ShapeStyle where Self == Color {
    static var paper: Color { Color(light: 0xEEF1F6, dark: 0x0E131C) }
    static var sheet: Color { Color(light: 0xFFFFFF, dark: 0x171F2D) }
    static var ink: Color { Color(light: 0x18202F, dark: 0xE5E9F1) }
    static var ink2: Color { Color(light: 0x4B5569, dark: 0x9BA6BA) }
    static var rule: Color { Color(light: 0xCCD6E6, dark: 0x28334A) }
    static var shu: Color { Color(light: 0xCF2A1F, dark: 0xFF5B4B) }
    static var warn: Color { Color(light: 0x8A6A12, dark: 0xE0B84E) }
}

/// Dynamic Type に追従する固定サイズ風フォント（拡大は maxFactor 倍まで）
struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let base: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design
    private let maxFactor: CGFloat

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo: Font.TextStyle, maxFactor: CGFloat) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: relativeTo)
        base = size
        self.weight = weight
        self.design = design
        self.maxFactor = maxFactor
    }

    func body(content: Content) -> some View {
        content.font(.system(size: min(size, base * maxFactor), weight: weight, design: design))
    }
}

extension View {
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .black, design: Font.Design = .default,
                    relativeTo: Font.TextStyle = .title3, maxFactor: CGFloat = 1.4) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design, relativeTo: relativeTo, maxFactor: maxFactor))
    }
}

// MARK: - 背景

/// 薄い横罫線（32pt 間隔）
struct RuledLines: View {
    var spacing: CGFloat = 32
    var body: some View {
        Canvas { ctx, size in
            var y = spacing
            while y < size.height {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(p, with: .color(Color.rule.opacity(0.55)), lineWidth: 1)
                y += spacing
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 顔の周り

/// 丸に切り抜いた顔（一覧や引用の小さい表示）
struct FaceBadge: View {
    let spec: FaceSpec
    var mood: FaceMood = .calm
    var size: CGFloat = 40

    var body: some View {
        FaceView(spec: spec, mood: mood)
            .frame(width: size * 1.08, height: size * 1.35)
            .offset(y: size * 0.12)
            .frame(width: size, height: size)
            .background(Color.night)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

extension ShapeStyle where Self == Color {
    /// 顔の後ろの夜の色（明暗で変えない）
    static var night: Color { Color(light: 0x232B40, dark: 0x232B40) }
}

extension CaseFile {
    func face(_ personID: String) -> FaceSpec {
        guard let i = persons.firstIndex(where: { $0.id == personID }) else { return FaceSpec(name: personID) }
        return faces[i]
    }
}

// MARK: - 証拠アイコン

/// 証拠のアイコン枠（点線の角丸）
struct ClueIconBox: View {
    let symbol: String
    var size: CGFloat = 40
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(Color.ink2)
            .frame(width: size, height: size)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.ink2, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
            .accessibilityHidden(true)
    }

    static func symbol(for label: String) -> String {
        let l = label.lowercased()
        func has(_ words: String...) -> Bool { words.contains { l.contains($0) } }
        if has("足あと", "靴", "footprint", "shoe print") { return "figure.walk" }
        if has("カメラ", "camera") { return "video.fill" }
        if has("ログ", "記録", "log", "sensor") { return "person.text.rectangle" }
        if has("カップ", "湯のみ", "cup", "glass") { return "cup.and.saucer.fill" }
        if has("傘", "umbrella") { return "umbrella.fill" }
        if has("車", "car") { return "car.fill" }
        return "doc.text.magnifyingglass"
    }
}

// MARK: - スタンプ

struct StampView: View {
    let text: String
    var color: Color = .shu
    var size: CGFloat = 76
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().strokeBorder(color, lineWidth: 3)
            Circle().strokeBorder(color, lineWidth: 1).padding(5)
            Text(text)
                .font(.system(size: size * (text.count > 4 ? 0.19 : (text.count > 2 ? 0.21 : 0.29)), weight: .black))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 7)
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
        .background(Circle().fill(Color.sheet.opacity(0.88)))
        .rotationEffect(.degrees(-14))
        .scaleEffect(landed || reduceMotion ? 1.0 : 1.8)
        .opacity(landed || reduceMotion ? 0.95 : 0)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.45)) { landed = true }
        }
        .accessibilityLabel(text)
    }
}

// MARK: - 揺れ

struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 9
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * 6), y: 0))
    }
}

// MARK: - 汎用

struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var filled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .bold))
            .foregroundStyle(filled ? Color.white : Color.shu)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(filled ? Color.shu : Color.sheet))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.shu, lineWidth: filled ? 0 : 1.5))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct StarsView: View {
    let count: Int
    var total = 3
    var size: CGFloat = 16
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<total, id: \.self) { i in
                Image(systemName: i < count ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(i < count ? Color.shu : Color.rule)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("星 \(count)")
    }
}

enum SettingsKey {
    static let haptics = "hapticsEnabled"
    static let sound = "soundEnabled"
    static let reminder = "reminderEnabled"
    static let reminderMinutes = "reminderMinutes"
    static let gameCenter = "gameCenterEnabled"
    /// 初回起動の処理を済ませたか
    static let didFirstLaunch = "didFirstLaunch"
}

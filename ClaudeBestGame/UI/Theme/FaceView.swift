import SwiftUI

enum FaceMood: Equatable {
    case calm, selected, caught, relieved
}

/// 顔。部品は SwiftUI の図形で描く（座標は 120×150、下端そろえ）。装飾扱い。
/// ウィジェットと共有するので、FaceSpec 以外のアプリの型に依存させない。
struct FaceView: View {
    let spec: FaceSpec
    var mood: FaceMood = .calm
    /// 影絵（共有カード用。表情を出さない）
    var silhouette = false

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 120, size.height / 150)
            ctx.translateBy(x: (size.width - 120 * s) / 2, y: size.height - 150 * s)
            ctx.scaleBy(x: s, y: s)
            FacePainter(spec: spec, mood: mood, silhouette: silhouette).draw(&ctx)
        }
        .accessibilityHidden(true)
    }
}

private struct FacePainter {
    let spec: FaceSpec
    let mood: FaceMood
    let silhouette: Bool

    static let skins: [UInt32] = [0xF3C9A5, 0xE5AE82, 0xF7D3B5, 0xC68A62]
    static let tops: [UInt32] = [0x3C7F86, 0x2F4D8F, 0xD98A2B, 0xE3B02E, 0xD9698A, 0x5B6B52]
    static let hairs: [UInt32] = [0x5A2F2A, 0x4A4E5E, 0x4F3527, 0x8A4A2C, 0x8B8F99, 0x5B4A55]
    static let shadowColor: UInt32 = 0x18202F

    func color(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    private var ink: Color { color(0x18202F) }

    func draw(_ g: inout GraphicsContext) {
        let skin = silhouette ? ink : color(Self.skins[spec.skin % Self.skins.count])
        let hair = silhouette ? ink : color(Self.hairs[spec.hair % Self.hairs.count])
        let top = silhouette ? ink : color(Self.tops[spec.top % Self.tops.count])
        let style = spec.hair % FaceSpec.hairCount
        let accessory = spec.accessory % FaceSpec.accessoryCount
        let covered = accessory == 2 || accessory == 3   // 帽子・バンダナ

        hairBack(&g, style, hair)

        // 体と首
        var body = Path()
        body.move(to: p(8, 150))
        body.addQuadCurve(to: p(44, 108), control: p(10, 112))
        body.addLine(to: p(76, 108))
        body.addQuadCurve(to: p(112, 150), control: p(110, 112))
        body.closeSubpath()
        g.fill(body, with: .color(top))
        var neck = Path()
        neck.move(to: p(48, 92)); neck.addLine(to: p(72, 92)); neck.addLine(to: p(72, 110))
        neck.addQuadCurve(to: p(48, 110), control: p(60, 122))
        neck.closeSubpath()
        g.fill(neck, with: .color(skin))
        if !silhouette {
            var side = Path()
            side.move(to: p(76, 108))
            side.addQuadCurve(to: p(112, 150), control: p(110, 112))
            side.addLine(to: p(86, 150))
            side.closeSubpath()
            g.fill(side, with: .color(.black.opacity(0.2)))
            var chin = Path()
            chin.move(to: p(48, 98)); chin.addQuadCurve(to: p(72, 98), control: p(60, 108))
            chin.addLine(to: p(72, 106)); chin.addQuadCurve(to: p(48, 106), control: p(60, 114))
            chin.closeSubpath()
            g.fill(chin, with: .color(.black.opacity(0.16)))
        }

        // 耳と顔
        g.fill(circle(29, 67, 7), with: .color(skin))
        g.fill(circle(91, 67, 7), with: .color(skin))
        var head = Path()
        head.move(to: p(30, 52))
        head.addQuadCurve(to: p(60, 24), control: p(30, 24))
        head.addQuadCurve(to: p(90, 52), control: p(90, 24))
        head.addLine(to: p(90, 70))
        head.addQuadCurve(to: p(60, 102), control: p(88, 102))
        head.addQuadCurve(to: p(30, 70), control: p(32, 102))
        head.closeSubpath()
        g.fill(head, with: .color(skin))

        hairFront(&g, style, hair, covered: covered)

        if silhouette {
            accessoryShape(&g, accessory)
            g.draw(Text(verbatim: "？").font(.system(size: 44, weight: .black)).foregroundColor(.white), at: p(60, 70))
            return
        }
        face(&g, beard: style == 5, hair: hair, skin: skin)
        accessoryShape(&g, accessory)
        if mood == .caught { sweat(&g) }
    }

    // MARK: 髪

    private func hairBack(_ g: inout GraphicsContext, _ style: Int, _ hair: Color) {
        var path = Path()
        switch style {
        case 0: // ボブ
            path.move(to: p(24, 62))
            path.addQuadCurve(to: p(60, 12), control: p(18, 12))
            path.addQuadCurve(to: p(96, 62), control: p(102, 12))
            path.addLine(to: p(98, 92)); path.addLine(to: p(22, 92))
            path.closeSubpath()
        case 3: // おだんご
            path.addPath(circle(24, 36, 15))
            path.addPath(circle(96, 36, 15))
        case 4: // 長髪
            path.move(to: p(22, 128))
            path.addLine(to: p(24, 56))
            path.addQuadCurve(to: p(60, 12), control: p(24, 12))
            path.addQuadCurve(to: p(96, 56), control: p(96, 12))
            path.addLine(to: p(98, 128))
            path.closeSubpath()
        default:
            return
        }
        g.fill(path, with: .color(hair))
    }

    private func hairFront(_ g: inout GraphicsContext, _ style: Int, _ hair: Color, covered: Bool) {
        var path = Path()
        switch style {
        case 0: // ボブの前髪
            path.move(to: p(30, 56))
            path.addQuadCurve(to: p(60, 22), control: p(30, 22))
            path.addQuadCurve(to: p(90, 56), control: p(90, 22))
            path.addQuadCurve(to: p(66, 34), control: p(74, 50))
            path.addQuadCurve(to: p(30, 56), control: p(54, 52))
        case 1: // 短髪
            path.move(to: p(29, 60)); path.addLine(to: p(29, 44))
            path.addQuadCurve(to: p(60, 14), control: p(29, 14))
            path.addQuadCurve(to: p(91, 44), control: p(91, 14))
            path.addLine(to: p(91, 60)); path.addLine(to: p(86, 50)); path.addLine(to: p(34, 50))
        case 2: // つんつん
            path.addLines([p(28, 58), p(22, 38), p(34, 38), p(32, 18), p(46, 26), p(54, 8), p(64, 24), p(80, 12),
                           p(82, 28), p(98, 30), p(90, 58), p(80, 42), p(64, 46), p(48, 40), p(36, 48)])
        case 3, 4: // おだんご・長髪の前髪（真ん中分け）
            path.move(to: p(29, 58))
            path.addQuadCurve(to: p(60, 18), control: p(28, 18))
            path.addQuadCurve(to: p(91, 58), control: p(92, 18))
            path.addQuadCurve(to: p(60, 38), control: p(82, 42))
            path.addQuadCurve(to: p(29, 58), control: p(38, 42))
        default: // 短髪（ひげは顔のあとに描く）
            path.move(to: p(29, 58))
            path.addQuadCurve(to: p(60, 14), control: p(26, 14))
            path.addQuadCurve(to: p(91, 58), control: p(94, 14))
            path.addLine(to: p(85, 42)); path.addLine(to: p(36, 42))
        }
        path.closeSubpath()
        if covered {
            // 帽子・バンダナの上にはみ出さないようにする
            var clipped = g
            clipped.clip(to: Path(CGRect(x: 0, y: 34, width: 120, height: 116)))
            clipped.fill(path, with: .color(hair))
        } else {
            g.fill(path, with: .color(hair))
        }
    }

    // MARK: 表情

    private func face(_ g: inout GraphicsContext, beard: Bool, hair: Color, skin: Color) {
        let wide = mood == .caught
        if beard {
            var b = Path()
            b.move(to: p(31, 74))
            b.addQuadCurve(to: p(60, 104), control: p(34, 104))
            b.addQuadCurve(to: p(89, 74), control: p(86, 104))
            b.addQuadCurve(to: p(72, 79), control: p(80, 82))
            b.addLine(to: p(48, 79))
            b.addQuadCurve(to: p(31, 74), control: p(40, 82))
            g.fill(b, with: .color(hair))
            g.fill(Path(CGRect(x: 47, y: 82, width: 26, height: 10)), with: .color(skin))
        }
        let dx: CGFloat = mood == .selected ? 2 : 0
        if wide {
            g.fill(circle(47, 64, 8), with: .color(.white))
            g.fill(circle(73, 64, 8), with: .color(.white))
        }
        let r: CGFloat = wide ? 5 : 3.6
        g.fill(circle(47 + dx, 64, r), with: .color(ink))
        g.fill(circle(73 + dx, 64, r), with: .color(ink))

        var lines = Path()
        if wide {
            lines.move(to: p(38, 47)); lines.addLine(to: p(52, 43))
            lines.move(to: p(82, 47)); lines.addLine(to: p(68, 43))
        } else {
            lines.move(to: p(39, 50)); lines.addLine(to: p(53, 50))
            lines.move(to: p(67, 50)); lines.addLine(to: p(81, 50))
        }
        lines.move(to: p(60, 68)); lines.addLine(to: p(57, 76)); lines.addLine(to: p(62, 76))
        g.stroke(lines, with: .color(ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))

        var mouth = Path()
        switch mood {
        case .calm:
            mouth.move(to: p(52, 85)); mouth.addQuadCurve(to: p(68, 85), control: p(60, 88))
        case .selected:
            mouth.move(to: p(56, 85)); mouth.addLine(to: p(65, 85))
        case .caught:
            mouth.move(to: p(50, 87))
            mouth.addQuadCurve(to: p(58, 87), control: p(54, 81))
            mouth.addQuadCurve(to: p(66, 87), control: p(62, 93))
            mouth.addLine(to: p(71, 87))
        case .relieved:
            mouth.move(to: p(49, 82)); mouth.addQuadCurve(to: p(71, 82), control: p(60, 93))
        }
        g.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    private func sweat(_ g: inout GraphicsContext) {
        var drops = Path()
        for (x, y) in [(97.0, 44.0), (21.0, 58.0)] {
            drops.move(to: p(x, y))
            drops.addQuadCurve(to: p(x, y + 14), control: p(x - 9, y + 13))
            drops.addQuadCurve(to: p(x, y), control: p(x + 9, y + 13))
        }
        g.fill(drops, with: .color(color(0x7FD0EE)))
    }

    // MARK: 小物

    private func accessoryShape(_ g: inout GraphicsContext, _ kind: Int) {
        switch kind {
        case 1: // 眼鏡
            var glasses = circle(47, 64, 10)
            glasses.addPath(circle(73, 64, 10))
            glasses.move(to: p(57, 63)); glasses.addLine(to: p(63, 63))
            g.stroke(glasses, with: .color(ink), lineWidth: 2.5)
        case 2: // 帽子
            var dome = Path()
            dome.move(to: p(26, 40))
            dome.addQuadCurve(to: p(60, 12), control: p(26, 14))
            dome.addQuadCurve(to: p(94, 40), control: p(94, 14))
            dome.closeSubpath()
            g.fill(dome, with: .color(silhouette ? ink : color(0x2F4D8F)))
            var brim = Path()
            brim.move(to: p(24, 39)); brim.addLine(to: p(96, 39))
            brim.addQuadCurve(to: p(88, 48), control: p(98, 48))
            brim.addLine(to: p(32, 48))
            brim.addQuadCurve(to: p(24, 39), control: p(22, 48))
            brim.closeSubpath()
            g.fill(brim, with: .color(ink))
            if !silhouette {
                var badge = Path()
                badge.addLines([p(60, 19), p(66, 23), p(65, 32), p(60, 36), p(55, 32), p(54, 23)])
                badge.closeSubpath()
                g.fill(badge, with: .color(color(0xF2C744)))
            }
        case 3: // バンダナ
            var cloth = Path()
            cloth.move(to: p(26, 44))
            cloth.addQuadCurve(to: p(60, 12), control: p(30, 12))
            cloth.addQuadCurve(to: p(94, 44), control: p(90, 12))
            cloth.addQuadCurve(to: p(26, 44), control: p(60, 28))
            cloth.move(to: p(92, 38)); cloth.addLine(to: p(106, 34)); cloth.addLine(to: p(101, 44))
            cloth.addLine(to: p(107, 52)); cloth.addLine(to: p(92, 46))
            cloth.closeSubpath()
            g.fill(cloth, with: .color(silhouette ? ink : color(0xF7F3EA)))
            if !silhouette {
                for (x, y) in [(46.0, 27.0), (62.0, 21.0), (78.0, 28.0)] {
                    g.fill(circle(x, y, 3), with: .color(color(0xCF2A1F)))
                }
            }
        case 4: // ヘッドホン
            let tint = silhouette ? ink : color(0xCF2A1F)
            var band = Path()
            band.move(to: p(25, 62))
            band.addCurve(to: p(95, 62), control1: p(22, 2), control2: p(98, 2))
            g.stroke(band, with: .color(tint), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            for x in [17.0, 89.0] {
                g.fill(Path(roundedRect: CGRect(x: x, y: 56, width: 14, height: 24), cornerRadius: 6), with: .color(tint))
            }
        default:
            break
        }
    }

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
}

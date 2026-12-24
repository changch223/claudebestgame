import SwiftUI

/// 各 Item の frame（"sheet" 座標空間＝ScrollView のコンテンツ座標）を集める
struct ItemFramesKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

let sheetSpace = "sheet"

extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

/// 2 点を結ぶ二次ベジェ。control を渡さなければ少し弧を描く
struct ArcLine: Shape {
    var from: CGPoint
    var to: CGPoint
    var control: CGPoint? = nil

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(from.x, from.y), .init(to.x, to.y)) }
        set {
            from = CGPoint(x: newValue.first.first, y: newValue.first.second)
            to = CGPoint(x: newValue.second.first, y: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: from)
        p.addQuadCurve(to: to, control: control ?? LineRoute.bent(from, to, min(46, hypot(to.x - from.x, to.y - from.y) * 0.22)))
        return p
    }
}

/// カードの縁どうしを結ぶ線。ほかのカード（の文字）をなるべく横切らない経路を選ぶ
struct LineRoute: Equatable {
    var from: CGPoint
    var to: CGPoint
    var control: CGPoint

    static func bent(_ a: CGPoint, _ b: CGPoint, _ bend: CGFloat) -> CGPoint {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(1, hypot(dx, dy))
        return CGPoint(x: (a.x + b.x) / 2 - dy / len * bend, y: (a.y + b.y) / 2 + dx / len * bend)
    }

    private static func edges(_ r: CGRect) -> [CGPoint] {
        [CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.midX, y: r.maxY),
         CGPoint(x: r.minX, y: r.midY), CGPoint(x: r.maxX, y: r.midY)]
    }

    static func between(_ a: CGRect, _ b: CGRect, others: [CGRect], width: CGFloat) -> LineRoute {
        // 端の点そのものは数えないように少し内側を判定に使う
        let blocks = (others + [a, b]).map { $0.insetBy(dx: 3, dy: 3) }
        var best = LineRoute(from: a.center, to: b.center, control: a.center)
        var bestScore = CGFloat.infinity
        for p in edges(a) {
            for q in edges(b) {
                let len = hypot(q.x - p.x, q.y - p.y)
                for bend in [0, 1, -1, 2.2, -2.2] as [CGFloat] {
                    let c = bent(p, q, bend * min(34, max(18, len * 0.18)))
                    var hits = 0, outside = 0
                    for i in 1..<24 {
                        let t = CGFloat(i) / 24, u = 1 - t
                        let pt = CGPoint(x: u * u * p.x + 2 * u * t * c.x + t * t * q.x,
                                         y: u * u * p.y + 2 * u * t * c.y + t * t * q.y)
                        if blocks.contains(where: { $0.contains(pt) }) { hits += 1 }
                        if pt.x < 3 || pt.x > width - 3 { outside += 1 }
                    }
                    // 短すぎる線は見えないので避ける
                    let score = CGFloat(hits) * 40 + CGFloat(outside) * 60 + len * 0.4 + abs(bend) * 6 + (len < 24 ? 120 : 0)
                    if score < bestScore { bestScore = score; best = LineRoute(from: p, to: q, control: c) }
                }
            }
        }
        return best
    }
}

/// 正解時に trim で描かれる赤線
struct AnimatedLine: View {
    let route: LineRoute
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            ArcLine(from: route.from, to: route.to, control: route.control)
                .trim(from: 0, to: progress)
                .stroke(Color.shu, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .shadow(color: Color.shu.opacity(0.35), radius: 3)
            Circle().fill(Color.shu).frame(width: 9, height: 9).position(route.from)
            Circle().fill(Color.shu).frame(width: 9, height: 9).position(route.to).opacity(progress)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.42)) { progress = 1 }
        }
    }
}

/// スクロールコンテンツ座標で描く線のレイヤー
struct LinesLayer: View {
    let session: CaseSession
    let frames: [String: CGRect]

    private var pairs: [ItemPair] {
        if let p = session.solvedPair { return [p] }
        return session.found.map(\.pair)
    }

    var body: some View {
        GeometryReader { g in
            ZStack {
                ForEach(pairs, id: \.self) { p in
                    if let r = route(p, width: g.size.width) { AnimatedLine(route: r) }
                }
                if let m = session.missLine, let r = route(m, width: g.size.width) {
                    ArcLine(from: r.from, to: r.to, control: r.control)
                        .stroke(Color.shu.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 6]))
                        .transition(.opacity)
                }
                if let src = session.dragSourceID, let f = frames[src], let loc = session.dragLocation {
                    let from = CGPoint(x: f.midX, y: loc.y < f.midY ? f.minY : f.maxY)
                    ArcLine(from: from, to: loc)
                        .stroke(Color.shu, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    Circle().fill(Color.shu).frame(width: 14, height: 14).position(loc)
                    Circle().fill(Color.shu).frame(width: 10, height: 10).position(from)
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: session.missLine)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func route(_ p: ItemPair, width: CGFloat) -> LineRoute? {
        guard let a = frames[p.a], let b = frames[p.b] else { return nil }
        let others = frames.filter { $0.key != p.a && $0.key != p.b }.map(\.value)
        return LineRoute.between(a, b, others: others, width: width)
    }
}

/// カードに付ける「結べる」振る舞い（frame 収集・揺れ・タップ・長押しドラッグ）
struct Connectable: ViewModifier {
    let id: String
    let session: CaseSession
    let frames: [String: CGRect]

    @State private var shake: CGFloat = 0
    @GestureState private var gestureActive = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { g in
                    Color.clear.preference(key: ItemFramesKey.self, value: [id: g.frame(in: .named(sheetSpace))])
                })
            .modifier(ShakeEffect(animatableData: shake))
            .onChange(of: session.shakeToken) {
                if session.shakeIDs.contains(id), !reduceMotion {
                    withAnimation(.linear(duration: 0.45)) { shake += 1 }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { session.tap(id) }
            }
            .gesture(dragGesture)
            .onChange(of: gestureActive) {
                // ジェスチャがキャンセルされても状態を残さない
                if !gestureActive, session.dragSourceID == id { session.endDrag(dropOn: nil) }
            }
    }

    private func hit(_ point: CGPoint) -> String? {
        frames.first { $0.key != id && $0.value.insetBy(dx: -4, dy: -4).contains(point) }?.key
    }

    private var dragGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.18)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(sheetSpace)))
            .updating($gestureActive) { _, state, _ in state = true }
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if session.dragSourceID == nil {
                    session.beginDrag(from: id)
                    session.dragLocation = frames[id]?.center
                }
                if let drag {
                    session.dragLocation = drag.location
                    let target = hit(drag.location)
                    if session.dragTargetID != target { session.dragTargetID = target }
                }
            }
            .onEnded { value in
                if case .second(true, let drag?) = value {
                    session.endDrag(dropOn: hit(drag.location))
                } else {
                    session.endDrag(dropOn: nil)
                }
            }
    }
}

extension View {
    func connectable(id: String, session: CaseSession, frames: [String: CGRect]) -> some View {
        modifier(Connectable(id: id, session: session, frames: frames))
    }
}

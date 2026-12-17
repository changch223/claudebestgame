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

/// 2 点を結ぶ二次ベジェ（少し弧を描く）
struct ArcLine: Shape {
    var from: CGPoint
    var to: CGPoint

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
        let dx = to.x - from.x, dy = to.y - from.y
        let len = max(1, hypot(dx, dy))
        let bend = min(46, len * 0.22)
        let mid = CGPoint(x: (from.x + to.x) / 2 - dy / len * bend, y: (from.y + to.y) / 2 + dx / len * bend)
        p.addQuadCurve(to: to, control: mid)
        return p
    }
}

/// 正解時に trim で描かれる赤線
struct AnimatedLine: View {
    let from: CGPoint
    let to: CGPoint
    @State private var progress: CGFloat = 0

    var body: some View {
        ArcLine(from: from, to: to)
            .trim(from: 0, to: progress)
            .stroke(Color.shu, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .shadow(color: Color.shu.opacity(0.35), radius: 3)
            .onAppear {
                withAnimation(.easeOut(duration: 0.42)) { progress = 1 }
            }
    }
}

/// スクロールコンテンツ座標で描く線のレイヤー
struct LinesLayer: View {
    let session: CaseSession
    let frames: [String: CGRect]

    var body: some View {
        ZStack {
            if let p = session.solvedPair, let a = frames[p.a], let b = frames[p.b] {
                AnimatedLine(from: a.center, to: b.center)
            }
            if let m = session.missLine, let a = frames[m.a], let b = frames[m.b] {
                ArcLine(from: a.center, to: b.center)
                    .stroke(Color.shu.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 6]))
                    .transition(.opacity)
            }
            if let src = session.dragSourceID, let f = frames[src], let loc = session.dragLocation {
                ArcLine(from: f.center, to: loc)
                    .stroke(Color.shu, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                Circle().fill(Color.shu).frame(width: 14, height: 14).position(loc)
                Circle().fill(Color.shu).frame(width: 10, height: 10).position(f.center)
            }
        }
        .animation(.easeOut(duration: 0.25), value: session.missLine)
        .allowsHitTesting(false)
    }
}

/// カードに付ける「結べる」振る舞い（frame 収集・揺れ・タップ・長押しドラッグ）
struct Connectable: ViewModifier {
    let id: String
    let session: CaseSession
    let frames: [String: CGRect]

    @State private var shake: CGFloat = 0
    @GestureState private var gestureActive = false

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { g in
                    Color.clear.preference(key: ItemFramesKey.self, value: [id: g.frame(in: .named(sheetSpace))])
                })
            .modifier(ShakeEffect(animatableData: shake))
            .onChange(of: session.shakeToken) {
                if session.shakeIDs.contains(id) {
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

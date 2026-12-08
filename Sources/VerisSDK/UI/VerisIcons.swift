import UIKit

/// Ports of the Android capture SDK vector drawables (res/drawable/*.xml). The `pathData`
/// strings are copied verbatim and parsed by ``AndroidVectorPath`` so the iOS icons are the
/// exact same geometry (24×24 viewport) rather than SF Symbol look-alikes.
enum VerisIcon {
    case challengeBlink      // ic_challenge_blink.xml
    case challengeHeadTurn   // ic_challenge_head_turn.xml
    case challengeNod        // ic_challenge_nod.xml
    case chevronLeft         // chevron_left_20.xml (stroked)
    case volumeUp            // volume_up_20.xml (stroked)
    case volumeOff           // volume_off_20.xml (stroked)
    case bulb                // veris_ic_bulb.xml
    case shieldX             // veris_ic_shield_x.xml
    case glasses             // veris_ic_glasses.xml

    struct Part { let d: String; let stroke: CGFloat? }   // stroke == nil → filled

    var parts: [Part] {
        switch self {
        case .challengeBlink:
            return [Part(d: "M12,4.5C7,4.5 2.73,7.61 1,12c1.73,4.39 6,7.5 11,7.5s9.27,-3.11 11,-7.5C21.27,7.61 17,4.5 12,4.5zM12,17c-2.76,0 -5,-2.24 -5,-5s2.24,-5 5,-5 5,2.24 5,5 -2.24,5 -5,5zM12,9c-1.66,0 -3,1.34 -3,3s1.34,3 3,3 3,-1.34 3,-3 -1.34,-3 -3,-3z", stroke: nil)]
        case .challengeHeadTurn:
            return [Part(d: "M6.99,11L3,11L3,13L6.99,13V16L11,12L6.99,8V11zM17.01,8V11L21,11V13L17.01,13V16L13,12L17.01,8z", stroke: nil)]
        case .challengeNod:
            return [Part(d: "M16,17.01V13L14,13V17.01L11,17.01L15,21L19,17.01H16zM9,3L5,6.99H8V11L10,11V6.99L13,6.99L9,3z", stroke: nil)]
        case .chevronLeft:
            return [Part(d: "M15,6 L9,12 L15,18", stroke: 2.8)]
        case .volumeUp:
            return [Part(d: "M11,5 L6,9 H3 V15 H6 L11,19 Z", stroke: 2.4),
                    Part(d: "M15.54,8.46 C16.47,9.4 17,10.65 17,12 C17,13.35 16.47,14.6 15.54,15.54", stroke: 2.4),
                    Part(d: "M18.36,5.64 C20.09,7.36 21,9.65 21,12 C21,14.35 20.09,16.64 18.36,18.36", stroke: 2.4)]
        case .volumeOff:
            return [Part(d: "M11,5 L6,9 H3 V15 H6 L11,19 Z", stroke: 2.4),
                    Part(d: "M17,9 L23,15", stroke: 2.4),
                    Part(d: "M23,9 L17,15", stroke: 2.4)]
        case .bulb:
            return [Part(d: "M9,21c0,0.55 0.45,1 1,1h4c0.55,0 1,-0.45 1,-1v-1H9V21zM12,2C8.14,2 5,5.14 5,9c0,2.38 1.19,4.47 3,5.74V17c0,0.55 0.45,1 1,1h6c0.55,0 1,-0.45 1,-1v-2.26c1.81,-1.27 3,-3.36 3,-5.74C19,5.14 15.86,2 12,2z", stroke: nil)]
        case .shieldX:
            return [Part(d: "M12,1L3,5v6c0,5.55 3.84,10.74 9,12 5.16,-1.26 9,-6.45 9,-12V5L12,1zM14.5,13.09L13.09,14.5 12,13.41 10.91,14.5 9.5,13.09 10.59,12 9.5,10.91 10.91,9.5 12,10.59 13.09,9.5 14.5,10.91 13.41,12 14.5,13.09z", stroke: nil)]
        case .glasses:
            // The Android lens rings are SVG arcs (A); the parser has no arc support, so the two
            // even-odd rings are added as circles in `cgPath` below.
            return [Part(d: "M9.4,11.6c0.4,-0.9 1.3,-1.5 2.6,-1.5s2.2,0.6 2.6,1.5l1.35,-0.6c-0.65,-1.5 -2.1,-2.4 -3.95,-2.4s-3.3,0.9 -3.95,2.4z", stroke: nil),
                    Part(d: "M2,11.2l1.6,0l0,-1.5l-1.6,0z", stroke: nil),
                    Part(d: "M20.4,11.2l1.6,0l0,-1.5l-1.6,0z", stroke: nil)]
        }
    }

    /// Render to a template image of `size` points (tint with `UIImageView.tintColor`).
    func image(size: CGFloat = 24) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.scaleBy(x: size / 24, y: size / 24)
            cg.setFillColor(UIColor.black.cgColor)
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            for part in parts {
                cg.addPath(AndroidVectorPath.parse(part.d))
                if let w = part.stroke { cg.setLineWidth(w); cg.strokePath() } else { cg.fillPath(using: .evenOdd) }
            }
            if self == .glasses {
                for cx in [6.5, 17.5] as [CGFloat] {
                    let ring = CGMutablePath()
                    ring.addEllipse(in: CGRect(x: cx - 3, y: 9.5, width: 6, height: 6))
                    ring.addEllipse(in: CGRect(x: cx - 1.5, y: 11, width: 3, height: 3))
                    cg.addPath(ring)
                    cg.fillPath(using: .evenOdd)
                }
            }
        }
        return img.withRenderingMode(.alwaysTemplate)
    }
}

/// Minimal parser for Android `pathData` / SVG path strings: M m L l H h V v C c S s Q q Z z,
/// with implicit command repetition. (Arcs are not used by the ported icons.)
enum AndroidVectorPath {
    static func parse(_ d: String) -> CGPath {
        let path = CGMutablePath()
        var tokens: [Character] = []
        var nums: [CGFloat] = []
        var cmds: [(Character, [CGFloat])] = []

        // Tokenise into (command, args) groups.
        var current: Character? = nil
        var numBuf = ""
        func flushNum() {
            if !numBuf.isEmpty, let v = Double(numBuf) { nums.append(CGFloat(v)) }
            numBuf = ""
        }
        for ch in d {
            if ch.isLetter && ch != "e" && ch != "E" {
                flushNum()
                if let c = current { cmds.append((c, nums)) }
                current = ch; nums = []
                tokens.append(ch)
            } else if ch == "-" {
                if let last = numBuf.last, last == "e" || last == "E" { numBuf.append(ch) }
                else { flushNum(); numBuf = "-" }
            } else if ch == "." {
                if numBuf.contains(".") { flushNum() }
                numBuf.append(ch)
            } else if ch.isNumber || ch == "e" || ch == "E" {
                numBuf.append(ch)
            } else {
                flushNum()
            }
        }
        flushNum()
        if let c = current { cmds.append((c, nums)) }

        var p = CGPoint.zero
        var start = CGPoint.zero
        var lastCtrl: CGPoint? = nil

        for (cmd, args) in cmds {
            let rel = cmd.isLowercase
            let base = cmd.uppercased().first!
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { rel ? CGPoint(x: p.x + x, y: p.y + y) : CGPoint(x: x, y: y) }
            var i = 0
            switch base {
            case "Z":
                path.closeSubpath(); p = start; lastCtrl = nil
            case "M":
                var first = true
                while i + 1 < args.count {
                    let q = pt(args[i], args[i + 1]); i += 2
                    if first { path.move(to: q); start = q; first = false } else { path.addLine(to: q) }
                    p = q
                }
                lastCtrl = nil
            case "L":
                while i + 1 < args.count { let q = pt(args[i], args[i + 1]); i += 2; path.addLine(to: q); p = q }
                lastCtrl = nil
            case "H":
                while i < args.count { let q = CGPoint(x: rel ? p.x + args[i] : args[i], y: p.y); i += 1; path.addLine(to: q); p = q }
                lastCtrl = nil
            case "V":
                while i < args.count { let q = CGPoint(x: p.x, y: rel ? p.y + args[i] : args[i]); i += 1; path.addLine(to: q); p = q }
                lastCtrl = nil
            case "C":
                while i + 5 < args.count {
                    let c1 = pt(args[i], args[i + 1]), c2 = pt(args[i + 2], args[i + 3]), e = pt(args[i + 4], args[i + 5])
                    i += 6
                    path.addCurve(to: e, control1: c1, control2: c2); lastCtrl = c2; p = e
                }
            case "S":
                while i + 3 < args.count {
                    let c1 = lastCtrl.map { CGPoint(x: 2 * p.x - $0.x, y: 2 * p.y - $0.y) } ?? p
                    let c2 = pt(args[i], args[i + 1]), e = pt(args[i + 2], args[i + 3])
                    i += 4
                    path.addCurve(to: e, control1: c1, control2: c2); lastCtrl = c2; p = e
                }
            case "Q":
                while i + 3 < args.count {
                    let c = pt(args[i], args[i + 1]), e = pt(args[i + 2], args[i + 3]); i += 4
                    path.addQuadCurve(to: e, control: c); lastCtrl = nil; p = e
                }
            default:
                break
            }
        }
        _ = tokens
        return path
    }
}

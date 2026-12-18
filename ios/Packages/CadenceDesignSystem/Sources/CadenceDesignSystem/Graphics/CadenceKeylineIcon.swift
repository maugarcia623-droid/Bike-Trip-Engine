import SwiftUI

/// Authentic Keyline Rounded Duotone icon set traced 1:1 from `@keyline-icons/react/dist/duotone.js`.
public enum CadenceIconName: String, Sendable, CaseIterable, Hashable {
    case alarmClock
    case arrowLeft
    case arrowRight
    case arrowRightLeft
    case arrowUpRight
    case badgeInfo
    case baguette
    case banana
    case banknote
    case bike
    case bikeFast
    case bin
    case bottle
    case briefcase
    case calculator
    case calendar
    case camera
    case check
    case chevronDown
    case chevronLeft
    case chevronRight
    case chevronUp
    case circleAlert
    case circleCheck
    case circleChevronDown
    case circleChevronUp
    case circleDashedCheck
    case circleX
    case clipboardCheck
    case clock
    case cloudCheck
    case cloudDownload
    case cloudRain
    case cloudSun
    case coffee
    case compass
    case croissant
    case droplet
    case droplets
    case eye
    case eyeOff
    case feather
    case flag
    case flame
    case flashlight
    case gauge
    case hanger
    case infinity
    case link2
    case luggage
    case map
    case mapPin
    case maximize2
    case moon
    case moreHorizontal
    case mountain
    case mountains
    case navigation
    case newspaper
    case octagonX
    case play
    case plus
    case refreshCw
    case rotateCcw
    case route
    case scissors
    case settings
    case shareNetwork
    case shield
    case shieldCheck
    case showerHead
    case skipForward
    case skull
    case slidersHorizontal
    case sparkles
    case sun
    case sunHorizon
    case tent
    case timer
    case train
    case triangleAlert
    case trophy
    case upload
    case users
    case utensils
    case wind
    case wrench
    case x
    case zap
}

public struct KeylinePathLayer: Sendable, Equatable {
    public let d: String
    public let fillCurrentColor: Bool
    public let fillOpacity: Double
    public let evenOddFill: Bool
    public let strokeCurrentColor: Bool
    public let strokeOpacity: Double

    public init(
        d: String,
        fillCurrentColor: Bool,
        fillOpacity: Double,
        evenOddFill: Bool,
        strokeCurrentColor: Bool,
        strokeOpacity: Double
    ) {
        self.d = d
        self.fillCurrentColor = fillCurrentColor
        self.fillOpacity = fillOpacity
        self.evenOddFill = evenOddFill
        self.strokeCurrentColor = strokeCurrentColor
        self.strokeOpacity = strokeOpacity
    }
}

/// Pure Swift SVG path parser supporting the exact `M/L/H/V/C/Z` command subset used by Keyline Duotone 24×24 vectors.
public enum CadenceSvgPathParser {
    private enum Token {
        case command(Character)
        case number(CGFloat)
    }

    public static func parse(_ d: String, in rect: CGRect) -> Path {
        let scaleX = rect.width / 24.0
        let scaleY = rect.height / 24.0
        let tokens = tokenize(d)
        var path = Path()
        var idx = 0
        var current = CGPoint.zero
        var subStart = CGPoint.zero
        var activeCmd: Character = "M"

        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scaleX, y: rect.minY + y * scaleY)
        }

        func readNum() -> CGFloat? {
            guard idx < tokens.count, case .number(let n) = tokens[idx] else { return nil }
            idx += 1
            return n
        }

        while idx < tokens.count {
            if case .command(let cmd) = tokens[idx] {
                activeCmd = cmd
                idx += 1
                if cmd == "Z" || cmd == "z" {
                    path.closeSubpath()
                    current = subStart
                }
                continue
            }

            switch activeCmd {
            case "M":
                guard let x = readNum(), let y = readNum() else { idx += 1; continue }
                current = CGPoint(x: x, y: y)
                subStart = current
                path.move(to: pt(x, y))
                activeCmd = "L"
            case "L":
                guard let x = readNum(), let y = readNum() else { idx += 1; continue }
                current = CGPoint(x: x, y: y)
                path.addLine(to: pt(x, y))
            case "H":
                guard let x = readNum() else { idx += 1; continue }
                current = CGPoint(x: x, y: current.y)
                path.addLine(to: pt(current.x, current.y))
            case "V":
                guard let y = readNum() else { idx += 1; continue }
                current = CGPoint(x: current.x, y: y)
                path.addLine(to: pt(current.x, current.y))
            case "C":
                guard let x1 = readNum(), let y1 = readNum(),
                      let x2 = readNum(), let y2 = readNum(),
                      let x = readNum(), let y = readNum() else { idx += 1; continue }
                current = CGPoint(x: x, y: y)
                path.addCurve(to: pt(x, y), control1: pt(x1, y1), control2: pt(x2, y2))
            default:
                idx += 1
            }
        }
        return path
    }

    private static func tokenize(_ d: String) -> [Token] {
        var result: [Token] = []
        let chars = Array(d)
        var i = 0
        let n = chars.count

        while i < n {
            let c = chars[i]
            if c == " " || c == "," || c == "\n" || c == "\t" {
                i += 1
                continue
            }
            if c.isLetter {
                result.append(.command(c))
                i += 1
                continue
            }
            if c == "-" || c == "+" || c == "." || c.isNumber {
                let start = i
                if c == "-" || c == "+" { i += 1 }
                var seenDot = (c == ".")
                while i < n {
                    let ch = chars[i]
                    if ch.isNumber {
                        i += 1
                    } else if ch == "." && !seenDot {
                        seenDot = true
                        i += 1
                    } else {
                        break
                    }
                }
                if let val = Double(String(chars[start..<i])) {
                    result.append(.number(CGFloat(val)))
                }
                continue
            }
            i += 1
        }
        return result
    }
}

private struct KeylineLayerShape: Shape {
    let d: String
    func path(in rect: CGRect) -> Path {
        CadenceSvgPathParser.parse(d, in: rect)
    }
}

/// Renders any Keyline Rounded Duotone icon using the active `.foregroundStyle` tint.
public struct CadenceKeylineIcon: View {
    private let name: CadenceIconName
    private let size: CGFloat
    private let strokeWidth: CGFloat

    public init(_ name: CadenceIconName, size: CGFloat = 18, strokeWidth: CGFloat? = nil) {
        self.name = name
        self.size = size
        self.strokeWidth = strokeWidth ?? max(1.4, (size / 24.0) * 2.0)
    }

    public var body: some View {
        let layers = Self.layers(for: name)
        ZStack {
            ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
                if layer.fillCurrentColor && layer.fillOpacity > 0 {
                    KeylineLayerShape(d: layer.d)
                        .fill(
                            .foreground.opacity(layer.fillOpacity),
                            style: FillStyle(eoFill: layer.evenOddFill)
                        )
                }
                if layer.strokeCurrentColor && layer.strokeOpacity > 0 {
                    KeylineLayerShape(d: layer.d)
                        .stroke(
                            .foreground.opacity(layer.strokeOpacity),
                            style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
                        )
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    public static func layers(for name: CadenceIconName) -> [KeylinePathLayer] {
        switch name {

        case .alarmClock:
            return [
                KeylinePathLayer(d: "M12 4C16.9706 4 21 8.0294 21 13C21 17.9706 16.9706 22 12 22C7.0294 22 3 17.9706 3 13C3 8.0294 7.0294 4 12 4Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 9L12 13L16 13M3 5.0627C4.1606 3.7467 5.5957 2.7013 7.2042 2M21 5.0627C19.8394 3.7467 18.4043 2.7013 16.7958 2M8 19.9282L6.8038 22M16 19.9282L17.1962 22", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .arrowLeft:
            return [
                KeylinePathLayer(d: "M19 12H5.94129M11.8771 5L5.17385 11.5875C4.94205 11.8153 4.94205 12.1847 5.17385 12.4125L11.8771 19", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .arrowRight:
            return [
                KeylinePathLayer(d: "M5 12H18.0587M12.1229 5L18.8261 11.5875C19.058 11.8153 19.058 12.1847 18.8261 12.4125L12.1229 19", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .arrowRightLeft:
            return [
                KeylinePathLayer(d: "M3 7L21 7M17 3L21 7L17 11", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M21 17L3 17M7 21L3 17L7 13", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .arrowUpRight:
            return [
                KeylinePathLayer(d: "M6 6H17.5C17.77614 6 18 6.22386 18 6.5V18M7.2 16.8L17.4 6.6", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .badgeInfo:
            return [
                KeylinePathLayer(d: "M21.3891 8.1109C22.4205 9.1424 23 10.5413 23 12C23 13.4587 22.4205 14.8576 21.3891 15.8891C21.3891 18.9267 18.9267 21.3891 15.8891 21.3891C14.8576 22.4205 13.4587 23 12 23C10.5413 23 9.1424 22.4205 8.1109 21.3891C5.0733 21.3891 2.6109 18.9267 2.6109 15.8891C1.5795 14.8576 1 13.4587 1 12C1 10.5413 1.5795 9.1424 2.6109 8.1109C2.6109 5.0733 5.0733 2.6109 8.1109 2.6109C9.1424 1.5795 10.5413 1 12 1C13.4587 1 14.8576 1.5795 15.8891 2.6109C18.9267 2.6109 21.3891 5.0733 21.3891 8.1109Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 17V11", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M13 7C13 6.4477 12.5523 6 12 6C11.4477 6 11 6.4477 11 7C11 7.5523 11.4477 8 12 8C12.5523 8 13 7.5523 13 7Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .baguette:
            return [
                KeylinePathLayer(d: "M1 7.5L1 6.362C1 5.8942 1.164 5.4411 1.4636 5.0817L3.4319 2.7196C3.8119 2.2636 4.3748 2 4.9684 2L19.0316 2C19.6252 2 20.1881 2.2636 20.5681 2.7196L22.5364 5.0817C22.836 5.4411 23 5.8942 23 6.362L23 7.5C23 8.8519 22.2214 10.0829 21 10.6623L21 19C21 20.6569 19.6569 22 18 22L6 22C4.3431 22 3 20.6569 3 19L3 10.6623C1.7786 10.0829 1 8.8519 1 7.5Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M19.5 10C18.8281 10 18.1845 9.7296 17.7143 9.2496C17.5262 9.0577 17.2688 8.9495 17 8.9495C16.7312 8.9495 16.4738 9.0577 16.2857 9.2496C15.8155 9.7296 15.1719 10 14.5 10C13.8281 10 13.1845 9.7296 12.7143 9.2496C12.5262 9.0577 12.2688 8.9495 12 8.9495C11.7312 8.9495 11.4738 9.0577 11.2857 9.2496C10.8155 9.7296 10.1719 10 9.5 10C8.8281 10 8.1845 9.7296 7.7143 9.2496C7.5262 9.0577 7.2688 8.9495 7 8.9495C6.7312 8.9495 6.4738 9.0577 6.2857 9.2496C5.8155 9.7296 5.1719 10 4.5 10M7 8.9495L7 6.362M12 8.9495L12 6.362M17 8.9495L17 6.362", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M9 20L9 15C9 14.4477 9.4477 14 10 14L14 14C14.5523 14 15 14.4477 15 15L15 20L9 20Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .banana:
            return [
                KeylinePathLayer(d: "M2.0563 2.025C2.5478 1.914 3.1189 2.176 3.2859 2.664L4.192 5.318C4.2134 5.38 4.2638 5.428 4.3268 5.446C4.3989 5.466 4.4719 5.49 4.5357 5.514L4.7676 5.618C5.2704 5.875 5.6956 6.295 5.9798 6.745C6.5115 7.586 7.2038 8.53 8.0419 9.497C8.0739 9.533 8.1188 9.558 8.1669 9.564L8.248 9.575C9.342 9.802 11.1983 10.034 13.2227 9.997C15.2685 9.959 17.4515 9.626 19.1309 8.83C19.6816 8.62 20.4867 8.794 20.9287 9.237L21.5739 10.177L21.5768 10.182L21.5826 10.192C21.586 10.199 21.5903 10.206 21.5944 10.212C21.9245 10.719 21.9224 11.382 21.567 11.885L21.5573 11.895L21.5485 11.905L21.4957 11.973C21.494 11.975 21.4925 11.977 21.4909 11.98C21.4897 11.981 21.4892 11.983 21.4879 11.985L20.8513 12.715C20.1567 13.487 19.2998 14.369 18.4299 15.128C18.1515 15.371 17.8631 15.606 17.5755 15.824C17.5169 15.868 17.4872 15.942 17.4984 16.015C17.5097 16.087 17.6041 16.163 17.6731 16.188C18.7153 16.541 19.8591 16.83 21.0114 16.996C22.0121 17.14 22.8818 17.933 22.9867 19.003L23 19.273C22.9214 20.19 22.258 21.12 21.3161 21.336C18.3239 22.018 14.0483 22.389 10.1715 21.37C6.2458 20.337 2.6608 17.844 1.3712 12.818C1.1433 11.93 0.9493 10.664 1.0119 9.421C1.0689 8.294 1.3497 6.981 2.2187 6.059C2.2696 6.005 2.2866 5.927 2.2626 5.856L1.3917 3.311C1.2148 2.791 1.5397 2.207 2.0563 2.025Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M2.0643 2.022C2.5225 1.918 3.0735 2.192 3.2711 2.62L4.191 5.316C4.2124 5.378 4.2632 5.427 4.3267 5.445L4.5405 5.514L4.7632 5.615C5.1943 5.834 5.5692 6.175 5.8465 6.548L5.9802 6.743L6.1916 7.07C6.1952 7.076 6.1992 7.082 6.2034 7.087L6.2053 7.089L6.4377 7.434C8.9262 11.039 13.9597 15.978 21.0114 16.996C22.0784 17.15 22.9967 18.134 22.9975 19.312C22.9242 20.172 22.2416 21.05 21.393 21.318C18.4008 22 14.0483 22.389 10.1714 21.37C6.3692 20.369 2.8837 17.996 1.4971 13.278L1.3712 12.817L1.2874 12.471C1.0992 11.618 0.9572 10.507 1.0118 9.421C1.0689 8.294 1.3496 6.98 2.2187 6.059C2.2696 6.005 2.2865 5.927 2.2626 5.856L1.3917 3.311C1.2144 2.79 1.5453 2.202 2.0643 2.022Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .bike:
            return [
                KeylinePathLayer(d: "M23 17.5C23 19.9853 20.9853 22 18.5 22C16.0147 22 14 19.9853 14 17.5C14 15.0147 16.0147 13 18.5 13C20.9853 13 23 15.0147 23 17.5ZM10 17.5C10 19.9853 7.9853 22 5.5 22C3.0147 22 1 19.9853 1 17.5C1 15.0147 3.0147 13 5.5 13C7.9853 13 10 15.0147 10 17.5Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 17L12.8981 13.4076C12.957 13.1719 12.8381 12.928 12.6161 12.8294L9.3302 11.369C8.9701 11.2089 8.9281 10.7146 9.2559 10.496L13.9757 7.3495C14.2437 7.1709 14.6082 7.2884 14.7212 7.59L15.8783 10.6756C15.9515 10.8707 16.1381 11 16.3465 11L18.5 11M17 5C17.5523 5 18 4.5523 18 4C18 3.4477 17.5523 3 17 3C16.4477 3 16 3.4477 16 4C16 4.5523 16.4477 5 17 5Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .bikeFast:
            return [
                KeylinePathLayer(d: "M23 17.5C23 19.9853 20.9853 22 18.5 22C16.0147 22 14 19.9853 14 17.5C14 15.0147 16.0147 13 18.5 13C20.9853 13 23 15.0147 23 17.5ZM10 17.5C10 19.9853 7.9853 22 5.5 22C3.0147 22 1 19.9853 1 17.5C1 15.0147 3.0147 13 5.5 13C7.9853 13 10 15.0147 10 17.5Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 17L12.8981 13.4076C12.957 13.1719 12.8381 12.928 12.6161 12.8294L9.3302 11.369C8.9701 11.2089 8.9281 10.7146 9.2559 10.496L13.9757 7.3495C14.2437 7.1709 14.6082 7.2884 14.7212 7.59L15.8783 10.6756C15.9515 10.8707 16.1381 11 16.3465 11L18.5 11M2 6L8 6M2 10L5 10M17 5C17.5523 5 18 4.5523 18 4C18 3.4477 17.5523 3 17 3C16.4477 3 16 3.4477 16 4C16 4.5523 16.4477 5 17 5Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .bottle:
            return [
                KeylinePathLayer(d: "M15 1C15.8284 1 16.5 1.67162 16.5 2.5C16.5 3.15996 16.0727 3.71735 15.4805 3.91797C15.4802 3.94532 15.4814 3.97265 15.4815 4C15.482 4.34415 15.506 4.68878 15.6074 5.05664C15.7206 5.46538 15.927 5.90337 16.2998 6.40039C17.3716 7.82951 17.7677 9.26525 17.9141 10.5098C17.9433 10.7585 17.9629 10.9996 17.9756 11.2314C18.001 11.6955 18 12.1226 18 12.5V19C18 19.2151 17.9727 19.4635 17.9121 19.7295C17.9069 19.7526 17.9003 19.7755 17.8945 19.7988C17.8781 19.8653 17.8597 19.9327 17.8389 20.001C17.8278 20.0374 17.8151 20.0736 17.8027 20.1104C17.7837 20.1671 17.7644 20.2247 17.7422 20.2822C17.7251 20.3264 17.7046 20.3696 17.6856 20.4141C17.6654 20.4612 17.6464 20.5093 17.624 20.5566C17.603 20.6011 17.5797 20.6449 17.5566 20.6895C17.529 20.7428 17.5004 20.7964 17.4697 20.8496C17.4467 20.8896 17.4222 20.929 17.3975 20.9688C17.3644 21.022 17.3302 21.0752 17.294 21.1279C17.241 21.2049 17.186 21.2821 17.126 21.3574C17.1135 21.3731 17.1007 21.3887 17.0879 21.4043C17.0682 21.4283 17.0478 21.4518 17.0273 21.4756C17.007 21.4992 16.986 21.5225 16.9648 21.5459C16.9452 21.5677 16.9256 21.5898 16.9053 21.6113C16.8883 21.6294 16.871 21.6472 16.8535 21.665C16.8266 21.6925 16.7995 21.72 16.7715 21.7471C16.7514 21.7665 16.7307 21.7855 16.71 21.8047C16.6889 21.8242 16.6681 21.844 16.6465 21.8633C16.6129 21.8931 16.578 21.922 16.543 21.9512C16.53 21.9619 16.5171 21.9727 16.5039 21.9834C16.4701 22.0108 16.4356 22.0377 16.4004 22.0645C16.381 22.0792 16.3616 22.0939 16.3418 22.1084C16.3123 22.1301 16.2824 22.1517 16.252 22.1729C16.2275 22.1899 16.2029 22.207 16.1777 22.2236C16.1413 22.2478 16.1042 22.2715 16.0664 22.2949C16.046 22.3076 16.0257 22.3206 16.0049 22.333C15.978 22.3491 15.9504 22.3642 15.9229 22.3799C15.825 22.4357 15.7235 22.4895 15.6172 22.54C15.5944 22.5509 15.571 22.5607 15.5479 22.5713C15.5072 22.5898 15.4667 22.6093 15.4248 22.627C15.3934 22.6402 15.3612 22.6522 15.3291 22.665C15.2582 22.6933 15.1857 22.7203 15.1113 22.7461C15.019 22.7781 14.924 22.808 14.8262 22.8359C14.7221 22.8657 14.6153 22.8951 14.5049 22.9199C14.2195 22.9843 13.9453 23 13.71 23H10.29L10.1065 22.9961C10.0938 22.9956 10.0812 22.9938 10.0684 22.9932C10.0353 22.9916 10.0018 22.9898 9.96778 22.9873C9.8855 22.9812 9.8006 22.9729 9.71387 22.96C9.71133 22.9596 9.70861 22.9603 9.70606 22.96L9.49512 22.9199C9.41026 22.9008 9.32722 22.8804 9.2461 22.8584C6.7357 22.1763 6.00001 20.1291 6.00001 19V12.5C6.00001 12.1226 5.99901 11.6955 6.02442 11.2314C6.03713 10.9996 6.05667 10.7585 6.08594 10.5098C6.11522 10.2607 6.15434 10.004 6.20704 9.74121C6.23338 9.6099 6.26243 9.47692 6.2959 9.34277C6.53008 8.40383 6.95005 7.40062 7.7002 6.40039C8.00022 6.00037 8.19056 5.63773 8.31348 5.29883C8.33189 5.24783 8.34891 5.1975 8.36426 5.14746C8.37357 5.11732 8.38236 5.08744 8.39063 5.05762C8.50006 4.66039 8.52181 4.29057 8.51856 3.91895C7.92665 3.71815 7.50001 3.15974 7.50001 2.5C7.50001 1.67162 8.17162 1 9.00001 1H15Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M18 19C18 19.2151 17.9727 19.4635 17.9121 19.7295C17.9069 19.7526 17.9003 19.7755 17.8945 19.7988C17.8781 19.8653 17.8597 19.9327 17.8389 20.001C17.8278 20.0374 17.8151 20.0736 17.8027 20.1104C17.7836 20.1671 17.7644 20.2247 17.7422 20.2822C17.7251 20.3264 17.7045 20.3696 17.6855 20.4141C17.6654 20.4612 17.6464 20.5093 17.624 20.5566C17.603 20.6011 17.5797 20.6449 17.5566 20.6895C17.529 20.7428 17.5004 20.7964 17.4697 20.8496C17.4467 20.8896 17.4222 20.929 17.3975 20.9688C17.3644 21.022 17.3302 21.0752 17.2939 21.1279C17.241 21.2049 17.186 21.2821 17.126 21.3574C17.1135 21.3731 17.1007 21.3887 17.0879 21.4043C17.0682 21.4283 17.0478 21.4518 17.0273 21.4756C17.007 21.4992 16.986 21.5225 16.9648 21.5459C16.9452 21.5677 16.9256 21.5898 16.9053 21.6113C16.8883 21.6294 16.871 21.6472 16.8535 21.665C16.8266 21.6925 16.7995 21.72 16.7715 21.7471C16.7514 21.7665 16.7307 21.7855 16.71 21.8047C16.6889 21.8242 16.6681 21.8441 16.6465 21.8633C16.6129 21.8931 16.578 21.922 16.543 21.9512C16.53 21.9619 16.5171 21.9727 16.5039 21.9834C16.4701 22.0108 16.4355 22.0377 16.4004 22.0645C16.381 22.0792 16.3616 22.0939 16.3418 22.1084C16.3123 22.1301 16.2824 22.1517 16.252 22.1729C16.2275 22.1899 16.2028 22.207 16.1777 22.2236C16.1413 22.2478 16.1041 22.2715 16.0664 22.2949C16.046 22.3076 16.0257 22.3206 16.0049 22.333C15.978 22.3491 15.9504 22.3642 15.9229 22.3799C15.825 22.4357 15.7235 22.4895 15.6172 22.54C15.5944 22.5509 15.571 22.5607 15.5479 22.5713C15.5072 22.5898 15.4666 22.6093 15.4248 22.627C15.3934 22.6402 15.3612 22.6522 15.3291 22.665C15.2582 22.6933 15.1857 22.7203 15.1113 22.7461C15.019 22.7781 14.924 22.808 14.8262 22.8359C14.7221 22.8657 14.6152 22.8951 14.5049 22.9199C14.2195 22.9843 13.9453 23 13.71 23H10.29L10.1064 22.9961C10.0938 22.9956 10.0812 22.9938 10.0684 22.9932C10.0353 22.9916 10.0018 22.9898 9.96777 22.9873C9.8855 22.9812 9.80059 22.9729 9.71387 22.96C9.71132 22.9596 9.7086 22.9603 9.70605 22.96L9.49512 22.9199C9.41026 22.9008 9.32721 22.8804 9.24609 22.8584C6.7357 22.1763 6 20.1291 6 19V13.2764H7C7.4814 13.2764 7.94986 13.4038 8.33496 13.6387C8.72001 13.8735 9.18862 14 9.66992 14C10.1512 14 10.6199 13.8735 11.0049 13.6387C11.39 13.4038 11.8585 13.2764 12.3398 13.2764C12.8212 13.2764 13.2897 13.4038 13.6748 13.6387C14.0598 13.8735 14.5285 14 15.0098 14C15.8525 14 16.6231 13.6129 17 13H18V19Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .briefcase:
            return [
                KeylinePathLayer(d: "M5 5.5L19 5.5C21.2091 5.5 23 7.2909 23 9.5L23 18C23 20.2091 21.2091 22 19 22L5 22C2.7909 22 1 20.2091 1 18L1 9.5C1 7.2909 2.7909 5.5 5 5.5Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8.25 6C8.25 4.3431 9.5931 3 11.25 3L12.75 3C14.4069 3 15.75 4.3431 15.75 6M2 10.5C6 12.75 18 12.75 22 10.5M9.5 12.1132L9.5 13.5C9.5 14.6046 10.3954 15.5 11.5 15.5L12.5 15.5C13.6046 15.5 14.5 14.6046 14.5 13.5L14.5 12.1132", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .calculator:
            return [
                KeylinePathLayer(d: "M7 1L17 1C19.2091 1 21 2.7909 21 5L21 19C21 21.2091 19.2091 23 17 23L7 23C4.7909 23 3 21.2091 3 19L3 5C3 2.7909 4.7909 1 7 1Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M6 6L18 6M12 18L16 18", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M9 10C9 10.5523 8.5523 11 8 11C7.4477 11 7 10.5523 7 10C7 9.4477 7.4477 9 8 9C8.5523 9 9 9.4477 9 10ZM13 10C13 10.5523 12.5523 11 12 11C11.4477 11 11 10.5523 11 10C11 9.4477 11.4477 9 12 9C12.5523 9 13 9.4477 13 10ZM17 10C17 10.5523 16.5523 11 16 11C15.4477 11 15 10.5523 15 10C15 9.4477 15.4477 9 16 9C16.5523 9 17 9.4477 17 10ZM9 14C9 14.5523 8.5523 15 8 15C7.4477 15 7 14.5523 7 14C7 13.4477 7.4477 13 8 13C8.5523 13 9 13.4477 9 14ZM13 14C13 14.5523 12.5523 15 12 15C11.4477 15 11 14.5523 11 14C11 13.4477 11.4477 13 12 13C12.5523 13 13 13.4477 13 14ZM17 14C17 14.5523 16.5523 15 16 15C15.4477 15 15 14.5523 15 14C15 13.4477 15.4477 13 16 13C16.5523 13 17 13.4477 17 14ZM9 18C9 18.5523 8.5523 19 8 19C7.4477 19 7 18.5523 7 18C7 17.4477 7.4477 17 8 17C8.5523 17 9 17.4477 9 18Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .calendar:
            return [
                KeylinePathLayer(d: "M6 4H18C20.2091 4 22 5.79086 22 8V18C22 20.2091 20.2091 22 18 22H6C3.79086 22 2 20.2091 2 18V8C2 5.79086 3.79086 4 6 4Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M7 11L17 11M8 3L8 7M16 3L16 7", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .check:
            return [
                KeylinePathLayer(d: "M5 12L9.66667 17L19 7", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .chevronDown:
            return [
                KeylinePathLayer(d: "M6 9L12 15L18 9", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .chevronLeft:
            return [
                KeylinePathLayer(d: "M15 6L9 12L15 18", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .chevronRight:
            return [
                KeylinePathLayer(d: "M9 6L15 12L9 18", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .chevronUp:
            return [
                KeylinePathLayer(d: "M6 15L12 9L18 15", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .circleAlert:
            return [
                KeylinePathLayer(d: "M23 12C23 18.07513 18.07513 23 12 23C5.92487 23 1 18.07513 1 12C1 5.92487 5.92487 1 12 1C18.07513 1 23 5.92487 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 7V13", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M13 17C13 17.55228 12.55228 18 12 18C11.44772 18 11 17.55228 11 17C11 16.44772 11.44772 16 12 16C12.55228 16 13 16.44772 13 17Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .circleCheck:
            return [
                KeylinePathLayer(d: "M23 12C23 18.0751 18.0751 23 12 23C5.92487 23 1 18.0751 1 12C1 5.92487 5.92487 1 12 1C18.0751 1 23 5.92487 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8 12L10.6667 15L16 9", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .circleChevronDown:
            return [
                KeylinePathLayer(d: "M23 12C23 18.0751 18.0751 23 12 23C5.92487 23 1 18.0751 1 12C1 5.92487 5.92487 1 12 1C18.0751 1 23 5.92487 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8 10L12 14L16 10", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .circleChevronUp:
            return [
                KeylinePathLayer(d: "M23 12C23 18.0751 18.0751 23 12 23C5.92487 23 1 18.0751 1 12C1 5.92487 5.92487 1 12 1C18.0751 1 23 5.92487 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8 14L12 10L16 14", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .circleDashedCheck:
            return [
                KeylinePathLayer(d: "M21.8769 10.4357C22.041 11.4721 22.041 12.5279 21.8769 13.5643M20.0902 17.8778C19.4734 18.7268 18.7268 19.4734 17.8778 20.0902M13.5643 21.8769C12.5279 22.041 11.4721 22.041 10.4357 21.8769M6.1222 20.0902C5.2732 19.4734 4.5266 18.7268 3.9098 17.8778M2.1231 13.5643C1.959 12.5279 1.959 11.4721 2.1231 10.4357M3.9098 6.1222C4.5266 5.2732 5.2732 4.5266 6.1222 3.9098M10.4357 2.1231C11.4721 1.959 12.5279 1.959 13.5643 2.1231M17.8778 3.9098C18.7268 4.5266 19.4734 5.2732 20.0902 6.1222", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M8 12L10.6667 15L16 9", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .clipboardCheck:
            return [
                KeylinePathLayer(d: "M3 7C3 4.7909 4.7909 3 7 3L17 3C19.2091 3 21 4.7909 21 7L21 19C21 21.2091 19.2091 23 17 23L7 23C4.7909 23 3 21.2091 3 19L3 7Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M6 4C6 2.3431 7.3431 1 9 1L15 1C16.6569 1 18 2.3431 18 4L18 5C18 6.6569 16.6569 8 15 8L9 8C7.3431 8 6 6.6569 6 5L6 4ZM8 4L8 5C8 5.5523 8.4477 6 9 6L15 6C15.5523 6 16 5.5523 16 5L16 4C16 3.4477 15.5523 3 15 3L9 3C8.4477 3 8 3.4477 8 4Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M9 15L11 17L15 13", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .clock:
            return [
                KeylinePathLayer(d: "M12 1C18.0751 1 23 5.9249 23 12C23 18.0751 18.0751 23 12 23C5.9249 23 1 18.0751 1 12C1 5.9249 5.9249 1 12 1Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 6L12 12L17 12", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .cloudCheck:
            return [
                KeylinePathLayer(d: "M5 16.874C3.2748 16.4299 2 14.8638 2 13C2 10.7909 3.7909 9 6 9C6 5.6863 8.6863 3 12 3C15.3137 3 18 5.6863 18 9C20.2091 9 22 10.7909 22 13C22 14.8638 20.7252 16.4299 19 16.874", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M9 19L11 21L15 17", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .cloudDownload:
            return [
                KeylinePathLayer(d: "M4 16.4641C2.7624 15.7496 2 14.4291 2 13C2 10.7909 3.7909 9 6 9C6 5.6863 8.6863 3 12 3C15.3137 3 18 5.6863 18 9C20.2091 9 22 10.7909 22 13C22 14.4291 21.2376 15.7496 20 16.4641", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M12 13L12 21M8 17L12 21L16 17", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .cloudRain:
            return [
                KeylinePathLayer(d: "M4 16.4641C2.7624 15.7496 2 14.4291 2 13C2 10.7909 3.7909 9 6 9C6 5.6863 8.6863 3 12 3C15.3137 3 18 5.6863 18 9C20.2091 9 22 10.7909 22 13C22 14.4291 21.2376 15.7496 20 16.4641", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M8 17L8 21M12 17L12 21M16 17L16 21", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .cloudSun:
            return [
                KeylinePathLayer(d: "M10 23L19 23C21.2091 23 23 21.2091 23 19C23 17.1481 21.7288 15.5383 19.9273 15.109C19.491 12.4509 17.1937 10.5 14.5 10.5C11.8063 10.5 9.509 12.4509 9.0727 15.109C7.2712 15.5383 6 17.1481 6 19C6 21.2091 7.7909 23 10 23Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M7.6787 10.9281C7.5606 10.6329 7.5 10.3179 7.5 10C7.5 8.6193 8.6193 7.5 10 7.5C10.5583 7.5 11.1004 7.6868 11.5402 8.0308M3.5 10L2 10M5.4038 5.4038L4.3431 4.3431M10 3.5L10 2M14.5962 5.4038L15.6569 4.3431", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .coffee:
            return [
                KeylinePathLayer(d: "M16 13L17 13C18.6569 13 20 14.3431 20 16C20 17.6569 18.6569 19 17 19L16 19", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M5 10L15 10C16.1046 10 17 10.8954 17 12L17 19C17 21.2091 15.2091 23 13 23L7 23C4.7909 23 3 21.2091 3 19L3 12C3 10.8954 3.8954 10 5 10Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8.5 6C8.5 5.2131 8.8705 4.4721 9.5 4C10.1295 3.5279 10.5 2.7869 10.5 2M13.5 6C13.5 5.2131 13.8705 4.4721 14.5 4C15.1295 3.5279 15.5 2.7869 15.5 2", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .compass:
            return [
                KeylinePathLayer(d: "M23 12C23 18.0751 18.0751 23 12 23C5.9249 23 1 18.0751 1 12C1 5.9249 5.9249 1 12 1C18.0751 1 23 5.9249 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M15.1026 7.6325C15.8844 7.3719 16.6281 8.1156 16.3675 8.8974L14.8162 13.5513C14.6172 14.1485 14.1485 14.6172 13.5513 14.8162L8.8974 16.3675C8.1156 16.6281 7.3719 15.8844 7.6325 15.1026L9.1838 10.4487C9.3828 9.8515 9.8515 9.3828 10.4487 9.1838L15.1026 7.6325Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .croissant:
            return [
                KeylinePathLayer(d: "M12 4C12.352 4 12.7038 4.01 13.0547 4.04C13.5227 4.08 13.9888 4.13 14.4512 4.22C14.5667 4.24 14.6819 4.26 14.7969 4.28C15.8593 4.5 16.6922 5.26 17.0303 6.25C17.1319 6.54 17.1912 6.86 17.1953 7.18C17.5216 7.34 17.8395 7.51 18.1494 7.7C18.151 7.7 18.1527 7.7 18.1543 7.7C19.2365 8.35 20.2132 9.16 21.0449 10.11C21.4348 10.56 21.6518 11.13 21.6592 11.73C21.6581 11.75 21.657 11.78 21.6562 11.81C21.6559 11.83 21.6563 11.84 21.6562 11.86C21.6483 12.05 21.6186 12.25 21.5664 12.43C21.7052 12.63 21.8331 12.84 21.9531 13.05C21.9603 13.06 21.9672 13.08 21.9746 13.09C22.499 14.02 22.836 15.06 22.9531 16.15C22.9694 16.3 22.9817 16.45 22.9893 16.61C22.9958 16.74 23 16.87 23 17C23 18.66 21.6569 20 20 20C19.6034 20 19.1797 19.91 18.8086 19.75C17.9172 19.36 17.2574 18.54 17.0645 17.6C17.062 17.59 17.0583 17.58 17.0557 17.57C17.02 17.38 17 17.19 17 17C17 16.64 16.9034 16.3 16.7305 16C16.65 16.01 16.5689 16.02 16.4873 16.02C16.1437 16.02 15.8107 15.93 15.5166 15.76C15.4321 15.72 15.3513 15.66 15.2744 15.61C15.1729 15.53 15.0773 15.44 14.9912 15.34C14.7486 15.07 14.4706 14.83 14.165 14.64C13.9041 14.85 13.5917 14.99 13.2549 15.05L13.2422 15.05C13.1869 15.06 13.132 15.07 13.0781 15.08C13.022 15.08 12.9653 15.08 12.9082 15.08C12.7885 15.08 12.6661 15.07 12.5439 15.05C12.5387 15.05 12.5335 15.05 12.5283 15.05L12.5098 15.04L12.3584 15.02C12.3268 15.02 12.2954 15.01 12.2637 15.01H12.2598C12.175 15 12.0883 15 12 15C11.919 15 11.8415 15 11.7676 15.01C11.7399 15.01 11.7122 15.01 11.6846 15.02C11.6767 15.02 11.6689 15.02 11.6611 15.02C11.6426 15.02 11.624 15.02 11.6055 15.03L11.4541 15.05C11.329 15.07 11.2079 15.08 11.0918 15.08C10.983 15.08 10.8708 15.07 10.7568 15.05C10.7526 15.05 10.7484 15.05 10.7441 15.05C10.4073 14.99 10.0948 14.85 9.834 14.64C9.5287 14.83 9.2512 15.07 9.0088 15.34C8.9231 15.44 8.8275 15.53 8.7266 15.6C8.6483 15.66 8.5661 15.72 8.4805 15.76C8.187 15.93 7.8552 16.02 7.5127 16.02C7.4307 16.02 7.3494 16.01 7.2686 16C7.0958 16.3 7 16.64 7 17C7 17.19 6.9751 17.4 6.9395 17.59C6.7462 18.53 6.1097 19.34 5.2188 19.74C5.2127 19.74 5.2061 19.75 5.1992 19.75L5.1631 19.76C4.7919 19.92 4.3966 20 4 20C2.3431 20 1 18.66 1 17C1 16.87 1.0043 16.74 1.0107 16.61C1.0183 16.45 1.0305 16.3 1.0469 16.14C1.1639 15.06 1.5004 14.02 2.0244 13.09C2.027 13.08 2.0287 13.08 2.0312 13.07C2.155 12.85 2.2886 12.64 2.4326 12.43C2.3786 12.24 2.3481 12.04 2.3418 11.83C2.3417 11.83 2.3429 11.82 2.3428 11.81C2.3423 11.79 2.3407 11.77 2.3398 11.75C2.3399 11.72 2.3419 11.7 2.3428 11.67C2.3571 11.25 2.4771 10.84 2.6914 10.48C2.7677 10.35 2.8558 10.23 2.9551 10.11C3.7817 9.17 4.7514 8.36 5.8262 7.71C6.1433 7.52 6.4693 7.34 6.8037 7.18C6.8079 6.85 6.8685 6.53 6.9746 6.23C7.3172 5.25 8.1476 4.5 9.2031 4.28C9.3181 4.26 9.4333 4.24 9.5488 4.22C10.0112 4.13 10.4773 4.08 10.9453 4.04C11.2962 4.01 11.648 4 12 4Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M2.4277 12.47C2.4389 12.47 2.4485 12.48 2.4522 12.49L2.5073 12.65L2.5811 12.83C2.7827 13.25 3.1033 13.62 3.5147 13.88L6.4531 15.71C6.6887 15.86 6.9525 15.95 7.2256 15.99C7.2352 15.99 7.2436 16 7.2481 16.01C7.2525 16.02 7.2525 16.03 7.2481 16.04L7.207 16.11C7.0733 16.38 7.0001 16.69 7 17C6.9999 18.12 6.3745 19.14 5.3965 19.65L5.2002 19.75C4.8219 19.91 4.4122 20 4 20C2.4963 20 1.2501 18.89 1.0327 17.45L1 17.11C1.0001 15.47 1.503 13.79 2.3994 12.48L2.4121 12.47C2.417 12.47 2.4223 12.47 2.4277 12.47ZM21.5703 12.47C21.5817 12.47 21.5931 12.47 21.5996 12.48C22.4954 13.79 22.998 15.44 22.9981 17.08C22.9172 18.66 21.6047 20 20 20C19.7294 20 19.4591 19.96 19.1992 19.89L18.9095 19.8C17.8166 19.32 17.0002 18.19 17 17C16.9999 16.69 16.9253 16.39 16.791 16.11L16.749 16.04C16.7443 16.03 16.7446 16.02 16.749 16.01C16.7535 16 16.7619 15.99 16.7715 15.99C17.0458 15.95 17.3115 15.86 17.5479 15.71L20.4863 13.88C21.0027 13.55 21.3752 13.05 21.5494 12.48C21.5535 12.48 21.5647 12.47 21.5703 12.47Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12.3506 4C13.1717 4.02 13.9917 4.12 14.7969 4.28C16.1937 4.57 17.1982 5.8 17.1982 7.22L17.1836 7.51C17.1559 7.79 17.0874 8.08 16.9795 8.34L14.7627 13.83C14.4943 14.5 13.8944 14.96 13.2012 15.06L13.0606 15.08H13.0586L12.9082 15.08H12.9063L12.7266 15.08H12.7236L12.5449 15.05H12.542L12.5381 15.05L12.2743 15.01L12.001 15C11.8215 15 11.6309 15.02 11.454 15.05C11.3954 15.06 11.3333 15.07 11.2744 15.08H11.2725L11.0928 15.08C10.2785 15.08 9.5439 14.59 9.2383 13.83L7.0215 8.35C6.9609 8.2 6.8864 7.92 6.851 7.77L6.8161 7.5L6.8027 7.22C6.8028 5.8 7.8063 4.57 9.2031 4.28C10.008 4.12 10.8268 4.02 11.6475 4L12 4L12.3506 4Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .droplet:
            return [
                KeylinePathLayer(d: "M17.6 9.8C18.5088 11.0117 19 12.4854 19 14C19 17.866 15.866 21 12 21C8.134 21 5 17.866 5 14C5 12.4854 5.4912 11.0117 6.4 9.8L11.2 3.4C11.3889 3.1482 11.6852 3 12 3C12.3148 3 12.6111 3.1482 12.8 3.4L17.6 9.8Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .droplets:
            return [
                KeylinePathLayer(d: "M11.7956 3.2923L12.2512 2.7346C12.4411 2.5022 12.6783 2.3185 12.9428 2.193C13.2074 2.0675 13.4997 2 13.8 2C14.1003 2 14.3926 2.0675 14.6571 2.193C14.9217 2.3185 15.1589 2.5022 15.3488 2.7346L20.1503 8.6123C20.4494 8.9783 20.7145 9.3674 20.944 9.7747C21.1735 10.182 21.3673 10.6074 21.5238 11.0462C21.6802 11.4849 21.7993 11.937 21.8792 12.3976C21.9592 12.8583 22 13.3273 22 13.8C22 14.302 21.9548 14.7943 21.8679 15.2728C21.7811 15.7513 21.6527 16.2154 21.4867 16.6613C21.3207 17.1071 21.1171 17.5345 20.8799 17.9394C20.6426 18.3444 20.3718 18.727 20.0711 19.0835C19.7705 19.44 19.44 19.7705 19.0836 20.0711C18.727 20.3718 18.3444 20.6426 17.9394 20.8799C17.5345 21.1171 17.1071 21.3207 16.6613 21.4867C16.2154 21.6527 15.7513 21.7811 15.2728 21.8679C14.7943 21.9548 14.302 22 13.8 22C13.3296 22 12.8636 21.9596 12.4067 21.8808C11.9498 21.802 11.5019 21.6849 11.0678 21.5315C10.6337 21.378 10.2132 21.1883 9.8109 20.9643C9.4086 20.7403 9.0244 20.4821 8.663 20.1916C8.3016 19.9012 7.963 19.5785 7.6517 19.2258C7.1253 18.6293 7.4724 17.6869 8.2599 17.5742C8.6566 17.5174 9.0415 17.4293 9.4122 17.3127C9.783 17.196 10.14 17.0508 10.481 16.8796C10.8219 16.7085 11.1469 16.5114 11.4536 16.291C11.7603 16.0707 12.0486 15.8271 12.3162 15.563C12.5838 15.2988 12.8306 15.0143 13.0542 14.712C13.2777 14.4097 13.4781 14.0897 13.6527 13.7549C13.8274 13.4201 13.9765 13.0705 14.0976 12.7088C14.2188 12.347 14.312 11.9731 14.3749 11.5895C14.4379 11.206 14.4706 10.8126 14.4706 10.4118C14.4706 9.9947 14.4346 9.5808 14.364 9.1745C14.2935 8.7681 14.1884 8.3691 14.0504 7.982C13.9124 7.5948 13.7413 7.2194 13.5389 6.86C13.3364 6.5007 13.1025 6.1574 12.8386 5.8344L11.7956 4.5577C11.4948 4.1895 11.4948 3.6605 11.7956 3.2923Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M11.2897 7.0997C12.0534 8.0345 12.4706 9.2046 12.4706 10.4118C12.4706 13.3032 10.1267 15.6471 7.2353 15.6471C4.3439 15.6471 2 13.3032 2 10.4118C2 9.2046 2.4172 8.0345 3.1809 7.0997L6.0053 3.6423C6.307 3.273 6.7585 3.0588 7.2353 3.0588C7.7121 3.0588 8.1636 3.273 8.4653 3.6423L11.2897 7.0997Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .eye:
            return [
                KeylinePathLayer(d: "M1.0244 11.7805C2.1794 6.6471 6.7383 3 12 3C17.2617 3 21.8206 6.6471 22.9756 11.7805C23.0081 11.925 23.0081 12.075 22.9756 12.2195C21.8206 17.3529 17.2617 21 12 21C6.7383 21 2.1794 17.3529 1.0244 12.2195C0.9919 12.075 0.9919 11.925 1.0244 11.7805Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M15 12C15 13.6569 13.6569 15 12 15C10.3431 15 9 13.6569 9 12C9 10.3431 10.3431 9 12 9C13.6569 9 15 10.3431 15 12Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .feather:
            return [
                KeylinePathLayer(d: "M4.7461 19.2539C4.4156 18.9236 4.2075 18.4906 4.156 18.0262L3.5578 12.6421C3.5494 12.5667 3.5452 12.4908 3.5452 12.4149C3.5452 11.8692 3.762 11.3459 4.1479 10.9601L11.2663 3.8416C12.4455 2.6624 14.0448 2 15.7123 2C19.1849 2 22 4.8151 22 8.2877C22 9.9552 21.3376 11.5545 20.1584 12.7337L16.5992 16.2929L13.0399 19.8521C12.6541 20.238 12.1308 20.4548 11.5851 20.4548C11.5092 20.4548 11.4333 20.4506 11.3579 20.4422L5.9738 19.844C5.5094 19.7925 5.0764 19.5844 4.7461 19.2539Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M3 21L15.7124 8.28764M9.73007 14.2699L15.694 15.7838M9.73007 14.2699L8.4142 8.10794", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .flag:
            return [
                KeylinePathLayer(d: "M3 13.3739C3 14.1691 3.4711 14.8888 4.2 15.2069C5.3986 15.73 6.6922 16 8 16C9.5593 16 11.0947 15.6162 12.4706 14.8824C13.5568 14.303 14.7689 14 16 14C16.805 14 17.6047 14.1296 18.3684 14.3838C18.5721 14.4516 18.7853 14.4861 19 14.4861C20.1046 14.4861 21 13.5907 21 12.4861L21 3.6261C21 2.8309 20.5289 2.1112 19.8 1.7931C18.6014 1.27 17.3078 1 16 1C14.4407 1 12.9053 1.3838 11.5294 2.1176C10.4432 2.697 9.2311 3 8 3C6.7689 3 5.5568 2.697 4.4706 2.1176C4.3258 2.0404 4.1641 2 4 2C3.4477 2 3 2.4477 3 3L3 13.3739Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M4 3L4 22", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
            ]
        case .flame:
            return [
                KeylinePathLayer(d: "M16 2C16 4.1637 16.7018 6.269 18 8C19.2982 9.731 20 11.8363 20 14C20 18.4183 16.4183 22 12 22C7.5817 22 4 18.4183 4 14C4 12.8318 4.2558 11.6778 4.7495 10.6191C4.9138 10.2668 5.2672 10.0417 5.6558 10.0417C6.2081 10.0417 6.6558 10.4894 6.6558 11.0417C6.6558 11.2172 6.6096 11.3897 6.5219 11.5417C6.3463 11.8457 6.2539 12.1906 6.2539 12.5417C6.2539 13.6462 7.1494 14.5417 8.2539 14.5417C9.3585 14.5417 10.2539 13.6462 10.2539 12.5417C10.2539 8.2798 12.4181 4.3095 16 2Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .flashlight:
            return [
                KeylinePathLayer(d: "M17 18.9268C15.8 18.7841 14.6337 18.4349 13.5528 17.8944C12.3764 17.3062 11.0792 17 9.7639 17L4 17C2.3431 17 1 15.6569 1 14L1 10C1 8.3431 2.3431 7 4 7L9.7639 7C11.0792 7 12.3764 6.6938 13.5528 6.1056C14.6337 5.5651 15.8 5.2159 17 5.0732L17 18.9268Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M17 5.0732C17.4102 5.0244 17.823 5 18.2361 5L20 5C21.6569 5 23 6.3431 23 8L23 16C23 17.6569 21.6569 19 20 19L18.2361 19C17.823 19 17.4102 18.9756 17 18.9268L17 5.0732ZM12 13L10 13C9.4477 13 9 12.5523 9 12C9 11.4477 9.4477 11 10 11L12 11C12.5523 11 13 11.4477 13 12C13 12.5523 12.5523 13 12 13Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .gauge:
            return [
                KeylinePathLayer(d: "M23 12C23 18.0751 18.0751 23 12 23C5.9249 23 1 18.0751 1 12C1 5.9249 5.9249 1 12 1C18.0751 1 23 5.9249 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 12L12 7", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M14 12C14 13.1046 13.1046 14 12 14C10.8954 14 10 13.1046 10 12C10 10.8954 10.8954 10 12 10C13.1046 10 14 10.8954 14 12ZM7 12C7 12.5523 6.5523 13 6 13C5.4477 13 5 12.5523 5 12C5 11.4477 5.4477 11 6 11C6.5523 11 7 11.4477 7 12ZM8.7574 7.7574C8.7574 8.3096 8.3096 8.7574 7.7574 8.7574C7.2051 8.7574 6.7574 8.3096 6.7574 7.7574C6.7574 7.2051 7.2051 6.7574 7.7574 6.7574C8.3096 6.7574 8.7574 7.2051 8.7574 7.7574ZM17.2426 7.7574C17.2426 8.3096 16.7949 8.7574 16.2426 8.7574C15.6904 8.7574 15.2426 8.3096 15.2426 7.7574C15.2426 7.2051 15.6904 6.7574 16.2426 6.7574C16.7949 6.7574 17.2426 7.2051 17.2426 7.7574ZM19 12C19 12.5523 18.5523 13 18 13C17.4477 13 17 12.5523 17 12C17 11.4477 17.4477 11 18 11C18.5523 11 19 11.4477 19 12Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .hanger:
            return [
                KeylinePathLayer(d: "M11.1888 10.45C11.6961 10.12 12.475 10.21 12.972 10.56L21.5806 19.45C22.0045 19.9 22.0925 20.54 21.8932 21.06C21.7036 21.55 21.2028 21.95 20.5814 22L3.485 22C2.7959 22 2.3107 21.59 2.1087 21.06C1.9073 20.54 1.9878 19.9 2.4232 19.45L10.925 10.67C10.9276 10.67 10.9313 10.67 10.9338 10.67L10.9397 10.66L11.0447 10.56L11.0745 10.53L11.1888 10.45Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M11.0011 2C13.763 2 16.0021 4.24 16.0021 7C16.0021 8.13 15.4787 9.1 14.832 9.87C14.2115 10.61 13.4045 11.25 12.6454 11.77L12.2084 12.21C11.8178 12.6 11.1846 12.6 10.794 12.21C10.4034 11.82 10.4034 11.18 10.794 10.79L11.2941 10.29L11.3674 10.23L11.3683 10.23L11.3779 10.22L11.4465 10.17C11.4487 10.17 11.4502 10.16 11.4523 10.16C12.1597 9.69 12.8214 9.16 13.2965 8.59C13.7751 8.02 14.0017 7.49 14.0017 7C14.0017 5.34 12.6582 4 11.0011 4C9.3439 4 8.0004 5.34 8.0004 7C8.0004 7.55 7.5526 8 7.0002 8C6.4478 8 6 7.55 6 7C6 4.24 8.2391 2 11.0011 2Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .infinity:
            return [
                KeylinePathLayer(d: "M15.3333 9.0186C16.0667 8.3626 17.0161 8 18 8C20.2091 8 22 9.7909 22 12C22 14.2091 20.2091 16 18 16C17.0161 16 16.0667 15.6374 15.3333 14.9814L8.6667 9.0186C7.9333 8.3626 6.9839 8 6 8C3.7909 8 2 9.7909 2 12C2 14.2091 3.7909 16 6 16C6.9839 16 7.9333 15.6374 8.6667 14.9814Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .link2:
            return [
                KeylinePathLayer(d: "M9 17L7 17C4.2386 17 2 14.7614 2 12C2 9.2386 4.2386 7 7 7L9 7M15 7L17 7C19.7614 7 22 9.2386 22 12C22 14.7614 19.7614 17 17 17L15 17", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M8 12L16 12", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .luggage:
            return [
                KeylinePathLayer(d: "M9.2808 5L14.7192 5L14.4086 3.7575C14.2973 3.3123 13.8973 3 13.4384 3L10.5616 3C10.1027 3 9.7027 3.3123 9.5914 3.7575L9.2808 5ZM16.7808 5L17 5C18.6569 5 20 6.3431 20 8L20 18C20 19.6569 18.6569 21 17 21L7 21C5.3431 21 4 19.6569 4 18L4 8C4 6.3431 5.3431 5 7 5L7.2192 5L7.6512 3.2723C7.9851 1.9369 9.185 1 10.5616 1L13.4384 1C14.815 1 16.015 1.9369 16.3488 3.2724L16.7808 5Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M7 11L17 11M7 20L7 22M17 20L17 22", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .map:
            return [
                KeylinePathLayer(d: "M2 7.186141C2 6.089203 2.598693 5.079723 3.561252 4.553651L7.561252 2.36751C8.457833 1.877497 9.542167 1.877497 10.438748 2.36751L14.561642 4.620817C14.849146 4.777948 15.195387 4.784273 15.488438 4.637747L19.105573 2.82918C20.435375 2.164279 22 3.13127 22 4.618034L22 16.813859C22 17.910797 21.401307 18.920277 20.438748 19.446349L16.438748 21.63249C15.542167 22.122503 14.457833 22.122503 13.561252 21.63249L9.438358 19.379183C9.150854 19.222052 8.804613 19.215727 8.511562 19.362253L4.894427 21.17082C3.564625 21.835721 2 20.86873 2 19.381966Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8 2.1715C8.7967 1.8898 9.6842 1.9551 10.4387 2.3675L14.5616 4.6208C14.8491 4.7779 15.1954 4.7843 15.4884 4.6377L16 4.382L16 21.8285C15.2033 22.1102 14.3158 22.0449 13.5613 21.6325L9.4384 19.3792C9.1509 19.2221 8.8046 19.2157 8.5116 19.3623L8 19.618Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .mapPin:
            return [
                KeylinePathLayer(d: "M18.708204 16L12.745356 22.666667C12.555648 22.878767 12.284562 23 12 23C11.715438 23 11.444352 22.878767 11.254644 22.666667L5.291796 16C3.815931 14.349933 3 12.213797 3 10C3 5.029437 7.029437 1 12 1C16.970563 1 21 5.029437 21 10C21 12.213797 20.184069 14.349933 18.708204 16Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M15 10C15 11.6569 13.6569 13 12 13C10.3431 13 9 11.6569 9 10C9 8.3431 10.3431 7 12 7C13.6569 7 15 8.3431 15 10Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .maximize2:
            return [
                KeylinePathLayer(d: "M3 9L3 3.5C3 3.2239 3.2239 3 3.5 3L9 3M9 9L3.6 3.6M21 9L21 3.5C21 3.2239 20.7761 3 20.5 3L15 3M15 9L20.4 3.6M21 15L21 20.5C21 20.7761 20.7761 21 20.5 21L15 21M15 15L20.4 20.4M3 15L3 20.5C3 20.7761 3.2239 21 3.5 21L9 21M9 15L3.6 20.4", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .moon:
            return [
                KeylinePathLayer(d: "M21 12C21 16.9706 16.9706 21 12 21C7.0294 21 3 16.9706 3 12C3 7.0294 7.0294 3 12 3C9.9618 5.5477 10.1652 9.2206 12.4723 11.5277C14.7794 13.8348 18.4523 14.0382 21 12Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .mountain:
            return [
                KeylinePathLayer(d: "M10.12 9.0578L12.2255 4.204C12.4316 3.7227 12.8197 3.3425 13.3052 3.1464C13.5454 3.0497 13.802 3 14.0609 3C14.2854 3 14.5082 3.0373 14.7204 3.1105C15.2152 3.2816 15.6221 3.6416 15.8523 4.1118L17.8171 8.0763L16.9211 8.5203C16.888 8.5367 16.8558 8.5549 16.8247 8.5749C16.6047 8.7162 16.3967 8.8996 16.2504 9.0262C16.1042 9.1573 15.9509 9.2803 15.7911 9.3946C15.6502 9.4947 15.496 9.5747 15.3331 9.6323C15.1575 9.6911 14.9735 9.7211 14.7883 9.7211C14.7729 9.7211 14.7575 9.7209 14.7422 9.7204C14.6033 9.7178 14.4648 9.704 14.3281 9.6794C14.1511 9.6475 13.9765 9.6036 13.8054 9.5478C13.4176 9.4255 13.0133 9.3633 12.6066 9.3633C12.5784 9.3633 12.5501 9.3636 12.5219 9.3642C12.1449 9.3721 11.77 9.4217 11.4039 9.5121C11.1595 9.5717 10.9187 9.6456 10.6829 9.7333L10.12 9.0578Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8.683 10.4576C8.6852 10.4602 8.6873 10.4628 8.6895 10.4654L9.2288 11.1124L9.6745 10.0852L10.1201 9.0579L10.6829 9.7334C10.9188 9.6456 11.1595 9.5718 11.4039 9.5121C11.77 9.4217 12.1449 9.3721 12.5219 9.3642C12.5501 9.3636 12.5784 9.3633 12.6066 9.3633C13.0133 9.3633 13.4176 9.4256 13.8055 9.5479C13.9765 9.6036 14.1511 9.6476 14.3281 9.6795C14.4649 9.7041 14.6033 9.7178 14.7422 9.7205C14.7576 9.7209 14.773 9.7211 14.7883 9.7211C14.9735 9.7211 15.1575 9.6912 15.3331 9.6324C15.4961 9.5747 15.6502 9.4947 15.7912 9.3947C15.9509 9.2804 16.1042 9.1574 16.2504 9.0262C16.3967 8.8997 16.6048 8.7163 16.8247 8.575C16.8558 8.555 16.888 8.5368 16.9211 8.5203L17.8171 8.0764L18.2611 8.9722L22.7907 18.1118C22.9275 18.3879 22.9987 18.6919 22.9987 19C22.9987 20.1046 22.1033 21 20.9987 21L3.0015 21C2.0425 21.0009 1.2181 20.3207 1.0368 19.379C1.0123 19.2537 1 19.1264 1 18.9987C1 18.6504 1.0916 18.3083 1.2656 18.0066L5.4173 10.7523C5.7735 10.1298 6.4359 9.7458 7.1531 9.7458C7.7431 9.7458 8.303 10.0063 8.683 10.4576Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .mountains:
            return [
                KeylinePathLayer(d: "M10.12 9.0578L12.2255 4.204C12.4316 3.7227 12.8197 3.3425 13.3052 3.1464C13.5454 3.0497 13.802 3 14.0609 3C14.2854 3 14.5082 3.0373 14.7204 3.1105C15.2152 3.2816 15.6221 3.6416 15.8523 4.1118L17.8171 8.0763L16.9211 8.5203C16.888 8.5367 16.8558 8.5549 16.8247 8.5749C16.6047 8.7162 16.3967 8.8996 16.2504 9.0262C16.1042 9.1573 15.9509 9.2803 15.7911 9.3946C15.6502 9.4947 15.496 9.5747 15.3331 9.6323C15.1575 9.6911 14.9735 9.7211 14.7883 9.7211C14.7729 9.7211 14.7575 9.7209 14.7422 9.7204C14.6033 9.7178 14.4648 9.704 14.3281 9.6794C14.1511 9.6475 13.9765 9.6036 13.8054 9.5478C13.4176 9.4255 13.0133 9.3633 12.6066 9.3633C12.5784 9.3633 12.5501 9.3636 12.5219 9.3642C12.1449 9.3721 11.77 9.4217 11.4039 9.5121C11.1595 9.5717 10.9187 9.6456 10.6829 9.7333L10.12 9.0578Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8.683 10.4576C8.6852 10.4602 8.6873 10.4628 8.6895 10.4654L9.2288 11.1124L9.6745 10.0852L10.1201 9.0579L10.6829 9.7334C10.9188 9.6456 11.1595 9.5718 11.4039 9.5121C11.77 9.4217 12.1449 9.3721 12.5219 9.3642C12.5501 9.3636 12.5784 9.3633 12.6066 9.3633C13.0133 9.3633 13.4176 9.4256 13.8055 9.5479C13.9765 9.6036 14.1511 9.6476 14.3281 9.6795C14.4649 9.7041 14.6033 9.7178 14.7422 9.7205C14.7576 9.7209 14.773 9.7211 14.7883 9.7211C14.9735 9.7211 15.1575 9.6912 15.3331 9.6324C15.4961 9.5747 15.6502 9.4947 15.7912 9.3947C15.9509 9.2804 16.1042 9.1574 16.2504 9.0262C16.3967 8.8997 16.6048 8.7163 16.8247 8.575C16.8558 8.555 16.888 8.5368 16.9211 8.5203L17.8171 8.0764L18.2611 8.9722L22.7907 18.1118C22.9275 18.3879 22.9987 18.6919 22.9987 19C22.9987 20.1046 22.1033 21 20.9987 21L3.0015 21C2.0425 21.0009 1.2181 20.3207 1.0368 19.379C1.0123 19.2537 1 19.1264 1 18.9987C1 18.6504 1.0916 18.3083 1.2656 18.0066L5.4173 10.7523C5.7735 10.1298 6.4359 9.7458 7.1531 9.7458C7.7431 9.7458 8.303 10.0063 8.683 10.4576Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .newspaper:
            return [
                KeylinePathLayer(d: "M7 6C7 3.7909 8.7909 2 11 2L18 2C20.2091 2 22 3.7909 22 6L22 18C22 20.2091 20.2091 22 18 22L6 22C3.7909 22 2 20.2091 2 18L2 11C2 9.3431 3.3431 8 5 8L7 8L7 6Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M2 11C2 9.3431 3.3431 8 5 8L7 8L7 22L6 22C3.7909 22 2 20.2091 2 18L2 11Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 8L17 8M12 12L17 12M12 16L15 16", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .octagonX:
            return [
                KeylinePathLayer(d: "M14.5645 2C15.4927 2 16.3827 2.36902 17.0391 3.02539L20.9746 6.96094C21.631 7.61731 22 8.50729 22 9.43555V14.5645C22 15.4927 21.631 16.3827 20.9746 17.0391L17.0391 20.9746C16.3827 21.631 15.4927 22 14.5645 22H9.43555C8.50729 22 7.61731 21.631 6.96094 20.9746L3.02539 17.0391C2.36902 16.3827 2 15.4927 2 14.5645V9.43555C2 8.50729 2.36902 7.61731 3.02539 6.96094L6.96094 3.02539C7.61731 2.36902 8.50729 2 9.43555 2H14.5645Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M9 9L15 15M15 9L9 15", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .play:
            return [
                KeylinePathLayer(d: "M6 6C6 5.2291 6.4431 4.5268 7.1389 4.1949C7.8347 3.8629 8.6593 3.9605 9.2585 4.4456L17.6292 11.2228C17.8638 11.4127 18 11.6983 18 12C18 12.3017 17.8638 12.5873 17.6292 12.7772L9.2585 19.5544C8.6593 20.0395 7.8347 20.1371 7.1389 19.8051C6.4431 19.4732 6 18.7709 6 18Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .refreshCw:
            return [
                KeylinePathLayer(d: "M3.2117 13.9407C3.071 13.3034 3 12.6527 3 12C3 7.0294 7.0294 3 12 3C14.4831 3 16.8559 4.0259 18.5568 5.8349M19.7143 3L19.2707 6.105C19.2317 6.3784 18.9784 6.5683 18.705 6.5293L15.6 6.0857", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M20.7883 10.0593C20.929 10.6966 21 11.3473 21 12C21 16.9706 16.9706 21 12 21C9.5169 21 7.1441 19.9741 5.4432 18.1651M4.2857 21L4.7293 17.895C4.7683 17.6216 5.0216 17.4317 5.295 17.4707L8.4 17.9143", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .scissors:
            return [
                KeylinePathLayer(d: "M10 18C10 20.2091 8.2091 22 6 22C3.7909 22 2 20.2091 2 18C2 15.7909 3.7909 14 6 14C8.2091 14 10 15.7909 10 18ZM8 18C8 16.8954 7.1046 16 6 16C4.8954 16 4 16.8954 4 18C4 19.1046 4.8954 20 6 20C7.1046 20 8 19.1046 8 18ZM22 18C22 20.2091 20.2091 22 18 22C15.7909 22 14 20.2091 14 18C14 15.7909 15.7909 14 18 14C20.2091 14 22 15.7909 22 18ZM20 18C20 16.8954 19.1046 16 18 16C16.8954 16 16 16.8954 16 18C16 19.1046 16.8954 20 18 20C19.1046 20 20 19.1046 20 18Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8.1213 15.8787L17 3M15.8787 15.8787L12 10.2526M9.5708 6.729L7 3", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
            ]
        case .settings:
            return [
                KeylinePathLayer(d: "M12.6613 1C13.9228 1 14.9584 1.96 15.1096 3.19L15.3439 5.12C15.3448 5.12 15.3463 5.13 15.3478 5.14L15.3713 5.24C15.3734 5.25 15.3757 5.26 15.3791 5.26C15.4195 5.37 15.4927 5.45 15.5822 5.51L15.5851 5.51L15.7375 5.6C15.7434 5.6 15.7498 5.61 15.756 5.61L15.8107 5.63C15.8178 5.64 15.8258 5.64 15.8332 5.64C15.933 5.67 16.0404 5.67 16.1359 5.63L17.9035 4.86C19.0639 4.36 20.3958 4.83 21.0119 5.92L21.673 7.09C22.2453 8.11 22.0458 9.39 21.2053 10.17L21.0217 10.33L19.5099 11.5L19.4982 11.5C19.4884 11.51 19.4807 11.52 19.4767 11.53L19.4201 11.58C19.3492 11.67 19.3058 11.88 19.3058 12C19.3058 12.17 19.3836 12.4 19.5002 12.49L21.0314 13.68L21.206 13.83L21.3571 13.98C22.0679 14.77 22.2092 15.96 21.673 16.91L21.0119 18.08C20.3957 19.17 19.0649 19.64 17.9045 19.14L16.1349 18.37C16.006 18.32 15.8589 18.33 15.7365 18.4L15.5929 18.48C15.5908 18.48 15.5883 18.49 15.5861 18.49L15.5754 18.49C15.4547 18.57 15.3663 18.7 15.3469 18.86L15.1096 20.81C14.9584 22.04 13.9228 23 12.6613 23H11.339C10.0773 23 9.0401 22.04 8.8888 20.81L8.6525 18.86L8.6496 18.85L8.6437 18.82L8.6359 18.79L8.6115 18.72C8.6089 18.71 8.6062 18.7 8.6027 18.7C8.5622 18.61 8.4994 18.54 8.423 18.5C8.4205 18.49 8.4181 18.49 8.4152 18.49L8.4084 18.48L8.2619 18.4C8.1394 18.33 7.9916 18.32 7.8635 18.37L6.0959 19.14C5.0106 19.6 3.7699 19.22 3.1105 18.27L2.9821 18.07L2.3254 16.91C1.7152 15.82 1.9819 14.44 2.9689 13.68L4.4992 12.49C4.5053 12.49 4.5113 12.48 4.5168 12.48L4.5637 12.43C4.5693 12.43 4.5753 12.42 4.5803 12.42C4.6503 12.33 4.6935 12.12 4.6935 12C4.6935 11.88 4.6504 11.67 4.5803 11.58L4.5637 11.57L4.5168 11.52C4.5113 11.52 4.5053 11.51 4.4992 11.51L2.9689 10.32C1.9819 9.56 1.7152 8.18 2.3254 7.09L2.9819 5.93L3.1115 5.73C3.7711 4.78 5.011 4.4 6.0959 4.86L7.9107 5.65C8.0121 5.66 8.2465 5.61 8.3378 5.56C8.4621 5.48 8.6315 5.3 8.6515 5.14L8.8888 3.19C9.0401 1.96 10.0773 1 11.339 1H12.6613Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 8.5C13.933 8.5 15.5 10.07 15.5 12C15.5 13.93 13.933 15.5 12 15.5C10.067 15.5 8.5 13.93 8.5 12C8.5 10.07 10.067 8.5 12 8.5ZM12 10.5C11.1716 10.5 10.5 11.17 10.5 12C10.5 12.83 11.1716 13.5 12 13.5C12.8284 13.5 13.5 12.83 13.5 12C13.5 11.17 12.8284 10.5 12 10.5Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .shareNetwork:
            return [
                KeylinePathLayer(d: "M9.4551 9.9845L14.5449 7.0155M9.4551 14.0155L14.5449 16.9845", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M22 5C22 7.2092 20.2092 9 18 9C15.7908 9 14 7.2092 14 5C14 2.7908 15.7908 1 18 1C20.2092 1 22 2.7908 22 5ZM10 12C10 14.2092 8.2092 16 6 16C3.7908 16 2 14.2092 2 12C2 9.7908 3.7908 8 6 8C8.2092 8 10 9.7908 10 12ZM22 19C22 21.2092 20.2092 23 18 23C15.7908 23 14 21.2092 14 19C14 16.7908 15.7908 15 18 15C20.2092 15 22 16.7908 22 19Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .slidersHorizontal:
            return [
                KeylinePathLayer(d: "M3 5L12 5M21 5L16 5M3 12L10 12M21 12L14 12M3 19L10 19M21 19L14 19", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M16 3L16 7M10 10L10 14M14 17L14 21", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .sparkles:
            return [
                KeylinePathLayer(d: "M16.3954 8.8125L17.6711 12.0472C17.722 12.176 17.824 12.278 17.9528 12.3289L21.1875 13.6046C21.7606 13.8306 22.1372 14.384 22.1372 15C22.1372 15.616 21.7606 16.1694 21.1875 16.3954L17.9528 17.6711C17.824 17.722 17.722 17.824 17.6711 17.9528L16.3954 21.1875C16.1694 21.7606 15.616 22.1372 15 22.1372C14.384 22.1372 13.8306 21.7606 13.6046 21.1875L12.3289 17.9528C12.278 17.824 12.176 17.722 12.0472 17.6711L8.8125 16.3954C8.2394 16.1694 7.8628 15.616 7.8628 15C7.8628 14.384 8.2394 13.8306 8.8125 13.6046L12.0472 12.3289C12.176 12.278 12.278 12.176 12.3289 12.0472L13.6046 8.8125C13.8306 8.2394 14.384 7.8628 15 7.8628C15.616 7.8628 16.1694 8.2394 16.3954 8.8125Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M6.7151 3.1794L7.2131 4.4419C7.3655 4.8285 7.6715 5.1345 8.0581 5.2869L9.3206 5.7849C9.5117 5.8602 9.6372 6.0447 9.6372 6.25C9.6372 6.4553 9.5117 6.6398 9.3206 6.7151L8.0581 7.2131C7.6715 7.3655 7.3655 7.6715 7.2131 8.0581L6.7151 9.3206C6.6398 9.5117 6.4553 9.6372 6.25 9.6372C6.0447 9.6372 5.8602 9.5117 5.7849 9.3206L5.2869 8.0581C5.1345 7.6715 4.8285 7.3655 4.4419 7.2131L3.1794 6.7151C2.9883 6.6398 2.8628 6.4553 2.8628 6.25C2.8628 6.0447 2.9883 5.8602 3.1794 5.7849L4.4419 5.2869C4.8285 5.1345 5.1345 4.8285 5.2869 4.4419L5.7849 3.1794C5.8602 2.9883 6.0447 2.8628 6.25 2.8628C6.4553 2.8628 6.6398 2.9883 6.7151 3.1794Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
            ]
        case .sun:
            return [
                KeylinePathLayer(d: "M17.5 12C17.5 15.0377 15.0377 17.5 12 17.5C8.9624 17.5 6.5 15.0377 6.5 12C6.5 8.9624 8.9624 6.5 12 6.5C15.0377 6.5 17.5 8.9624 17.5 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M20.5 12L22 12M18.0104 18.0104L19.0711 19.0711M12 20.5L12 22M5.9896 18.0104L4.9289 19.0711M3.5 12L2 12M5.9896 5.9896L4.9289 4.9289M12 3.5L12 2M18.0104 5.9896L19.0711 4.9289", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .sunHorizon:
            return [
                KeylinePathLayer(d: "M7.5 15C7.5 12.515 9.515 10.5 12 10.5C14.485 10.5 16.5 12.515 16.5 15M2 15H3.5M20.5 15H22M4.929 7.929L5.99 8.99M19.071 7.929L18.01 8.99M12 6.5V5", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M4 19H20", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .tent:
            return [
                KeylinePathLayer(d: "M2.3619 20.0001L10.1862 3.1573C10.4044 2.6815 10.802 2.3114 11.2923 2.1278C11.5187 2.0433 11.7583 2 12 2C12.2417 2 12.4813 2.0433 12.7077 2.1278C13.198 2.3114 13.5956 2.6815 13.8138 3.1573L21.6381 20.0001L22 20.0001C22.5523 20.0001 23 20.4478 23 21.0001C23 21.5524 22.5523 22.0001 22 22.0001L2 22.0001C1.4477 22.0001 1 21.5524 1 21.0001C1 20.4478 1.4477 20.0001 2 20.0001L2.3619 20.0001Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M11 22.0001L11 12.3895C11 11.8372 11.4477 11.3895 12 11.3895C12.3892 11.3895 12.743 11.6153 12.9069 11.9682L17.5672 22.0001L11 22.0001Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .timer:
            return [
                KeylinePathLayer(d: "M12 5C16.9706 5 21 9.0294 21 14C21 18.9706 16.9706 23 12 23C7.0294 23 3 18.9706 3 14C3 9.0294 7.0294 5 12 5Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M9 2L15 2M12 2L12 6M12 14L12 10M17.6569 8.3431L19 7", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .triangleAlert:
            return [
                KeylinePathLayer(d: "M8.73282 3.88688C10.2061 1.37155 13.7947 1.37151 15.268 3.88688L22.4623 16.172C23.9502 18.7134 22.1759 21.9998 19.1947 22.0002H4.80607C1.82451 22.0001 0.0501869 18.7136 1.53849 16.172L8.73282 3.88688Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 9V13", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M13 17C13 17.5523 12.5523 18 12 18C11.4477 18 11 17.5523 11 17C11 16.4477 11.4477 16 12 16C12.5523 16 13 16.4477 13 17Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .upload:
            return [
                KeylinePathLayer(d: "M4 18L4 19C4 20.1046 4.8954 21 6 21L18 21C19.1046 21 20 20.1046 20 19L20 18", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M12 14L12 3M8 7L12 3L16 7", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .utensils:
            return [
                KeylinePathLayer(d: "M16 1C16.3897 1.0002 16.7762 1.0693 17.1418 1.204C17.498 1.3361 17.8313 1.523 18.1297 1.758C18.4283 1.9931 18.6944 2.2667 18.9213 2.5716C19.1541 2.8839 19.3502 3.2219 19.5059 3.5789C19.8319 4.3342 20.0001 5.1482 20.0001 5.9708C20.0001 5.9806 20 5.9903 20 6C20 6.0097 20.0001 6.0194 20.0001 6.0292C20.0001 6.8518 19.8319 7.6658 19.5059 8.4211C19.3502 8.7781 19.1541 9.1161 18.9213 9.4284C18.6944 9.7333 18.4283 10.0069 18.1297 10.242C17.8313 10.477 17.498 10.6639 17.1418 10.796C16.7763 10.9309 16.3897 11 16 11C15.6103 11 15.2237 10.9309 14.8581 10.796C14.502 10.6639 14.1687 10.477 13.8703 10.242C13.5717 10.0069 13.3055 9.7333 13.0787 9.4284C12.8459 9.1161 12.6497 8.7781 12.494 8.4211C12.1681 7.6658 11.9999 6.8518 11.9999 6.0292C11.9999 6.0195 12 6.0097 12 6C12 5.9903 11.9999 5.9805 11.9999 5.9708C11.9999 5.1482 12.1681 4.3342 12.494 3.5789C12.6497 3.2219 12.8459 2.8839 13.0787 2.5716C13.3055 2.2667 13.5717 1.9931 13.8703 1.758C14.1687 1.523 14.502 1.3361 14.8581 1.204C15.2238 1.0693 15.6103 1.0002 16 1ZM5 14C4.4477 14 4 13.5523 4 13L4 2.355C4 1.4159 5.0333 0.8414 5.8311 1.3402C8.4245 2.9611 10 5.8037 10 8.862L10 12.5C10 13.3284 9.3284 14 8.5 14L5 14Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M16 10L16 22M5 13L5 22", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
            ]
        case .wind:
            return [
                KeylinePathLayer(d: "M2 6L12 6C13.1046 6 14 5.1046 14 4C14 2.8954 13.1046 2 12 2C11.4696 2 10.9609 2.2107 10.5858 2.5858M6 12L20 12C21.1046 12 22 11.1046 22 10C22 8.8954 21.1046 8 20 8C19.4696 8 18.9609 8.2107 18.5858 8.5858M2 18L15 18C16.1046 18 17 18.8954 17 20C17 21.1046 16.1046 22 15 22C14.4696 22 13.9609 21.7893 13.5858 21.4142", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .wrench:
            return [
                KeylinePathLayer(d: "M17.9749 8.1464L19.5607 6.5607C19.9357 6.1856 20.4444 5.9749 20.9749 5.9749C22.0055 5.9749 22.8673 6.758 22.9657 7.7839C22.9886 8.0219 23 8.2609 23 8.5C23 12.6421 19.6421 16 15.5 16C11.3579 16 8 12.6421 8 8.5C8 4.3579 11.3579 1 15.5 1C15.7391 1 15.9781 1.0114 16.2161 1.0343C17.242 1.1327 18.0251 1.9945 18.0251 3.0251C18.0251 3.5556 17.8144 4.0643 17.4393 4.4393L15.8536 6.0251C15.5722 6.3064 15.4142 6.688 15.4142 7.0858C15.4142 7.9142 16.0858 8.5858 16.9142 8.5858C17.312 8.5858 17.6936 8.4278 17.9749 8.1464Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M15.3955 14.9992C15.3688 14.9987 15.342 14.9985 15.3152 14.9985C13.9891 14.9985 12.7173 15.5253 11.7797 16.463L7.1213 21.1213C6.5587 21.6839 5.7956 22 5 22C3.3431 22 2 20.6569 2 19C2 18.2044 2.3161 17.4413 2.8787 16.8787L7.537 12.2203C8.4747 11.2827 9.0015 10.0109 9.0015 8.6848C9.0015 8.658 9.0013 8.6312 9.0008 8.6045", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
            ]
        case .x:
            return [
                KeylinePathLayer(d: "M7 7L17 17M17 7L7 17", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .zap:
            return [
                KeylinePathLayer(d: "M12.9611 3.1513L3.1443 13.1497C3.0525 13.2432 3.001 13.369 3.001 13.5C3.001 13.7761 3.2249 14 3.501 14L9.8656 14C10.4178 14 10.8656 14.4477 10.8656 15C10.8656 15.0419 10.8629 15.0839 10.8577 15.1255L10.1861 20.4357C10.1834 20.4565 10.1821 20.4774 10.1821 20.4984C10.1821 20.7745 10.406 20.9984 10.6821 20.9984C10.8163 20.9984 10.9449 20.9445 11.0389 20.8487L20.8557 10.8503C20.9475 10.7568 20.999 10.631 20.999 10.5C20.999 10.2239 20.7751 10 20.499 10L14.1344 10C13.5822 10 13.1344 9.5523 13.1344 9C13.1344 8.9581 13.1371 8.9161 13.1423 8.8745L13.8139 3.5643C13.8166 3.5435 13.8179 3.5226 13.8179 3.5016C13.8179 3.2255 13.594 3.0016 13.3179 3.0016C13.1837 3.0016 13.0551 3.0555 12.9611 3.1513Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .banknote:
            return [
                KeylinePathLayer(d: "M23 17L23 7C23 5.3431 21.6569 4 20 4L4 4C2.3431 4 1 5.3431 1 7L1 17C1 18.6569 2.3431 20 4 20L20 20C21.6569 20 23 18.6569 23 17Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M14 12C14 13.1046 13.1046 14 12 14C10.8954 14 10 13.1046 10 12C10 10.8954 10.8954 10 12 10C13.1046 10 14 10.8954 14 12ZM17 9L18 9M7 15L6 15", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .camera:
            return [
                KeylinePathLayer(d: "M1 9C1 6.7909 2.7909 5 5 5L7 5L7.9 3.8C8.2777 3.2964 8.8705 3 9.5 3L14.5 3C15.1295 3 15.7223 3.2964 16.1 3.8L17 5L19 5C21.2091 5 23 6.7909 23 9L23 17C23 19.2091 21.2091 21 19 21L5 21C2.7909 21 1 19.2091 1 17Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M15 13C15 14.6569 13.6569 16 12 16C10.3431 16 9 14.6569 9 13C9 11.3431 10.3431 10 12 10C13.6569 10 15 11.3431 15 13Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .navigation:
            return [
                KeylinePathLayer(d: "M5.05837 18.2211L11.5195 5.29703C11.7175 4.90099 12.2825 4.90099 12.4805 5.29704L18.9416 18.2211C19.1557 18.6493 18.7453 19.1225 18.2912 18.9712L12.1699 16.9304C12.0596 16.8937 11.9404 16.8937 11.8301 16.9304L5.70882 18.9712C5.25473 19.1225 4.84432 18.6493 5.05837 18.2211Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .shield:
            return [
                KeylinePathLayer(d: "M5.18251 5.16845C7.83034 4.85425 9.82952 3.53222 11.0242 2.37315C11.537 1.87562 12.463 1.87562 12.9758 2.37315C14.1705 3.53222 16.1697 4.85425 18.8175 5.16845C19.4672 5.24554 20 5.75056 20 6.38285V12.5708C20 14.3452 19.7111 16.1513 18.612 17.5729C17.4097 19.1277 15.5033 20.8703 12.8298 21.8525C12.2945 22.0492 11.7055 22.0492 11.1702 21.8525C8.49668 20.8703 6.59026 19.1277 5.38804 17.5729C4.28885 16.1513 4 14.3452 4 12.5708V6.38285C4 5.75056 4.53284 5.24554 5.18251 5.16845Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .shieldCheck:
            return [
                KeylinePathLayer(d: "M5.0647 4.1754C7.4506 3.8923 9.2514 2.6998 10.3279 1.6554C10.7686 1.2278 11.3816 1 12 1C12.6184 1 13.2314 1.2278 13.6721 1.6554C14.7486 2.6998 16.5495 3.8923 18.9353 4.1754C20.0939 4.3129 21 5.2554 21 6.3829L21 12.5708C21 14.5658 20.6389 16.5862 19.4031 18.1846C18.1083 19.859 16.0537 21.7334 13.1746 22.7912C12.4169 23.0696 11.5831 23.0696 10.8253 22.7911C7.9462 21.7334 5.8916 19.859 4.5969 18.1846C3.3611 16.5862 3 14.5658 3 12.5708L3 6.3829C3 5.2554 3.9062 4.3129 5.0647 4.1754Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M8 12L10.6667 15L16 9", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .showerHead:
            return [
                KeylinePathLayer(d: "M14.9268 6.0609C17.9803 6.4698 20.4082 8.8259 20.9084 11.8658C20.9695 12.2408 21.0001 12.6201 21 13C21 13.5523 20.5523 14 20 14L8 14C7.4477 14 7 13.5523 7 13C6.9993 10.3832 8.4584 7.9845 10.7825 6.7819C11.445 6.4384 12.1584 6.2037 12.8955 6.0868C12.4714 4.2782 10.8582 2.9995 9.0006 2.9995C6.7911 2.9995 5 4.7906 5 7L5 22C5 22.5523 4.5523 23 4 23C3.4477 23 3 22.5523 3 22L3 7C3.0001 3.6861 5.6865 0.9997 9.0004 0.9997C11.9517 0.9997 14.4649 3.146 14.9268 6.0609Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M11 17C11 17.5523 10.5523 18 10 18C9.4477 18 9 17.5523 9 17C9 16.4477 9.4477 16 10 16C10.5523 16 11 16.4477 11 17ZM15 17C15 17.5523 14.5523 18 14 18C13.4477 18 13 17.5523 13 17C13 16.4477 13.4477 16 14 16C14.5523 16 15 16.4477 15 17ZM19 17C19 17.5523 18.5523 18 18 18C17.4477 18 17 17.5523 17 17C17 16.4477 17.4477 16 18 16C18.5523 16 19 16.4477 19 17ZM13 21C13 21.5523 12.5523 22 12 22C11.4477 22 11 21.5523 11 21C11 20.4477 11.4477 20 12 20C12.5523 20 13 20.4477 13 21ZM17 21C17 21.5523 16.5523 22 16 22C15.4477 22 15 21.5523 15 21C15 20.4477 15.4477 20 16 20C16.5523 20 17 20.4477 17 21Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .skull:
            return [
                KeylinePathLayer(d: "M5 18.1414C3.0812 16.2606 2 13.6868 2 11C2 5.4772 6.4772 1 12 1C17.5228 1 22 5.4772 22 11C22 13.6868 20.9188 16.2606 19 18.1414L19 20C19 21.6569 17.6569 23 16 23L8 23C6.3431 23 5 21.6569 5 20L5 18.1414Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M10 22L10 20M14 22L14 20M10.75 16L12 14L13.25 16", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M10 11C10 11.8284 9.3284 12.5 8.5 12.5C7.6716 12.5 7 11.8284 7 11C7 10.1716 7.6716 9.5 8.5 9.5C9.3284 9.5 10 10.1716 10 11ZM17 11C17 11.8284 16.3284 12.5 15.5 12.5C14.6716 12.5 14 11.8284 14 11C14 10.1716 14.6716 9.5 15.5 9.5C16.3284 9.5 17 10.1716 17 11Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: true, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .train:
            return [
                KeylinePathLayer(d: "M7 1L17 1C19.2091 1 21 2.7909 21 5L21 15C21 17.2091 19.2091 19 17 19L7 19C4.7909 19 3 17.2091 3 15L3 5C3 2.7909 4.7909 1 7 1Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M4 9L20 9M4 5L2 5M20 5L22 5M7 18L5 22M17 18L19 22", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
                KeylinePathLayer(d: "M10 13.5C10 14.3284 9.3284 15 8.5 15C7.6716 15 7 14.3284 7 13.5C7 12.6716 7.6716 12 8.5 12C9.3284 12 10 12.6716 10 13.5ZM17 13.5C17 14.3284 16.3284 15 15.5 15C14.6716 15 14 14.3284 14 13.5C14 12.6716 14.6716 12 15.5 12C16.3284 12 17 12.6716 17 13.5Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .trophy:
            return [
                KeylinePathLayer(d: "M6 5H4C2.8954 5 2 5.8954 2 7V9C2 10.1046 2.8954 11 4 11H6M18 5H20C21.1046 5 22 5.8954 22 7V9C22 10.1046 21.1046 11 20 11H18M12 15V19", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 0.4),
                KeylinePathLayer(d: "M15 1C17.2092 1 19 2.79094 19 5V9C19 12.866 15.866 16 12 16C8.13402 16 5 12.866 5 9V5C5 2.79092 6.79092 1 9 1H15Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M9 19H15C16.6569 19 18 20.3432 18 22H6C6 20.3432 7.3432 19 9 19Z", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .users:
            return [
                KeylinePathLayer(d: "M8 13H10C13.866 13 17 16.134 17 20C17 21.1046 16.1046 22 15 22H3C1.89543 22 1 21.1046 1 20C1 16.134 4.13401 13 8 13ZM13 7C13 9.20914 11.2091 11 9 11C6.79086 11 5 9.20914 5 7C5 4.79086 6.79086 3 9 3C11.2091 3 13 4.79086 13 7Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M16 4C17.6569 4 19 5.3431 19 7C19 8.6569 17.6569 10 16 10M18.3333 14.4713C20.554 15.409 22 17.589 22 20C22 20.5523 21.5523 21 21 21", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .bin:
            return [
                KeylinePathLayer(d: "M5 6H19V19C19 21.2091 17.2091 23 15 23H9C6.79086 23 5 21.2091 5 19V6Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M10 2L14 2M4 7L20 7", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .rotateCcw:
            return [
                KeylinePathLayer(d: "M3.2117 10.0593C3.071 10.6966 3 11.3473 3 12C3 16.9706 7.0294 21 12 21C16.9706 21 21 16.9706 21 12C21 7.0294 16.9706 3 12 3C9.5169 3 7.1441 4.0259 5.4432 5.8349M4.2857 3L4.7293 6.105C4.7683 6.3784 5.0216 6.5683 5.295 6.5293L8.4 6.0857", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .route:
            return [
                KeylinePathLayer(d: "M10 18C10 20.2091 8.2091 22 6 22C3.7909 22 2 20.2091 2 18C2 15.7909 3.7909 14 6 14C8.2091 14 10 15.7909 10 18Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M9 18L14 18C16.2091 18 18 16.2091 18 14L18 3M15 6L18 3L21 6", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .eyeOff:
            return [
                KeylinePathLayer(d: "M9.17184 9.17188L9.04 9.31055C8.3951 10.0201 8.00001 10.9648 7.99996 12C8.00008 14.2091 9.79085 16 12 16C13.0353 16 13.9799 15.605 14.6894 14.96L14.8281 14.8281L18.75 18.75C16.8543 20.1721 14.5068 21 12 21C6.73834 21 2.17946 17.353 1.02437 12.2197C0.991875 12.0752 0.991875 11.9248 1.02437 11.7803C1.62911 9.09277 3.16682 6.81265 5.24996 5.25L9.17184 9.17188Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M12 3C17.2616 3 21.8205 6.64698 22.9755 11.7803C23.0081 11.9248 23.0081 12.0752 22.9755 12.2197C22.6999 13.4446 22.2301 14.5859 21.6025 15.6133C21.3146 16.0846 20.6988 16.2332 20.2275 15.9453C19.7566 15.6574 19.608 15.0424 19.8955 14.5713C20.3733 13.789 20.7379 12.9247 20.9697 11.999C19.9409 7.89496 16.2504 5 12 5C11.3454 5.00001 10.7045 5.06841 10.0849 5.19922C9.54457 5.3133 9.01349 4.96809 8.89937 4.42773C8.78531 3.88755 9.1308 3.35751 9.67086 3.24316C10.4253 3.08385 11.2051 3.00001 12 3Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M13.414 13.4141L13.2714 13.543C12.9254 13.8288 12.4835 14 12 14C10.8954 14 10.0001 13.1045 9.99996 12C10 11.5169 10.1704 11.0746 10.456 10.7285L10.5859 10.5859L13.414 13.4141Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M2 2L22 22", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .moreHorizontal:
            return [
                KeylinePathLayer(d: "M7 12C7 13.1045 6.1045 14 5 14C3.8955 14 3 13.1045 3 12C3 10.8955 3.8955 10 5 10C6.1045 10 7 10.8955 7 12ZM14 12C14 13.1045 13.1045 14 12 14C10.8955 14 10 13.1045 10 12C10 10.8955 10.8955 10 12 10C13.1045 10 14 10.8955 14 12ZM21 12C21 13.1045 20.1045 14 19 14C17.8955 14 17 13.1045 17 12C17 10.8955 17.8955 10 19 10C20.1045 10 21 10.8955 21 12Z", fillCurrentColor: true, fillOpacity: 1.0, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
            ]
        case .plus:
            return [
                KeylinePathLayer(d: "M5 12H19M11.995 19.005V5.005", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .circleX:
            return [
                KeylinePathLayer(d: "M23 12C23 18.0751 18.0751 23 12 23C5.92487 23 1 18.0751 1 12C1 5.92487 5.92487 1 12 1C18.0751 1 23 5.92487 23 12Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M9 9L15 15M15 9L9 15", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        case .skipForward:
            return [
                KeylinePathLayer(d: "M4 7.0059C4 4.403702 7.08633 3.035512 9.014539 4.782922L15.343026 10.518015C16.218991 11.311844 16.218991 12.688156 15.343026 13.481985L9.014539 19.217078C7.08633 20.964488 4 19.596298 4 16.9941Z", fillCurrentColor: true, fillOpacity: 0.4, evenOddFill: false, strokeCurrentColor: false, strokeOpacity: 0.0),
                KeylinePathLayer(d: "M19 5L19 19", fillCurrentColor: false, fillOpacity: 0.0, evenOddFill: false, strokeCurrentColor: true, strokeOpacity: 1.0),
            ]
        }
    }
}

import Foundation
import SwiftSoup

enum WeChatArticleHTML {
    private static let properties = Set("""
        display box-sizing width min-width max-width height min-height max-height
        flex flex-flow flex-direction flex-wrap flex-grow flex-shrink flex-basis align-items
        align-self justify-content gap row-gap column-gap float clear
        text-align text-indent text-decoration text-decoration-color text-transform
        font-size font-weight font-style line-height letter-spacing word-spacing
        white-space word-break overflow-wrap vertical-align list-style-type
        color background-color border border-width border-color border-style border-radius
        border-left border-right border-top border-bottom border-collapse border-spacing
        border-left-color border-right-color border-top-color border-bottom-color
        border-left-style border-right-style border-top-style border-bottom-style
        border-left-width border-right-width border-top-width border-bottom-width
        border-top-left-radius border-top-right-radius border-bottom-left-radius border-bottom-right-radius
        margin margin-left margin-right margin-top margin-bottom padding padding-left
        padding-right padding-top padding-bottom transform transform-origin
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    // Only literal CSS tokens and layout/color functions are emitted. In particular
    // a declaration cannot refer to external resources, CSS variables or page styles.
    private static func style(_ raw: String, isRoot: Bool) -> String {
        raw.split(separator: ";").compactMap { declaration -> String? in
            let parts = declaration.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            var name = parts[0].trimmed.lowercased()
            var value = parts[1].trimmed
            if value.lowercased().hasSuffix("!important") {
                value = String(value.dropLast(10)).trimmed
            }
            if name == "background" { name = "background-color" }
            if isRoot && name == "display" && value.lowercased() == "none" { return nil }
            guard properties.contains(name), !value.isEmpty,
                  !value.jsTest(#"[^a-zA-Z0-9#.,%()+ /\-]"#),
                  !value.contains("/*"),
                  !value.jsTest(#"\b(?!(?:rgba?|hsla?|calc|min|max|clamp|translate[xy]?|scale[xy]?|rotate)\()[a-z][\w-]*\("#, "i")
            else { return nil }
            return "\(name):\(value)"
        }.joined(separator: ";")
    }

    static func clean(_ body: Element, baseURL: URL) throws -> String {
        for element in try body.select("[style]") {
            let safe = style(try element.attr("style"), isRoot: element === body)
            if safe.isEmpty { try element.removeAttr("style") }
            else { try element.attr("style", safe) }
        }
        let allowed = try Whitelist.relaxed()
            .addTags("article", "section", "figure", "figcaption", "hr", "del", "s", "mark",
                     "svg", "g", "path", "circle", "ellipse", "line", "rect", "polyline", "polygon")
            .addAttributes(":all", "style")
            .addAttributes("svg", "viewbox", "width", "height", "preserveaspectratio")
            .addAttributes("path", "d").addAttributes("polygon", "points").addAttributes("polyline", "points")
            .addAttributes("circle", "cx", "cy", "r").addAttributes("ellipse", "cx", "cy", "rx", "ry")
            .addAttributes("line", "x1", "x2", "y1", "y2")
            .addAttributes("rect", "x", "y", "width", "height", "rx", "ry")
        for shape in ["svg", "g", "path", "circle", "ellipse", "line", "rect", "polyline", "polygon"] {
            try allowed.addAttributes(shape, "fill", "stroke", "stroke-width", "fill-rule", "transform")
        }
        for shape in try body.select("svg, svg *") {
            for paint in ["fill", "stroke"] where shape.hasAttr(paint) {
                if try !shape.attr(paint).jsTest(#"^(?:#[a-f0-9]{3,8}|[a-z]+|rgba?\([0-9., %]+\))$"#, "i") {
                    try shape.removeAttr(paint)
                }
            }
        }
        let inner = try SwiftSoup.clean(body.outerHtml(), baseURL.absoluteString, allowed,
                                        body.ownerDocument()?.outputSettings() ?? OutputSettings()) ?? ""
        return "<article data-webreadify=\"wechat\">\(inner)</article>"
    }
}

private extension Substring {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

//
//  HackerNewsHTML.swift
//  HackerNews
//
//  Created by Stefan Bayne on 12/6/26.
//

import Foundation

enum HackerNewsHTML {
    private static let tokens = try! NSRegularExpression(
        pattern: #"<!--[\s\S]*?-->|</?\s*[a-zA-Z](?:"[^"]*"|'[^']*'|[^'">])*>|&(?:#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]+);"#
    )
    private static let tagName = try! NSRegularExpression(pattern: #"^</?\s*([a-zA-Z0-9]+)\b"#)
    private static let href = try! NSRegularExpression(
        pattern: #"\s+href\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))"#,
        options: .caseInsensitive
    )
    private static let entities = try! NSRegularExpression(pattern: #"&(?:#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]+);"#)
    private static let baseURL = URL(string: "https://news.ycombinator.com/")!

    static func plainText(_ html: String) -> String {
        String(attributedText(html).characters)
    }

    static func attributedText(_ html: String) -> AttributedString {
        var output = AttributedString()
        var emphasis = InlinePresentationIntent()
        var link: URL?
        var hiddenTag: String?
        var index = html.startIndex

        func append(_ text: String) {
            guard !text.isEmpty, hiddenTag == nil else { return }
            var run = AttributedString(text)
            if !emphasis.isEmpty { run[AttributeScopes.FoundationAttributes.InlinePresentationIntentAttribute.self] = emphasis }
            run[AttributeScopes.FoundationAttributes.LinkAttribute.self] = link
            output += run
        }

        func appendBreak(_ text: String) {
            guard !output.characters.isEmpty, output.characters.last != "\n" else { return }
            append(text)
        }

        for match in tokens.matches(in: html, range: NSRange(html.startIndex..., in: html)) {
            guard let range = Range(match.range, in: html) else { continue }
            append(String(html[index..<range.lowerBound]))
            index = range.upperBound
            let token = String(html[range])
            if token.hasPrefix("&") {
                append(decodeEntity(token))
                continue
            }
            guard let name = firstCapture(tagName, in: token)?.lowercased() else { continue }
            let closing = token.hasPrefix("</")
            if let hiddenTagName = hiddenTag {
                if closing, name == hiddenTagName { hiddenTag = nil }
                continue
            }
            switch name {
            case "script", "style", "iframe", "svg", "object", "template":
                if !closing, !token.hasSuffix("/>") { hiddenTag = name }
            case "a":
                link = closing ? nil : firstCapture(href, in: token).flatMap(safeURL)
            case "p", "div", "blockquote", "ul", "ol":
                appendBreak("\n\n")
            case "br":
                append("\n")
            case "li":
                if closing { appendBreak("\n") } else { append("• ") }
            case "pre":
                if closing {
                    emphasis.remove(.code)
                    appendBreak("\n\n")
                } else {
                    appendBreak("\n\n")
                    emphasis.insert(.code)
                }
            case "code", "tt":
                if closing { emphasis.remove(.code) } else { emphasis.insert(.code) }
            case "b", "strong":
                if closing { emphasis.remove(.stronglyEmphasized) } else { emphasis.insert(.stronglyEmphasized) }
            case "i", "em":
                if closing { emphasis.remove(.emphasized) } else { emphasis.insert(.emphasized) }
            default:
                continue
            }
        }
        append(String(html[index...]))

        let characters = output.characters
        guard let start = characters.firstIndex(where: { !$0.isWhitespace }),
              let end = characters.lastIndex(where: { !$0.isWhitespace }) else { return AttributedString() }
        return AttributedString(output[start..<characters.index(after: end)])
    }

    private static func firstCapture(_ pattern: NSRegularExpression, in text: String) -> String? {
        guard let result = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        for index in 1..<result.numberOfRanges {
            if let range = Range(result.range(at: index), in: text) { return String(text[range]) }
        }
        return nil
    }

    private static func safeURL(_ value: String) -> URL? {
        var decoded = value
        for match in entities.matches(in: value, range: NSRange(value.startIndex..., in: value)).reversed() {
            guard let range = Range(match.range, in: decoded) else { continue }
            decoded.replaceSubrange(range, with: decodeEntity(String(decoded[range])))
        }
        let trimmed = decoded.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed, relativeTo: baseURL)?.absoluteURL,
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url
    }

    private static func decodeEntity(_ token: String) -> String {
        let value = token.dropFirst().dropLast()
        if value.hasPrefix("#") {
            let digits = value.dropFirst()
            let hexadecimal = digits.first == "x" || digits.first == "X"
            if let number = UInt32(hexadecimal ? digits.dropFirst() : digits, radix: hexadecimal ? 16 : 10),
               let scalar = Unicode.Scalar(number) {
                return String(scalar)
            }
        }
        switch value {
        case "amp", "AMP": return "&"
        case "lt", "LT": return "<"
        case "gt", "GT": return ">"
        case "quot", "QUOT": return "\""
        case "apos": return "'"
        case "nbsp": return "\u{00A0}"
        case "ndash": return "–"
        case "mdash": return "—"
        case "hellip": return "…"
        case "lsquo": return "‘"
        case "rsquo": return "’"
        case "ldquo": return "“"
        case "rdquo": return "”"
        case "copy": return "©"
        default: return token
        }
    }
}

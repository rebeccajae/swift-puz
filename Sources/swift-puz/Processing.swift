// SPDX-License-Identifier: Apache-2.0

import Foundation

struct TextProcessor {
    let encoding: String.Encoding
    let legacyMode: Bool

    func process(_ text: String) -> String {
        var result = fixUnicode(text)
        if legacyMode {
            result = convertEmoji(result)
        }
        return normalizeToEncoding(result)
    }

    private func fixUnicode(_ text: String) -> String {
        var result = text

        let replacements: [(String, String)] = [
            ("&#39;", "'"), ("&quot;", "\""), ("&amp;", "&"), ("&lt;", "<"),
            ("&gt;", ">"),
            ("\u{201C}", "\""), ("\u{201D}", "\""), ("\u{2018}", "'"),
            ("\u{2019}", "'"),
            ("\u{2033}", "\""), ("\u{2032}", "'"),
            ("\u{2014}", "--"), ("\u{2013}", "-"),
            ("\u{2026}", "..."),
        ]

        for (from, to) in replacements {
            result = result.replacingOccurrences(of: from, with: to)
        }

        result = result.replacingOccurrences(
            of: "<[^>]+>",
            with: "",
            options: .regularExpression
        )

        return result
    }

    private func convertEmoji(_ text: String) -> String {
        var result = ""

        for scalar in text.unicodeScalars {
            if (0x1F300...0x1FAFF).contains(scalar.value)
                || (0x2600...0x27BF).contains(scalar.value)
            {
                if let name = scalar.properties.name {
                    let cleanName = name.lowercased().replacingOccurrences(
                        of: "_",
                        with: " "
                    )
                    result += "[\(cleanName)]"
                } else {
                    result += String(format: "[U+%04X]", scalar.value)
                }
            } else {
                result.append(String(scalar))
            }
        }

        return result
    }

    private func normalizeToEncoding(_ text: String) -> String {
        var result = ""

        for char in text {
            let charString = String(char)
            if charString.data(using: encoding, allowLossyConversion: false)
                != nil
            {
                result.append(char)
            } else {
                result.append(
                    charString.folding(
                        options: .diacriticInsensitive,
                        locale: .current
                    )
                )
            }
        }

        return result
    }
}

struct JSONParser {
    func parse(_ data: Any) throws -> Crossword {
        guard let dataArray = data as? [Any], dataArray.count >= 4,
            let width = dataArray[0] as? Int,
            let height = dataArray[1] as? Int,
            let grid = dataArray[2] as? [[Any]],
            let cluesData = dataArray[3] as? [[Any]]
        else {
            throw PuzError.invalidFormat("Invalid JSON structure")
        }

        let parsedGrid = parseGrid(grid)
        let (across, down) = parseClues(cluesData)

        return Crossword(
            width: width,
            height: height,
            grid: parsedGrid,
            acrossClues: across,
            downClues: down
        )
    }

    private func parseGrid(_ grid: [[Any]]) -> [[String]] {
        grid.map { row in
            row.map { cell in
                if let num = cell as? Int, num == 0 {
                    return Config.blackSquare
                }
                if let str = cell as? String { return str }
                return Config.blackSquare
            }
        }
    }

    private func parseClues(_ cluesData: [[Any]]) -> (
        [Crossword.NumberedClue], [Crossword.NumberedClue]
    ) {
        var across: [Crossword.NumberedClue] = []
        var down: [Crossword.NumberedClue] = []

        for clueData in cluesData {
            guard clueData.count >= 3,
                let text = clueData[0] as? String,
                let direction = clueData[1] as? Int,
                let number = clueData[2] as? Int
            else { continue }

            let clue = Crossword.NumberedClue(number: number, text: text)
            if direction == 0 {
                across.append(clue)
            } else {
                down.append(clue)
            }
        }

        return (across, down)
    }
}

struct MetadataExtractor {
    func extract(from filename: String) -> PuzzleMetadata {
        let basename = (filename as NSString).lastPathComponent

        if let dateStr = extractDate(from: basename) {
            let year = String(dateStr.prefix(4))
            return PuzzleMetadata(
                title: "Crossword Puzzle - \(dateStr)",
                author: "",
                copyright: year,
                notes: "",
                version: "1.3"
            )
        }

        return PuzzleMetadata(
            title: "Crossword Puzzle",
            author: "",
            copyright: "",
            notes: "",
            version: "1.3"
        )
    }

    private func extractDate(from string: String) -> String? {
        let pattern = #"(\d{4}-\d{2}-\d{2})"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(
                in: string,
                range: NSRange(string.startIndex..., in: string)
            ),
            let range = Range(match.range, in: string)
        else {
            return nil
        }
        return String(string[range])
    }
}

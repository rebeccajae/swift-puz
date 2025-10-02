// SPDX-License-Identifier: Apache-2.0

import Foundation

enum Config {
    static let maskString = "ICHEATED"
    static let blackSquare = "."
    static let blankSquare = "-"
    static let encoding: String.Encoding = .isoLatin1
}

enum PuzError: Error {
    case invalidFormat(String)
    case encodingError
    case fileNotFound(String)
}

struct Crossword {
    let width: Int
    let height: Int
    let grid: [[String]]
    let acrossClues: [NumberedClue]
    let downClues: [NumberedClue]

    struct NumberedClue {
        let number: Int
        let text: String
    }

    var solution: String {
        grid.flatMap { $0 }.joined()
    }

    var fill: String {
        solution.map {
            String($0) == Config.blackSquare
                ? Config.blackSquare : Config.blankSquare
        }.joined()
    }
}

struct PuzzleMetadata {
    let title: String
    let author: String
    let copyright: String
    let notes: String
    let version: String

    static var empty: PuzzleMetadata {
        PuzzleMetadata(
            title: "",
            author: "",
            copyright: "",
            notes: "",
            version: "1.3"
        )
    }
}

struct ClueEntry {
    let number: Int
    let clueIndex: Int
    let direction: Direction

    enum Direction {
        case across, down
    }
}

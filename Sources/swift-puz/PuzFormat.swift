// SPDX-License-Identifier: Apache-2.0

import Foundation

struct ChecksumCalculator {
    static func data(_ data: Data, initial: UInt16 = 0) -> UInt16 {
        var cksum = initial

        for byte in data {
            let lowbit = cksum & 0x0001
            cksum = cksum >> 1
            if lowbit != 0 {
                cksum = cksum | 0x8000
            }
            cksum =
                cksum.addingReportingOverflow(UInt16(byte)).partialValue
                & 0xffff
        }

        return cksum
    }

    static func header(
        width: UInt8,
        height: UInt8,
        numClues: UInt16,
        puzzleType: UInt16,
        solutionState: UInt16,
        initial: UInt16 = 0
    ) -> UInt16 {
        var data = Data()
        data.append(width)
        data.append(height)
        data.append(
            contentsOf: withUnsafeBytes(of: numClues.littleEndian) { Data($0) }
        )
        data.append(
            contentsOf: withUnsafeBytes(of: puzzleType.littleEndian) {
                Data($0)
            }
        )
        data.append(
            contentsOf: withUnsafeBytes(of: solutionState.littleEndian) {
                Data($0)
            }
        )

        return self.data(data, initial: initial)
    }

    static func text(
        metadata: PuzzleMetadata,
        clues: [String],
        encoding: String.Encoding,
        initial: UInt16 = 0
    ) -> UInt16 {
        var cksum = initial

        func addString(_ string: String?) {
            guard let string = string, !string.isEmpty,
                let data = (string + "\0").data(
                    using: encoding,
                    allowLossyConversion: true
                )
            else { return }
            cksum = self.data(data, initial: cksum)
        }

        addString(metadata.title)
        addString(metadata.author)
        addString(metadata.copyright)

        for clue in clues where !clue.isEmpty {
            if let data = clue.data(using: encoding, allowLossyConversion: true)
            {
                cksum = self.data(data, initial: cksum)
            }
        }

        let versionParts = metadata.version.split(separator: ".").compactMap {
            Int($0)
        }
        if versionParts.count >= 2
            && (versionParts[0] > 1
                || (versionParts[0] == 1 && versionParts[1] >= 3))
        {
            addString(metadata.notes)
        }

        return cksum
    }

    static func magic(
        header: UInt16,
        solution: UInt16,
        fill: UInt16,
        text: UInt16
    ) -> UInt64 {
        let cksums = [header, solution, fill, text]
        var result: UInt64 = 0

        for i in 0..<4 {
            let cksum = cksums[i]
            let maskChar = Config.maskString[
                Config.maskString.index(
                    Config.maskString.startIndex,
                    offsetBy: i
                )
            ]
            let maskChar2 = Config.maskString[
                Config.maskString.index(
                    Config.maskString.startIndex,
                    offsetBy: i + 4
                )
            ]

            result |=
                UInt64(maskChar.asciiValue! ^ UInt8(cksum & 0x00ff)) << (i * 8)
            result |=
                UInt64(maskChar2.asciiValue! ^ UInt8(cksum >> 8))
                << ((i + 4) * 8)
        }

        return result
    }
}

struct GridAnalyzer {
    let grid: String
    let width: Int
    let height: Int

    init(fill: String, width: Int, height: Int) {
        self.grid = fill
        self.width = width
        self.height = height
    }

    func numbering() -> (across: [ClueEntry], down: [ClueEntry]) {
        var acrossEntries: [ClueEntry] = []
        var downEntries: [ClueEntry] = []
        var clueIndex = 0
        var number = 1

        for i in 0..<grid.count {
            guard !isBlackSquare(i) else { continue }

            var addedNumber = false

            if isAcrossStart(i) && length(from: i, direction: .horizontal) > 1 {
                acrossEntries.append(
                    ClueEntry(
                        number: number,
                        clueIndex: clueIndex,
                        direction: .across
                    )
                )
                clueIndex += 1
                addedNumber = true
            }

            if isDownStart(i) && length(from: i, direction: .vertical) > 1 {
                downEntries.append(
                    ClueEntry(
                        number: number,
                        clueIndex: clueIndex,
                        direction: .down
                    )
                )
                clueIndex += 1
                addedNumber = true
            }

            if addedNumber {
                number += 1
            }
        }

        return (across: acrossEntries, down: downEntries)
    }

    private func isBlackSquare(_ index: Int) -> Bool {
        grid[grid.index(grid.startIndex, offsetBy: index)] == "."
    }

    private func col(_ index: Int) -> Int { index % width }
    private func row(_ index: Int) -> Int { index / width }

    private func isAcrossStart(_ index: Int) -> Bool {
        col(index) == 0 || isBlackSquare(index - 1)
    }

    private func isDownStart(_ index: Int) -> Bool {
        row(index) == 0 || isBlackSquare(index - width)
    }

    private enum Direction {
        case horizontal, vertical
    }

    private func length(from index: Int, direction: Direction) -> Int {
        let increment = direction == .horizontal ? 1 : width
        let limit =
            direction == .horizontal ? width - col(index) : height - row(index)

        for count in 0..<limit {
            if isBlackSquare(index + count * increment) {
                return count
            }
        }
        return limit
    }
}

struct BinaryWriter {
    private var data = Data()
    private let encoding: String.Encoding

    init(encoding: String.Encoding = Config.encoding) {
        self.encoding = encoding
    }

    mutating func write(_ value: UInt8) {
        data.append(value)
    }

    mutating func write(_ value: UInt16) {
        var littleEndian = value.littleEndian
        data.append(contentsOf: withUnsafeBytes(of: &littleEndian) { Data($0) })
    }

    mutating func write(_ value: UInt64) {
        var littleEndian = value.littleEndian
        data.append(contentsOf: withUnsafeBytes(of: &littleEndian) { Data($0) })
    }

    mutating func write(_ bytes: Data) {
        data.append(bytes)
    }

    mutating func writeString(_ string: String) {
        if let encoded = string.data(
            using: encoding,
            allowLossyConversion: true
        ) {
            data.append(encoded)
        }
        data.append(0)
    }

    func build() -> Data {
        data
    }
}

struct PuzEncoder {
    private let crossword: Crossword
    private let metadata: PuzzleMetadata
    private let encoding: String.Encoding

    init(
        crossword: Crossword,
        metadata: PuzzleMetadata,
        encoding: String.Encoding = Config.encoding
    ) {
        self.crossword = crossword
        self.metadata = metadata
        self.encoding = encoding
    }

    func encode() throws -> Data {
        let orderedClues = buildOrderedClues()
        let checksums = calculateChecksums(clues: orderedClues)
        return buildBinaryData(clues: orderedClues, checksums: checksums)
    }

    private func buildOrderedClues() -> [String] {
        let analyzer = GridAnalyzer(
            fill: crossword.fill,
            width: crossword.width,
            height: crossword.height
        )
        let (acrossEntries, downEntries) = analyzer.numbering()

        let acrossLookup = Dictionary(
            crossword.acrossClues.map { ($0.number, $0.text) }
        ) { first, _ in first }
        let downLookup = Dictionary(
            crossword.downClues.map { ($0.number, $0.text) }
        ) { first, _ in first }

        let totalClues = acrossEntries.count + downEntries.count
        var clues = Array(repeating: "", count: totalClues)

        for entry in acrossEntries {
            if let text = acrossLookup[entry.number] {
                clues[entry.clueIndex] = text
            }
        }

        for entry in downEntries {
            if let text = downLookup[entry.number] {
                clues[entry.clueIndex] = text
            }
        }

        return clues
    }

    private struct Checksums {
        let global: UInt16
        let header: UInt16
        let magic: UInt64
    }

    private func calculateChecksums(clues: [String]) -> Checksums {
        guard
            let solutionData = crossword.solution.data(
                using: encoding,
                allowLossyConversion: true
            ),
            let fillData = crossword.fill.data(
                using: encoding,
                allowLossyConversion: true
            )
        else {
            fatalError("Failed to encode grid data")
        }

        let header = ChecksumCalculator.header(
            width: UInt8(crossword.width),
            height: UInt8(crossword.height),
            numClues: UInt16(clues.count),
            puzzleType: 0x0001,
            solutionState: 0x0000
        )

        let solution = ChecksumCalculator.data(solutionData)
        let fill = ChecksumCalculator.data(fillData)
        let text = ChecksumCalculator.text(
            metadata: metadata,
            clues: clues,
            encoding: encoding
        )

        var global = header
        global = ChecksumCalculator.data(solutionData, initial: global)
        global = ChecksumCalculator.data(fillData, initial: global)
        global = ChecksumCalculator.text(
            metadata: metadata,
            clues: clues,
            encoding: encoding,
            initial: global
        )

        let magic = ChecksumCalculator.magic(
            header: header,
            solution: solution,
            fill: fill,
            text: text
        )

        return Checksums(global: global, header: header, magic: magic)
    }

    private func buildBinaryData(clues: [String], checksums: Checksums) -> Data
    {
        var writer = BinaryWriter(encoding: encoding)

        writer.write(checksums.global)
        writer.write("ACROSS&DOWN".data(using: .ascii)!)
        writer.write(0 as UInt8)
        writer.write(checksums.header)
        writer.write(checksums.magic)

        let versionBytes = (metadata.version + "\0\0\0\0").data(using: .ascii)!
            .prefix(4)
        writer.write(versionBytes)

        writer.write(Data(count: 2))
        writer.write(0 as UInt16)
        writer.write(Data(count: 12))

        writer.write(UInt8(crossword.width))
        writer.write(UInt8(crossword.height))
        writer.write(UInt16(clues.count))
        writer.write(0x0001 as UInt16)
        writer.write(0x0000 as UInt16)

        writer.write(
            crossword.solution.data(
                using: encoding,
                allowLossyConversion: true
            )!
        )
        writer.write(
            crossword.fill.data(using: encoding, allowLossyConversion: true)!
        )

        writer.writeString(metadata.title)
        writer.writeString(metadata.author)
        writer.writeString(metadata.copyright)

        for clue in clues {
            writer.writeString(clue)
        }

        writer.writeString(metadata.notes)

        return writer.build()
    }
}

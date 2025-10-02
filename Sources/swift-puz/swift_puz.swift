import Foundation

struct Converter {
    let inputPath: String
    let outputPath: String
    let legacyMode: Bool

    func convert() throws {
        print("Reading \(inputPath)...")
        guard FileManager.default.fileExists(atPath: inputPath) else {
            throw PuzError.fileNotFound(inputPath)
        }

        let jsonData = try Data(contentsOf: URL(fileURLWithPath: inputPath))
        let jsonObject = try JSONSerialization.jsonObject(with: jsonData)

        print("Parsing crossword...")
        var crossword = try JSONParser().parse(jsonObject)
        print("  Grid: \(crossword.width)×\(crossword.height)")
        print(
            "  Across: \(crossword.acrossClues.count), Down: \(crossword.downClues.count)"
        )

        if legacyMode {
            print("  Legacy mode: ON")
        }

        let processor = TextProcessor(
            encoding: Config.encoding,
            legacyMode: legacyMode
        )
        crossword = processClues(crossword, with: processor)

        let metadata = MetadataExtractor().extract(from: inputPath)

        print("\nCreating \(outputPath)...")
        let encoder = PuzEncoder(crossword: crossword, metadata: metadata)
        let puzData = try encoder.encode()

        try puzData.write(to: URL(fileURLWithPath: outputPath))

        print("  ✓ Created successfully")
        print("  Dimensions: \(crossword.width)×\(crossword.height)")
        print(
            "  Total clues: \(crossword.acrossClues.count + crossword.downClues.count)"
        )
    }

    private func processClues(
        _ crossword: Crossword,
        with processor: TextProcessor
    ) -> Crossword {
        let across = crossword.acrossClues.map {
            Crossword.NumberedClue(
                number: $0.number,
                text: processor.process($0.text)
            )
        }
        let down = crossword.downClues.map {
            Crossword.NumberedClue(
                number: $0.number,
                text: processor.process($0.text)
            )
        }
        return Crossword(
            width: crossword.width,
            height: crossword.height,
            grid: crossword.grid,
            acrossClues: across,
            downClues: down
        )
    }
}

// SPDX-License-Identifier: Apache-2.0

@main
struct JsonToPuz {
    static func main() {
        let args = CommandLine.arguments
        var inputFile = ""
        var outputFile = ""
        let legacyMode = true

        var i = 1
        while i < args.count {
            let arg = args[i]

            switch arg {
            case let opt where opt.hasPrefix("--"):
                print("Unknown option: \(opt)")
                printUsage()
                exit(1)
            default:
                if args[i - 1] != args[0] && !args[i - 1].hasPrefix("--") {
                    outputFile = arg
                } else {
                    inputFile = arg
                }
            }

            i += 1
        }

        if inputFile.isEmpty {
            print("No input specified.")
            printUsage()
            exit(1)
        }

        if outputFile.isEmpty {
            outputFile = inputFile.replacingOccurrences(
                of: ".json",
                with: ".puz"
            )
        }

        do {
            let converter = Converter(
                inputPath: inputFile,
                outputPath: outputFile,
                legacyMode: legacyMode
            )
            try converter.convert()
            print("\nDone!")
        } catch {
            print("Error: \(error)")
            exit(1)
        }
    }

    static func printUsage() {
        print(
            """
            Usage: json2puz [input_file.json] [output_file.puz]

            Examples:
              json2puz
              json2puz custom.json
              json2puz custom.json output.puz
            """
        )
    }
}

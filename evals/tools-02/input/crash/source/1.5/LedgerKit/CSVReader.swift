import Foundation

public struct CSVRow {
    public let number: Int
    public let fields: [String]

    public subscript(_ column: Int) -> String {
        column < fields.count ? fields[column] : ""
    }
}

public struct CSVReader {
    public let separator: Character

    public init(separator: Character = ",") {
        self.separator = separator
    }

    public func rows(in text: String, skippingHeader: Bool = true) -> [CSVRow] {
        var result: [CSVRow] = []
        var number = 0
        for line in text.split(whereSeparator: \.isNewline) {
            number += 1
            if skippingHeader && number == 1 { continue }
            result.append(CSVRow(number: number, fields: fields(of: String(line))))
        }
        return result
    }

    private func fields(of line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var quoted = false
        for character in line {
            if character == "\"" {
                quoted.toggle()
            } else if character == separator && !quoted {
                fields.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        fields.append(current)
        return fields
    }
}

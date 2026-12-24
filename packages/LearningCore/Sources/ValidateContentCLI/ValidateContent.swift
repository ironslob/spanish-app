import Foundation
import LearningCore

// validate-content --content <dir> [--profile prototype|release]
// Reads <dir>/vocabulary/{manifest,entries}.json, <dir>/history/known-ids.json and
// <dir>/review/review-log.json. Exits 0 when valid, 1 when invalid, 2 on usage or I/O errors.

@main
struct ValidateContent {
    static func fail(_ message: String, code: Int32 = 2) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(code)
    }

    static func main() {
        var contentDirectory = "content"
        var profile: ValidationProfile?
        var arguments = CommandLine.arguments.dropFirst()
        while let argument = arguments.popFirst() {
            switch argument {
            case "--content":
                guard let value = arguments.popFirst() else { fail("--content needs a directory") }
                contentDirectory = value
            case "--profile":
                guard let value = arguments.popFirst(), let parsed = ValidationProfile(rawValue: value) else {
                    fail("--profile must be prototype or release")
                }
                profile = parsed
            case "--help", "-h":
                print("usage: validate-content --content <dir> [--profile prototype|release]")
                exit(0)
            default:
                fail("unknown argument \(argument)")
            }
        }

        func read(_ relativePath: String, required: Bool = true) -> Data? {
            let url = URL(fileURLWithPath: contentDirectory).appendingPathComponent(relativePath)
            if let data = try? Data(contentsOf: url) { return data }
            if required { fail("cannot read \(url.path)") }
            return nil
        }

        let decoder = JSONDecoder()
        guard let manifestData = read("vocabulary/manifest.json"),
            let entriesData = read("vocabulary/entries.json")
        else { fail("missing content files") }

        let manifest: VocabularyManifest
        let entries: [VocabularyEntry]
        do {
            manifest = try decoder.decode(VocabularyManifest.self, from: manifestData)
            entries = try decoder.decode([VocabularyEntry].self, from: entriesData)
        } catch {
            fail("content files are not valid JSON for the schema: \(error)", code: 1)
        }

        var knownIDs: Set<String>?
        if let data = read("history/known-ids.json", required: false) {
            do { knownIDs = Set(try decoder.decode([String].self, from: data)) } catch {
                fail("known-ids.json is invalid: \(error)", code: 1)
            }
        }
        var reviews: [ReviewRecord]?
        if let data = read("review/review-log.json", required: false) {
            do { reviews = try decoder.decode([ReviewRecord].self, from: data) } catch {
                fail("review-log.json is invalid: \(error)", code: 1)
            }
        }

        let report = ContentValidator.validate(
            entries: entries,
            manifest: manifest,
            knownIDs: knownIDs,
            reviews: reviews,
            profile: profile
        )
        for issue in report.issues { print(issue) }

        let counts = (LearningRules.minBand...LearningRules.maxBand)
            .map {
                let total = report.activeCountByBand[$0] ?? 0
                let words = report.activeWordCountByBand[$0] ?? 0
                return "band \($0): \(total) active (\(words) verbs and nouns)"
            }
            .joined(separator: ", ")
        let approved = (reviews ?? []).filter { $0.status == .approved }.count
        print("entries: \(entries.count) (active \(counts)); reviews approved: \(approved)/\(entries.count)")
        print("profile: \(profile?.rawValue ?? "structural")")
        if report.isValid {
            print("PASS: content is valid")
            exit(0)
        }
        print("FAIL: \(report.errors.count) error(s)")
        exit(1)
    }
}

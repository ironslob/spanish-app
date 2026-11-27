import Foundation
import Testing

@testable import LearningCore

/// Phrase class rules (ADR 0013) and the chunk rule (ADR 0014). One rule per test.
@Suite("Phrase class")
struct PhraseClassTests {
    private func validate(
        mutating change: (inout [VocabularyEntry]) -> Void,
        manifest: ((inout VocabularyManifest) -> Void)? = nil,
        profile: ValidationProfile? = nil
    ) -> ContentValidationReport {
        var entries = makeCatalog().activeEntries
        var manifestValue = makeCatalog().manifest
        change(&entries)
        manifest?(&manifestValue)
        if manifest == nil { manifestValue.entryCount = entries.count }
        return ContentValidator.validate(entries: entries, manifest: manifestValue, profile: profile)
    }

    private func hasError(_ report: ContentValidationReport, _ text: String) -> Bool {
        report.errors.contains { $0.message.contains(text) }
    }

    @Test("Phrase is an allowed part of speech; adjectives are still rejected")
    func allowedSet() {
        #expect(ContentValidator.allowedPartsOfSpeech == ["verb", "noun", "phrase"])
        let phrase = validate { entries in
            entries[10].id = "ph-0001"
            entries[10].partOfSpeech = "phrase"
            entries[10].displaySpanish = "Hola, buenos días."
        }
        #expect(phrase.isValid, "\(phrase.errors)")
        let adjective = validate { $0[10].partOfSpeech = "adjective" }
        #expect(hasError(adjective, "not allowed"))
    }

    @Test("Phrase IDs use the ph- prefix, and only phrases may use it")
    func idPrefix() {
        let missing = validate { entries in
            entries[10].partOfSpeech = "phrase"
            entries[10].displaySpanish = "Hola."
        }
        #expect(hasError(missing, "must start with 'ph-'"))
        let stolen = validate { entries in entries[10].id = "ph-0009" }
        #expect(hasError(stolen, "Only phrases may use the 'ph-' ID prefix"))
    }

    @Test("Phrase text is unique after normalisation: case, punctuation and spacing are ignored")
    func normalisedDuplicates() {
        let report = validate { entries in
            entries[10].id = "ph-0001"
            entries[10].partOfSpeech = "phrase"
            entries[10].displaySpanish = "¿Cuánto cuesta?"
            entries[11].id = "ph-0002"
            entries[11].partOfSpeech = "phrase"
            entries[11].displaySpanish = "cuánto  cuesta"
        }
        #expect(hasError(report, "Phrase text repeats another phrase"))
        let distinct = validate { entries in
            entries[10].id = "ph-0001"
            entries[10].partOfSpeech = "phrase"
            entries[10].displaySpanish = "¿Cuánto cuesta?"
            entries[11].id = "ph-0002"
            entries[11].partOfSpeech = "phrase"
            entries[11].displaySpanish = "¿Cuánto cuesta el billete?"
        }
        #expect(distinct.isValid, "\(distinct.errors)")
    }

    @Test("The lemma rule does not apply to phrases: a shared lemma needs no frontContext")
    func lemmaRuleSkipsPhrases() {
        let report = validate { entries in
            for index in 10..<12 {
                entries[index].id = "ph-\(String(format: "%04d", index + 1))"
                entries[index].partOfSpeech = "phrase"
                entries[index].lemma = "tener"
                entries[index].displaySpanish = "Tengo una reserva \(index)."
            }
        }
        #expect(report.isValid, "\(report.errors)")
    }

    @Test("Calibration cards must be verbs or nouns")
    func calibrationExcludesPhrases() {
        let report = validate(
            mutating: { entries in
                if let index = entries.firstIndex(where: { $0.id == "e1-01" }) {
                    entries[index].id = "ph-0001"
                    entries[index].partOfSpeech = "phrase"
                    entries[index].displaySpanish = "Hola."
                }
            },
            manifest: { manifest in
                manifest.calibrationIDsByBand["1"] = ["ph-0001", "e1-02", "e1-03", "e1-04"]
            })
        #expect(hasError(report, "is a phrase; calibration cards are verbs and nouns"))
    }

    /// Band 1 of a 200-per-band catalogue with `phrases` of its entries turned into phrases.
    private func withPhrases(_ phrases: Int) -> ContentValidationReport {
        let catalog = makeCatalog(perBand: 200)
        var entries = catalog.activeEntries
        for index in entries.indices where entries[index].band == 1 {
            let number = entries[index].usefulnessRank
            guard number <= phrases else { continue }
            entries[index].id = "ph-\(String(format: "%04d", number))"
            entries[index].partOfSpeech = "phrase"
            entries[index].displaySpanish = "Frase número \(number)."
        }
        return ContentValidator.validate(
            entries: entries, manifest: catalog.manifest, profile: .release)
    }

    @Test("Mix limit: phrases may be at most one third of a band (66 of 200 passes, 67 fails)")
    func mixLimit() {
        #expect(!hasError(withPhrases(66), "phrases may be at most one third"))
        #expect(hasError(withPhrases(67), "phrases may be at most one third"))
    }

    @Test("Verb-and-noun-only content still validates under the prototype profile")
    func verbsAndNounsOnly() {
        let report = validate(mutating: { _ in }, profile: .prototype)
        #expect(report.isValid, "\(report.errors)")
    }
}

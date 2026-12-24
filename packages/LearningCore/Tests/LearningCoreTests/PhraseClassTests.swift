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

    /// 200 verbs and nouns per band, plus `phrases` additional phrase entries in band 1 (ADR 0013).
    private func withPhrases(_ phrases: Int) -> ContentValidationReport {
        let catalog = makeCatalog(perBand: 200)
        var entries = catalog.activeEntries
        for number in 1...phrases {
            entries.append(
                VocabularyEntry(
                    id: "ph-\(String(format: "%04d", number))",
                    lemma: "frase numero \(number)",
                    displaySpanish: "Frase número \(number).",
                    partOfSpeech: "phrase",
                    englishPrimary: "phrase \(number)",
                    exampleSpanish: "Ejemplo de la frase \(number).",
                    exampleEnglish: "Example of phrase \(number).",
                    band: 1,
                    usefulnessRank: 200 + number,
                    provenance: "test",
                    licence: "CC BY-SA 4.0",
                    contentVersion: 1
                ))
        }
        var manifest = catalog.manifest
        manifest.entryCount = entries.count
        return ContentValidator.validate(entries: entries, manifest: manifest, profile: .release)
    }

    @Test("Mix limit: 100 extra phrases on 200 words pass; 101 fail")
    func mixLimit() {
        // 200 words + 100 phrases = 300 active; 100 is exactly one third. 101 of 301 exceeds the cap.
        #expect(!hasError(withPhrases(100), "phrases may be at most one third"))
        #expect(hasError(withPhrases(101), "phrases may be at most one third"))
    }

    @Test("Verb-and-noun-only content still validates under the prototype profile")
    func verbsAndNounsOnly() {
        let report = validate(mutating: { _ in }, profile: .prototype)
        #expect(report.isValid, "\(report.errors)")
    }
}

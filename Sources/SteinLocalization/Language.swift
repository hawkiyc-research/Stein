import Foundation
import os

package enum Language: String, CaseIterable, Sendable {
    // Raw values are stored in existing user preferences.
    case english, traditionalChinese, spanish, german, french, japanese, korean, system

    package var title: String {
        switch self {
        case .english: return "English"
        case .traditionalChinese: return "繁體中文"
        case .spanish: return "Español"
        case .german: return "Deutsch"
        case .french: return "Français"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .system: return tr(.followSystem)
        }
    }

    package func resolved(preferred: String = Locale.preferredLanguages.first ?? "en") -> Language {
        guard self == .system else { return self }
        switch preferred.prefix(while: { $0 != "-" && $0 != "_" }).lowercased() {
        case "zh": return .traditionalChinese
        case "es": return .spanish
        case "de": return .german
        case "fr": return .french
        case "ja": return .japanese
        case "ko": return .korean
        default: return .english
        }
    }

    package var code: String {
        switch self {
        case .english: return "en"
        case .traditionalChinese: return "zh-Hant"
        case .spanish: return "es"
        case .german: return "de"
        case .french: return "fr"
        case .japanese: return "ja"
        case .korean: return "ko"
        case .system: return resolved().code
        }
    }

    // Both AppKit and background Homebrew tasks produce localized messages.
    private static let active = OSAllocatedUnfairLock(initialState: Language.system.resolved())
    package static var current: Language { active.withLock { $0 } }

    package func apply() {
        let language = resolved()
        Self.active.withLock { $0 = language }
    }

    package func text(_ phrase: Phrase) -> String {
        switch self {
        case .english: return phrase.en
        case .traditionalChinese: return phrase.zh
        case .spanish: return phrase.es
        case .german: return phrase.de
        case .french: return phrase.fr
        case .japanese: return phrase.ja
        case .korean: return phrase.ko
        case .system: return resolved().text(phrase)
        }
    }
}

// The memberwise initializer requires every translation at compile time.
package struct Phrase: Sendable {
    let zh, en, es, de, fr, ja, ko: String
}

package func tr(_ phrase: Phrase) -> String { Language.current.text(phrase) }

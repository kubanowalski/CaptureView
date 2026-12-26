import Foundation

// Keep the app preference separate from the user's macOS language settings.
enum LanguageChoice:String,CaseIterable {
    case system, polish = "pl", english = "en"
    private static let key = "captureView.language"
    static var saved:Self {
        Self(rawValue:UserDefaults.standard.string(forKey:key) ?? "") ?? .system
    }
    func save() {UserDefaults.standard.set(rawValue,forKey:Self.key)}
    var title:String {
        switch self {
        case .system:return L("System default")
        case .polish:return "Polski"
        case .english:return "English"
        }
    }
    func resolved(_ preferences:[String] = Locale.preferredLanguages) -> String {
        if self != .system {return rawValue}
        for preference in preferences {
            let code = preference.lowercased().prefix(while:{$0 != "-" && $0 != "_"})
            if code == "pl" || code == "en" {return String(code)}
        }
        return "en"
    }
}

enum AppLanguage {
    // All UI and reports in a session use the same language, including callbacks
    // from capture queues. The display names used in benchmarks stay consistent.
    #if CAPTUREVIEW_TESTS
    static let code = CommandLine.arguments[1]
    static let resources = URL(fileURLWithPath:CommandLine.arguments[2],isDirectory:true)
    #else
    static let code = LanguageChoice.saved.resolved()
    static let resources = Bundle.main.resourceURL
    #endif

    static let translations:[String:String] = {
        guard code == "pl" else {return [:]}
        #if CAPTUREVIEW_TESTS
        let root = resources
        #else
        guard let root = resources else {return [:]}
        #endif
        let url = root.appendingPathComponent("pl.lproj/Localizable.strings")
        guard let data = try? Data(contentsOf:url),
              let entries = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:String]
        else {NSLog("CaptureView could not load Polish translations");return [:]}
        return entries
    }()
}

// English is the source language and the fallback for a missing translation.
func L(_ english:String) -> String {AppLanguage.translations[english] ?? english}

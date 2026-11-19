import Foundation

func commandString(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: .module)
}

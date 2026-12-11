import AndroidKit
@_spi(Backends) import SwiftCrossUI
import SwiftJava

/// Values kept per widget, so that updates which change nothing can skip their JNI calls.
///
/// Entries hold their widget weakly: a widget that's gone, or another one that happens to get the
/// same object identifier, reads as having no entry.
final class WidgetTable<Value> {
    private struct Entry {
        weak var widget: AndroidKit.View?
        var value: Value
    }

    private var entries: [ObjectIdentifier: Entry] = [:]
    /// The size at which entries for widgets that are gone are dropped.
    private var pruneThreshold = 512

    subscript(widget: AndroidKit.View) -> Value? {
        get {
            guard let entry = entries[ObjectIdentifier(widget)], entry.widget === widget else {
                return nil
            }
            return entry.value
        }
        set {
            guard let newValue else {
                entries[ObjectIdentifier(widget)] = nil
                return
            }
            entries[ObjectIdentifier(widget)] = Entry(widget: widget, value: newValue)
            if entries.count > pruneThreshold {
                entries = entries.filter { $0.value.widget != nil }
                pruneThreshold = max(512, entries.count * 2)
            }
        }
    }
}

extension AndroidBackend {
    /// What a text view was last updated to show (`updateTextView`).
    struct TextViewState {
        var content: String
        var style: TextStyleKey
    }

    /// What decides a ``TextStyle``.
    struct TextStyleKey: Hashable {
        var font: SwiftCrossUI.Font.Resolved
        var alignment: HorizontalAlignment
        var color: Int32
    }

    /// What decides the size of a text.
    struct TextSizeKey: Hashable {
        var text: String
        var style: TextStyleKey
        var proposedWidth: Int?
        var proposedHeight: Int?
        var scale: Double
    }

    /// Measures text on a new `TextView`, as before, alongside the configured one, and logs any
    /// difference: for checking that measuring the configured text view gives the same sizes.
    /// Measurements aren't cached while it's on.
    nonisolated(unsafe) public static var verifiesTextMeasurements = false

    /// How many measurements ``verifiesTextMeasurements`` has compared, and how many differed.
    nonisolated(unsafe) public static var textMeasurementComparisons = (compared: 0, differed: 0)

    /// The most text sizes kept; they're dropped all at once beyond it.
    static let maxTextSizeCacheSize = 2000

    func textStyleKey(for environment: EnvironmentValues) -> TextStyleKey {
        TextStyleKey(
            font: environment.resolvedFont,
            alignment: environment.multilineTextAlignment,
            color: environment.suggestedForegroundColor.resolve(in: environment).asColorInt()
        )
    }
}

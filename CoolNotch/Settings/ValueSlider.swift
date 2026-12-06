import SwiftUI

/// A whole-number setting on a slider with its value beside it. What it controls follows the slider
/// as it moves, so the value can be tuned by eye.
struct ValueSlider: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    /// Printed after the number: "pt" or "%".
    let unit: String

    var body: some View {
        LabeledContent(title) {
            Slider(
                value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }),
                in: Double(range.lowerBound)...Double(range.upperBound),
                step: 1
            )
            .frame(minWidth: 160)
            Text(unit == "%" ? "\(value)%" : "\(value) \(unit)")
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
    }
}

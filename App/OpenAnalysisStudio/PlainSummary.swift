import OASModels
import SwiftUI

extension PlainSummary: View {
    var body: some View {
        let tested = tested, clear = clear, unclear = tested.filter { $0.pValue >= 0.05 }
        if !tested.isEmpty {
            Card(title: "In plain words") {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(clear.prefix(Self.most)) { e in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: e.value > 0 ? "arrow.up.right" : "arrow.down.right").foregroundStyle(.secondary).accessibilityHidden(true)
                            Text(sentence(e)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if clear.count > Self.most { Text("\(clear.count - Self.most) more are in the table below.").foregroundStyle(.secondary) }
                    ForEach(interactions, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) }
                    if !unclear.isEmpty {
                        Text(verbatim: unclearText(unclear))
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .textSelection(.enabled)
                Text(note).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

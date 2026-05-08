import SwiftData
import SwiftUI
import UIKit

struct AddEnvelopeSheet: View {
  private static let palette: [String] = [
    "#EF476F",
    "#FFD166",
    "#06D6A0",
    "#118AB2",
    "#073B4C"
  ]

  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var modelContext

  var onComplete: () -> Void

  @State private var name = ""
  @State private var allocation = Decimal.zero
  @State private var colorHex = AddEnvelopeSheet.palette[0]
  @State private var validationMessage: String?
  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case name
    case allocation
  }

  private var currencyCode: String {
    Locale.current.currency?.identifier ?? "USD"
  }

  var body: some View {
    NavigationStack {
      Form {
        if let validationMessage {
          Text(validationMessage)
            .foregroundStyle(.red)
        }
        TextField("Name", text: $name)
          .focused($focusedField, equals: .name)
          .submitLabel(.next)
          .onSubmit {
            moveFocus(to: .allocation, selectAll: true)
          }
        TextField("Monthly allocation", value: $allocation, format: .currency(code: currencyCode))
          .focused($focusedField, equals: .allocation)
          .keyboardType(.decimalPad)
        Section("Color") {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
              ForEach(AddEnvelopeSheet.palette, id: \.self) { hex in
                Button {
                  colorHex = hex
                } label: {
                  Circle()
                    .fill(Color(hex: hex))
                    .frame(width: 28, height: 28)
                    .overlay {
                      if normalizedHex(colorHex).uppercased() == hex {
                        Circle()
                          .strokeBorder(.white, lineWidth: 2)
                          .padding(3)
                      }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Use color \(hex)")
              }
            }
            .padding(.vertical, 4)
          }
        }
      }
      .navigationTitle("New envelope")
      .navigationBarTitleDisplayMode(.inline)
      .onAppear {
        focusedField = .name
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            onComplete()
            dismiss()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            save()
          }
        }
        ToolbarItemGroup(placement: .keyboard) {
          if focusedField == .name {
            Button("Next") {
              moveFocus(to: .allocation, selectAll: true)
            }
          } else if focusedField == .allocation {
            Button("Previous") {
              moveFocus(to: .name, selectAll: true)
            }
          }
          Spacer()
          Button("Done") {
            focusedField = nil
          }
        }
      }
    }
  }

  private func save() {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      validationMessage = "Name is required."
      return
    }
    guard allocation > 0 else {
      validationMessage = "Allocation must be greater than zero."
      return
    }

    let envelope = Envelope(
      name: trimmed,
      monthlyAllocation: allocation,
      balance: .zero,
      colorHex: normalizedHex(colorHex)
    )
    modelContext.insert(envelope)
    do {
      try modelContext.save()
      validationMessage = nil
      onComplete()
      dismiss()
    } catch {
      validationMessage = "Could not save: \(error.localizedDescription)"
    }
  }

  private func normalizedHex(_ raw: String) -> String {
    let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return AddEnvelopeSheet.palette[0] }
    return t.hasPrefix("#") ? t : "#\(t)"
  }

  private func moveFocus(to field: Field?, selectAll: Bool = false) {
    focusedField = field
    guard selectAll, field != nil else { return }
    DispatchQueue.main.async {
      UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
    }
  }
}

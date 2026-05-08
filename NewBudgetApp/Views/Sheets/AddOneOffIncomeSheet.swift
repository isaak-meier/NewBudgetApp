import SwiftData
import SwiftUI
import UIKit

struct AddOneOffIncomeSheet: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var modelContext

  var onComplete: () -> Void

  @State private var name = ""
  @State private var amount = Decimal.zero
  @State private var receivedAt = Date()
  @State private var validationMessage: String?
  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case name
    case amount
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
            moveFocus(to: .amount, selectAll: true)
          }
        TextField("Amount", value: $amount, format: .currency(code: currencyCode))
          .focused($focusedField, equals: .amount)
          .keyboardType(.decimalPad)
        DatePicker("Received", selection: $receivedAt, displayedComponents: [.date])
      }
      .navigationTitle("One-off income")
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
              moveFocus(to: .amount, selectAll: true)
            }
          } else if focusedField == .amount {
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
    guard amount > 0 else {
      validationMessage = "Amount must be greater than zero."
      return
    }
    let row = OneOffIncome(name: trimmed, amount: amount, receivedAt: receivedAt)
    modelContext.insert(row)
    do {
      try modelContext.save()
      onComplete()
      dismiss()
    } catch {
      validationMessage = error.localizedDescription
    }
  }

  private func moveFocus(to field: Field?, selectAll: Bool = false) {
    focusedField = field
    guard selectAll, field != nil else { return }
    DispatchQueue.main.async {
      UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
    }
  }
}

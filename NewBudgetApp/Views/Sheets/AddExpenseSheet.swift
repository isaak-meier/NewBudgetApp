import SwiftData
import SwiftUI
import UIKit

struct AddExpenseSheet: View {
  @Bindable var envelope: Envelope
  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var modelContext

  var onComplete: () -> Void

  @State private var amount = Decimal.zero
  @State private var note = ""
  @State private var occurredAt = Date()
  @State private var validationMessage: String?
  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case amount
    case note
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
        Section("Envelope") {
          Text(envelope.name)
        }
        TextField("Amount", value: $amount, format: .currency(code: currencyCode))
          .focused($focusedField, equals: .amount)
          .keyboardType(.decimalPad)
          .submitLabel(.next)
          .onSubmit {
            moveFocus(to: .note, selectAll: true)
          }
        TextField("Note (optional)", text: $note)
          .focused($focusedField, equals: .note)
          .submitLabel(.done)
          .onSubmit {
            focusedField = nil
          }
        DatePicker("Date", selection: $occurredAt, displayedComponents: [.date])
      }
      .navigationTitle("Add expense")
      .navigationBarTitleDisplayMode(.inline)
      .onAppear {
        focusedField = .amount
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
          if focusedField == .amount {
            Button("Next") {
              moveFocus(to: .note, selectAll: true)
            }
          } else if focusedField == .note {
            Button("Previous") {
              moveFocus(to: .amount, selectAll: true)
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
    guard amount > 0 else {
      validationMessage = "Enter a positive amount."
      return
    }

    let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
    let txn = EnvelopeTransaction(
      amount: amount,
      note: trimmedNote.isEmpty ? nil : trimmedNote,
      occurredAt: occurredAt,
      envelope: envelope
    )
    modelContext.insert(txn)
    envelope.balance -= amount
    do {
      try modelContext.save()
      validationMessage = nil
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

import SwiftData
import SwiftUI
import UIKit

struct AddRecurringSheet: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var modelContext

  var existing: RecurringItem?
  var onComplete: () -> Void

  @State private var name = ""
  @State private var amount = Decimal.zero
  @State private var kind: RecurringKind = .expense
  @State private var unit: Frequency.Unit = .month
  @State private var interval = 1
  @State private var startDate = Date()
  @State private var hasEndDate = false
  @State private var endDate = Date()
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
        TextField("Amount (each occurrence)", value: $amount, format: .currency(code: currencyCode))
          .focused($focusedField, equals: .amount)
          .keyboardType(.decimalPad)
        Picker("Kind", selection: $kind) {
          Text("Expense").tag(RecurringKind.expense)
          Text("Income").tag(RecurringKind.income)
        }
        .pickerStyle(.segmented)
        Picker("Repeat", selection: $unit) {
          Text("Day").tag(Frequency.Unit.day)
          Text("Week").tag(Frequency.Unit.week)
          Text("Month").tag(Frequency.Unit.month)
          Text("Year").tag(Frequency.Unit.year)
        }
        Stepper(value: $interval, in: 1...366) {
          Text("Every \(interval) \(unitLabel)")
        }
        DatePicker("Starts", selection: $startDate, displayedComponents: [.date])
        Toggle("End date", isOn: $hasEndDate)
        if hasEndDate {
          DatePicker("Ends", selection: $endDate, displayedComponents: [.date])
        }
      }
      .navigationTitle(existing == nil ? "New recurring" : "Edit recurring")
      .navigationBarTitleDisplayMode(.inline)
      .onAppear(perform: loadExisting)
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

  private var unitLabel: String {
    switch unit {
    case .day: return interval == 1 ? "day" : "days"
    case .week: return interval == 1 ? "week" : "weeks"
    case .month: return interval == 1 ? "month" : "months"
    case .year: return interval == 1 ? "year" : "years"
    }
  }

  private func loadExisting() {
    guard let existing else { return }
    name = existing.name
    amount = existing.amount
    kind = existing.kind
    unit = existing.frequency.unit
    interval = existing.frequency.interval
    startDate = existing.startDate
    if let end = existing.endDate {
      hasEndDate = true
      endDate = end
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

    let frequency = Frequency(unit: unit, interval: interval)
    let end = hasEndDate ? endDate : nil

    if let existing {
      existing.name = trimmed
      existing.amount = amount
      existing.kind = kind
      existing.frequency = frequency
      existing.startDate = startDate
      existing.endDate = end
    } else {
      let item = RecurringItem(
        name: trimmed,
        amount: amount,
        kind: kind,
        frequency: frequency,
        startDate: startDate,
        endDate: end
      )
      modelContext.insert(item)
    }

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

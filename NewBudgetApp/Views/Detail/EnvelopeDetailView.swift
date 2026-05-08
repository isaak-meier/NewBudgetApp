import SwiftData
import SwiftUI
import UIKit

struct EnvelopeDetailView: View {
  @Bindable var envelope: Envelope
  @Environment(\.modelContext) private var modelContext

  @State private var showExpense = false
  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case name
    case monthlyAllocation
  }

  private var sortedTransactions: [EnvelopeTransaction] {
    envelope.transactions.sorted { $0.occurredAt > $1.occurredAt }
  }

  private var currencyCode: String {
    Locale.current.currency?.identifier ?? "USD"
  }

  var body: some View {
    List {
      Section("Details") {
        TextField("Name", text: $envelope.name)
          .focused($focusedField, equals: .name)
          .submitLabel(.next)
          .onSubmit {
            moveFocus(to: .monthlyAllocation, selectAll: true)
          }
        TextField("Monthly allocation", value: $envelope.monthlyAllocation, format: .currency(code: currencyCode))
          .focused($focusedField, equals: .monthlyAllocation)
          .keyboardType(.decimalPad)
        HStack {
          Text("Balance")
          Spacer()
          Text(CurrencyFormatting.format(envelope.balance))
            .foregroundStyle(.secondary)
        }
        if let archived = envelope.archivedAt {
          Text("Archived \(archived.formatted(date: .abbreviated, time: .omitted))")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      }

      Section("Transactions") {
        if sortedTransactions.isEmpty {
          Text("No transactions yet").foregroundStyle(.secondary)
        } else {
          ForEach(sortedTransactions) { txn in
            VStack(alignment: .leading, spacing: 4) {
              HStack {
                Text(CurrencyFormatting.format(txn.amount))
                Spacer()
                Text(txn.occurredAt, style: .date)
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
              if let note = txn.note, !note.isEmpty {
                Text(note).font(.caption)
              }
            }
          }
        }
      }
    }
    .navigationTitle(envelope.name)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        Button {
          showExpense = true
        } label: {
          Label("Add expense", systemImage: "plus")
        }
        if envelope.archivedAt == nil {
          Button("Archive") {
            envelope.archivedAt = Date()
            try? modelContext.save()
          }
        }
      }
      ToolbarItemGroup(placement: .keyboard) {
        if focusedField == .name {
          Button("Next") {
            moveFocus(to: .monthlyAllocation, selectAll: true)
          }
        } else if focusedField == .monthlyAllocation {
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
    .sheet(isPresented: $showExpense) {
      AddExpenseSheet(envelope: envelope) {
        showExpense = false
      }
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

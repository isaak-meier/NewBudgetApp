import SwiftUI

struct HistoryView: View {
  @Environment(BudgetStore.self) private var budgetStore
  @Environment(BudgetTimelineController.self) private var timeline

  private var summary: MonthlyDashboardSummary {
    budgetStore.dashboardSummary(period: timeline.period)
  }

  private var rows: [EnvelopeHistoryEntry] {
    budgetStore.history(for: timeline.period)
  }

  var body: some View {
    NavigationStack {
      List {
        Section {
          PeriodNavigatorBar()
        }
        Section("Summary") {
          summaryRow("Expected income", summary.expectedIncome)
            .colorModeRow("history.summary.expectedIncome")
          summaryRow("Expected outgoing", summary.expectedOutgoing)
            .colorModeRow("history.summary.expectedOutgoing")
          summaryRow("Surplus / deficit", summary.surplus)
            .colorModeRow("history.summary.surplus")
        }
        if !usesMonthReplay {
          Section {
            Text(
              "Week and pay-cycle views show prorated planned amounts and cash spend in the window. Full rollover replay (open/allocated/close) remains month-based."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .colorModeRow("history.info.proration")
          }
        }
        Section("Envelopes") {
          if rows.isEmpty {
            Text("No envelope data for this period")
              .foregroundStyle(.secondary)
              .colorModeRow("history.envelopes.empty")
          } else {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
              VStack(alignment: .leading, spacing: 6) {
                Text(row.envelopeName)
                  .font(.headline)
                if let o = row.opening, let c = row.closing {
                  Text(
                    "Open \(CurrencyFormatting.format(o)) · "
                      + "Allocated \(CurrencyFormatting.format(row.allocated)) · "
                      + "Spent \(CurrencyFormatting.format(row.spent)) · "
                      + "Close \(CurrencyFormatting.format(c))"
                  )
                  .font(.caption)
                  .foregroundStyle(.secondary)
                } else {
                  Text(
                    "Planned (prorated) \(CurrencyFormatting.format(row.allocated)) · "
                      + "Spent \(CurrencyFormatting.format(row.spent))"
                  )
                  .font(.caption)
                  .foregroundStyle(.secondary)
                }
              }
              .padding(.vertical, 4)
              .colorModeRow("history.envelope.\(index)")
            }
          }
        }
      }
      .navigationTitle("History")
    }
  }

  private var usesMonthReplay: Bool {
    if case .month = timeline.period { return true }
    return false
  }

  private func summaryRow(_ title: String, _ value: Decimal) -> some View {
    HStack {
      Text(title)
      Spacer()
      Text(CurrencyFormatting.format(value))
    }
  }
}

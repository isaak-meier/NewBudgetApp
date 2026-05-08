import SwiftData
import SwiftDate
import SwiftUI

struct DashboardView: View {
  @Environment(BudgetStore.self) private var budgetStore
  @Environment(BudgetTimelineController.self) private var timeline
  @Environment(ColorModeController.self) private var colorMode
  @Environment(\.scenePhase) private var scenePhase

  @Query(sort: \Envelope.name) private var allEnvelopes: [Envelope]
  @Query(sort: \RecurringItem.name) private var recurringItems: [RecurringItem]
  @Query(sort: \OneOffIncome.receivedAt, order: .reverse) private var oneOffs: [OneOffIncome]

  @State private var sheet: DashboardSheetRoute?
  @State private var envelopeForExpense: Envelope?
  @State private var showDeleteError = false
  @State private var summaryColorRollTask: Task<Void, Never>?

  var body: some View {
    NavigationStack {
      List {
        Section {
          PeriodNavigatorBar()
        }
        summarySection
        envelopesSection
        recurringSection
        oneOffSection
      }
      .navigationTitle("Dashboard")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            Button("Add Envelope", systemImage: "envelope.badge.plus") {
              sheet = .addEnvelope
            }
            .accessibilityLabel("Add envelope")

            Button("Add Recurring", systemImage: "arrow.triangle.2.circlepath") {
              sheet = .addRecurring(nil)
            }
            .accessibilityLabel("Add recurring")

            Button("Add Expense", systemImage: "cart") {
              sheet = .pickEnvelopeForExpense
            }
            .accessibilityLabel("Add expense")

            Button("Add One-off Income", systemImage: "banknote") {
              sheet = .addOneOffIncome
            }
            .accessibilityLabel("Add one-off income")
          } label: {
            Image(systemName: "plus.circle.fill")
          }
          .accessibilityLabel("Add")
        }
      }
      .sheet(item: $sheet) { route in
        switch route {
        case .addEnvelope:
          AddEnvelopeSheet { sheet = nil }
        case let .addRecurring(existing):
          AddRecurringSheet(existing: existing) { sheet = nil }
        case .addOneOffIncome:
          AddOneOffIncomeSheet { sheet = nil }
        case .pickEnvelopeForExpense:
          NavigationStack {
            List {
              if activeEnvelopesInSelection.isEmpty {
                ContentUnavailableView(
                  "No envelopes",
                  systemImage: "tray",
                  description: Text("Add an envelope first.")
                )
              } else {
                ForEach(activeEnvelopesInSelection) { env in
                  Button(env.name) {
                    envelopeForExpense = env
                    sheet = nil
                  }
                }
              }
            }
            .navigationTitle("Choose envelope")
            .toolbar {
              ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { sheet = nil }
              }
            }
          }
        }
      }
      .sheet(item: $envelopeForExpense) { envelope in
        AddExpenseSheet(envelope: envelope) { envelopeForExpense = nil }
      }
      .alert("Could not delete item", isPresented: $showDeleteError) {
        Button("OK", role: .cancel) {}
      } message: {
        Text("Please try again.")
      }
      .task {
        triggerSummaryColorRoll()
      }
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        triggerSummaryColorRoll()
      }
      .onChange(of: timeline.period) { _, newPeriod in
        _ = newPeriod
      }
    }
  }

  private var selectionPeriod: BudgetPeriod {
    timeline.period
  }

  private var summary: MonthlyDashboardSummary {
    budgetStore.dashboardSummary(period: selectionPeriod)
  }

  private var calendar: Calendar {
    Calendar.current
  }

  private var activeEnvelopesInSelection: [Envelope] {
    let w = selectionPeriod.bounds(region: .local)
    return allEnvelopes.filter {
      $0.intersects(windowStart: w.start, windowEnd: w.end, calendar: calendar)
    }
  }

  private var summarySection: some View {
    Section("Summary") {
      labeledRow("Expected income", summary.expectedIncome)
        .colorModeRow("dashboard.summary.expectedIncome")
      labeledRow("Expected outgoing", summary.expectedOutgoing)
        .colorModeRow("dashboard.summary.expectedOutgoing")
      labeledRow("Surplus / deficit", summary.surplus)
        .colorModeRow("dashboard.summary.surplus")
    }
  }

  private func runSummaryColorRoll() async {
    let events = DashboardSummaryColorRollPlanner.makeEvents()
    var previousTimeNanos: UInt64 = 0

    for event in events {
      if Task.isCancelled { return }
      let sleepNanos = event.timeNanos >= previousTimeNanos ? event.timeNanos - previousTimeNanos : 0
      if sleepNanos > 0 {
        try? await Task.sleep(nanoseconds: sleepNanos)
      }
      colorMode.setColor(event.hex, for: event.id)
      previousTimeNanos = event.timeNanos
    }
  }

  private func triggerSummaryColorRoll() {
    summaryColorRollTask?.cancel()
    summaryColorRollTask = Task {
      await runSummaryColorRoll()
    }
  }

  private var envelopesSection: some View {
    Section("Envelopes") {
      if activeEnvelopesInSelection.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          Text("No envelopes")
          Text("Add an envelope from the + menu.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .foregroundStyle(.secondary)
      } else {
        ForEach(activeEnvelopesInSelection) { envelope in
          NavigationLink {
            EnvelopeDetailView(envelope: envelope)
          } label: {
            envelopeRow(envelope)
          }
          .colorModeRow("dashboard.envelope.\(envelope.id.uuidString)", fallbackHex: envelope.colorHex)
        }
        .onDelete { offsets in
          deleteEnvelopes(at: offsets, from: activeEnvelopesInSelection)
        }
      }
    }
  }

  private var recurringSection: some View {
    Section("Recurring") {
      let w = selectionPeriod.bounds(region: .local)
      let visible = recurringItems.filter { item in
        guard let arch = item.archivedAt else { return true }
        return arch >= w.start
      }
      if visible.isEmpty {
        Text("No recurring items").foregroundStyle(.secondary)
      } else {
        ForEach(visible) { item in
          Button {
            sheet = .addRecurring(item)
          } label: {
            HStack {
              VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                Text(item.kind == .income ? "Income" : "Expense")
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
              Spacer()
              Text(CurrencyFormatting.format(item.amount))
            }
          }
          .foregroundStyle(.primary)
          .colorModeRow("dashboard.recurring.\(item.id.uuidString)")
        }
        .onDelete { offsets in
          deleteRecurring(at: offsets, from: visible)
        }
      }
    }
  }

  private var oneOffSection: some View {
    Section("One-off incomes (this period)") {
      let w = selectionPeriod.bounds(region: .local)
      let inPeriod = oneOffs.filter { one in
        one.receivedAt >= w.start && one.receivedAt <= w.end
      }
      if inPeriod.isEmpty {
        Text("None this period").foregroundStyle(.secondary)
      } else {
        ForEach(inPeriod) { one in
          HStack {
            Text(one.name)
            Spacer()
            Text(CurrencyFormatting.format(one.amount))
          }
          .colorModeRow("dashboard.oneoff.\(one.id.uuidString)")
        }
        .onDelete { offsets in
          deleteOneOffs(at: offsets, from: inPeriod)
        }
      }
    }
  }

  private func deleteEnvelopes(at offsets: IndexSet, from source: [Envelope]) {
    for index in offsets {
      guard source.indices.contains(index) else { continue }
      do {
        try budgetStore.deleteEnvelope(source[index])
      } catch {
        showDeleteError = true
      }
    }
  }

  private func deleteRecurring(at offsets: IndexSet, from source: [RecurringItem]) {
    for index in offsets {
      guard source.indices.contains(index) else { continue }
      do {
        try budgetStore.deleteRecurringItem(source[index])
      } catch {
        showDeleteError = true
      }
    }
  }

  private func deleteOneOffs(at offsets: IndexSet, from source: [OneOffIncome]) {
    for index in offsets {
      guard source.indices.contains(index) else { continue }
      do {
        try budgetStore.deleteOneOffIncome(source[index])
      } catch {
        showDeleteError = true
      }
    }
  }

  private func labeledRow(_ title: String, _ value: Decimal) -> some View {
    HStack {
      Text(title)
      Spacer()
      Text(CurrencyFormatting.format(value))
        .fontWeight(.medium)
    }
  }

  private func envelopeRow(_ envelope: Envelope) -> some View {
    let spent = budgetStore.spentInPeriod(envelope: envelope, period: selectionPeriod)
    let planned = budgetStore.plannedEnvelopeAllocation(envelope: envelope, period: selectionPeriod)
    return HStack {
      VStack(alignment: .leading, spacing: 2) {
        Text(envelope.name)
        Text("Spent \(CurrencyFormatting.format(spent)) of \(CurrencyFormatting.format(planned))")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer()
      Text(CurrencyFormatting.format(envelope.balance))
        .fontWeight(.semibold)
    }
    .padding(.vertical, 6)
  }
}

private enum DashboardSheetRoute: Identifiable {
  case addEnvelope
  case addRecurring(RecurringItem?)
  case addOneOffIncome
  case pickEnvelopeForExpense

  var id: String {
    switch self {
    case .addEnvelope: "addEnvelope"
    case let .addRecurring(item): "recurring-\(item?.id.uuidString ?? "new")"
    case .addOneOffIncome: "oneOff"
    case .pickEnvelopeForExpense: "pickExpense"
    }
  }
}

struct DashboardSummaryColorRollPlanner {
  struct Event: Equatable {
    let id: String
    let hex: String
    let timeNanos: UInt64
  }

  static let incomeID = "dashboard.summary.expectedIncome"
  static let outgoingID = "dashboard.summary.expectedOutgoing"
  static let surplusID = "dashboard.summary.surplus"

  static let requiredFinalColors: [String: String] = [
    incomeID: "#06D6A0",
    outgoingID: "#EF476F",
    surplusID: "#FFD166",
  ]

  private static let rowStartDelaysNanos: [String: UInt64] = [
    incomeID: 0,
    outgoingID: 320_000_000,
    surplusID: 820_000_000,
  ]

  private static let rowIntervalNanos: [String: [UInt64]] = [
    incomeID: [
      85_000_000, 100_000_000, 120_000_000, 145_000_000, 175_000_000, 210_000_000, 250_000_000,
    ],
    outgoingID: [
      90_000_000, 105_000_000, 125_000_000, 150_000_000, 180_000_000, 220_000_000, 260_000_000,
    ],
    surplusID: [
      95_000_000, 110_000_000, 130_000_000, 155_000_000, 185_000_000, 225_000_000, 265_000_000,
    ],
  ]
  private static let palette: [String] = [
    "#EF476F",
    "#FFD166",
    "#06D6A0",
    "#118AB2",
    "#073B4C",
  ]

  static func makeEvents() -> [Event] {
    let rowIDs = [incomeID, outgoingID, surplusID]
    var events: [Event] = []

    for (offset, rowID) in rowIDs.enumerated() {
      guard
        let finalHex = requiredFinalColors[rowID],
        let startDelay = rowStartDelaysNanos[rowID],
        let intervals = rowIntervalNanos[rowID]
      else {
        continue
      }

      let rowColors = plannedRowColors(finalHex: finalHex, leadOffset: offset, emissionCount: intervals.count + 1)
      var timestamp = startDelay
      events.append(Event(id: rowID, hex: rowColors[0], timeNanos: timestamp))

      for (interval, hex) in zip(intervals, rowColors.dropFirst()) {
        timestamp += interval
        events.append(Event(id: rowID, hex: hex, timeNanos: timestamp))
      }
    }

    return events.sorted { lhs, rhs in
      if lhs.timeNanos == rhs.timeNanos {
        return lhs.id < rhs.id
      }
      return lhs.timeNanos < rhs.timeNanos
    }
  }

  private static func plannedRowColors(finalHex: String, leadOffset: Int, emissionCount: Int) -> [String] {
    guard emissionCount > 0 else { return [] }

    let spinCount = max(0, emissionCount - 1)
    var result: [String] = []
    result.reserveCapacity(emissionCount)

    for idx in 0..<spinCount {
      let paletteIndex = (idx + leadOffset) % palette.count
      result.append(palette[paletteIndex])
    }
    result.append(finalHex)

    return result
  }
}

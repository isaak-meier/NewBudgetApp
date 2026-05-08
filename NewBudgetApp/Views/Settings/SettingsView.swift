import SwiftUI

struct SettingsView: View {
  @Environment(BudgetStore.self) private var budgetStore
  @Environment(BudgetTimelineController.self) private var timeline
  @Environment(ColorModeController.self) private var colorMode

  @State private var confirmDelete = false
  @State private var showDeleteError = false

  var body: some View {
    NavigationStack {
      Form {
        Section("Appearance") {
          Toggle("Colors mode", isOn: colorsModeBinding)
            .colorModeRow("settings.appearance.toggle")
          Text("When enabled, tapping list elements rotates their background through the app palette.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .colorModeRow("settings.appearance.help")
        }

        Section {
          Picker("Navigate by", selection: kindBinding) {
            ForEach(BudgetPeriodKind.allCases) { k in
              Text(k.displayName).tag(k)
            }
          }
          .colorModeRow("settings.period.kind")
          if timeline.kind == .payCycle {
            DatePicker("Pay anchor date", selection: payAnchorBinding, displayedComponents: [.date])
              .colorModeRow("settings.period.payAnchor")
            Stepper(value: payIntervalBinding, in: 1 ... 45) {
              Text("Every \(timeline.payFrequency.interval) day(s)")
            }
            .colorModeRow("settings.period.interval")
            Text("Biweekly is typically 14 days. Weeks use 7.")
              .font(.caption)
              .foregroundStyle(.secondary)
              .colorModeRow("settings.period.caption")
          }
        } header: {
          Text("Budget period")
        } footer: {
          Text(
            "Calendar month matches the original design spec. Week and pay-cycle views prorate stored monthly allocations across the window. Rollover on launch remains calendar-month based."
          )
        }

        Section {
          Button(role: .destructive) {
            confirmDelete = true
          } label: {
            Label("Delete All Local Data", systemImage: "trash")
          }
          .accessibilityLabel("Delete all local data")
          .colorModeRow("settings.deleteAll")
        } footer: {
          Text("Removes envelopes, transactions, recurring items, and one-off incomes. Rollover bookkeeping is cleared.")
            .colorModeRow("settings.deleteHelp")
        }
      }
      .navigationTitle("Settings")
      .confirmationDialog(
        "Delete everything stored on this device?",
        isPresented: $confirmDelete,
        titleVisibility: .visible
      ) {
        Button("Delete All", role: .destructive) {
          do {
            try budgetStore.deleteAll()
          } catch {
            showDeleteError = true
          }
        }
        Button("Cancel", role: .cancel) {}
      }
      .alert("Could not delete", isPresented: $showDeleteError) {
        Button("OK") {}
      } message: {
        Text("Something went wrong while clearing data.")
      }
    }
  }

  private var kindBinding: Binding<BudgetPeriodKind> {
    Binding(
      get: { timeline.kind },
      set: { timeline.kind = $0 }
    )
  }

  private var payAnchorBinding: Binding<Date> {
    Binding(
      get: { timeline.payAnchor },
      set: { timeline.payAnchor = $0 }
    )
  }

  private var payIntervalBinding: Binding<Int> {
    Binding(
      get: { timeline.payFrequency.interval },
      set: { newValue in
        timeline.payFrequency = Frequency(unit: .day, interval: newValue)
      }
    )
  }

  private var colorsModeBinding: Binding<Bool> {
    Binding(
      get: { colorMode.isEnabled },
      set: { colorMode.isEnabled = $0 }
    )
  }
}

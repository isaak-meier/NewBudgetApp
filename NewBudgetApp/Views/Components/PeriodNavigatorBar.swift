import SwiftUI
import SwiftDate

struct PeriodNavigatorBar: View {
  @Environment(BudgetTimelineController.self) private var timeline
  @Namespace private var periodAnimation
  @State private var titleText = ""
  @State private var isCalendarExpanded = false

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 16) {
        arrowButton(direction: .left)
        centerPeriodButton
          .frame(maxWidth: .infinity)
        arrowButton(direction: .right)
      }

      if isCalendarExpanded {
        PeriodCalendarPanel(period: timeline.period)
          .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
              .fill(Color(.systemGray6))
              .matchedGeometryEffect(id: "periodBubble", in: periodAnimation)
          )
          .transition(
            .asymmetric(
              insertion: .opacity.combined(with: .scale(scale: 0.96, anchor: .top)),
              removal: .opacity.combined(with: .scale(scale: 0.98, anchor: .top))
            )
          )
      }
    }
    .buttonStyle(.plain)
    .padding(.horizontal, 6)
    .padding(.vertical, 2)
    .onAppear {
      refreshTitle()
    }
    .onChange(of: timeline.period) { _, newPeriod in
      _ = newPeriod
      refreshTitle()
    }
    .animation(.spring(response: 0.32, dampingFraction: 0.86), value: isCalendarExpanded)
  }

  private var centerPeriodButton: some View {
    Button {
      withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
        isCalendarExpanded.toggle()
      }
    } label: {
      HStack(spacing: 8) {
        Text(titleText)
          .font(.headline)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Image(systemName: isCalendarExpanded ? "chevron.up" : "chevron.down")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .frame(maxWidth: .infinity)
      .background {
        if !isCalendarExpanded {
          Capsule(style: .continuous)
            .fill(Color(.systemGray6))
            .matchedGeometryEffect(id: "periodBubble", in: periodAnimation)
        }
      }
    }
    .accessibilityLabel(isCalendarExpanded ? "Hide period calendar" : "Show period calendar")
    .accessibilityHint("Long press to jump to current period")
    .accessibilityAction(named: "Jump to current period") {
      jumpToToday()
    }
    .onLongPressGesture {
      jumpToToday()
    }
  }

  private enum ArrowDirection {
    case left
    case right
  }

  private func arrowButton(direction: ArrowDirection) -> some View {
    let systemImage = direction == .left ? "chevron.left" : "chevron.right"
    let isEnabled = direction == .left ? timeline.canStepPrevious : timeline.canStepNext
    let accessibilityLabel = direction == .left ? "Previous period" : "Next period"

    return Button {
      if direction == .left {
        timeline.stepPrevious()
      } else {
        timeline.stepNext()
      }
      refreshTitle()
    } label: {
      Image(systemName: systemImage)
        .font(.headline)
        .frame(width: 36, height: 36)
        .background(Circle().fill(Color(.systemGray6)))
    }
    .accessibilityLabel(accessibilityLabel)
    .disabled(!isEnabled)
  }

  private func refreshTitle() {
    titleText = timeline.period.displayTitle(region: .local)
  }

  private func jumpToToday() {
    timeline.syncPeriodToToday()
    refreshTitle()
  }
}

private struct PeriodCalendarPanel: View {
  let period: BudgetPeriod

  var body: some View {
    VStack(spacing: 10) {
      weekdayHeaders
      Grid(horizontalSpacing: 0, verticalSpacing: 8) {
        ForEach(dayCellRows, id: \.self) { row in
          GridRow {
            ForEach(row) { cell in
              DayCellView(cell: cell)
            }
          }
        }
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 10)
    .padding(.bottom, 12)
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Period calendar")
  }

  private var weekdayHeaders: some View {
    let symbols = orderedWeekdaySymbols()
    return HStack(spacing: 0) {
      ForEach(symbols, id: \.self) { symbol in
        Text(symbol)
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity)
          .accessibilityHidden(true)
      }
    }
  }

  private var dayCells: [PeriodDayCell] {
    let calendar = Calendar.current
    let bounds = period.bounds(region: .local)
    let startDay = calendar.startOfDay(for: bounds.start)
    let endDay = calendar.startOfDay(for: bounds.end)

    guard
      let firstWeek = calendar.dateInterval(of: .weekOfYear, for: startDay),
      let lastWeek = calendar.dateInterval(of: .weekOfYear, for: endDay)
    else { return [] }

    var days: [PeriodDayCell] = []
    var cursor = firstWeek.start
    while cursor < lastWeek.end {
      let inPeriod = cursor >= startDay && cursor <= endDay
      days.append(
        PeriodDayCell(
          date: cursor,
          number: calendar.component(.day, from: cursor),
          isInPeriod: inPeriod,
          isToday: calendar.isDateInToday(cursor)
        )
      )
      guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
      cursor = next
    }
    return days
  }

  private var dayCellRows: [[PeriodDayCell]] {
    stride(from: 0, to: dayCells.count, by: 7).map { startIndex in
      let endIndex = min(startIndex + 7, dayCells.count)
      return Array(dayCells[startIndex..<endIndex])
    }
  }

  private func orderedWeekdaySymbols() -> [String] {
    let calendar = Calendar.current
    let symbols = calendar.veryShortStandaloneWeekdaySymbols
    let firstIndex = max(0, calendar.firstWeekday - 1)
    return Array(symbols[firstIndex...] + symbols[..<firstIndex])
  }
}

private struct PeriodDayCell: Identifiable {
  let date: Date
  let number: Int
  let isInPeriod: Bool
  let isToday: Bool

  var id: Date { date }
}

extension PeriodDayCell: Hashable {}

private struct DayCellView: View {
  let cell: PeriodDayCell

  var body: some View {
    Text("\(cell.number)")
      .font(.system(size: 14, weight: cell.isToday ? .semibold : .regular))
      .foregroundStyle(foregroundStyle)
      .frame(maxWidth: .infinity)
      .frame(height: 30)
      .background(backgroundShape)
      .accessibilityElement()
      .accessibilityLabel(accessibilityLabel)
  }

  private var foregroundStyle: some ShapeStyle {
    if cell.isToday {
      return Color.white
    }
    return cell.isInPeriod ? Color.primary : Color.secondary.opacity(0.7)
  }

  @ViewBuilder
  private var backgroundShape: some View {
    if cell.isToday {
      Circle()
        .fill(Color.accentColor)
        .frame(width: 26, height: 26)
    } else if cell.isInPeriod {
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(Color.primary.opacity(0.06))
        .padding(.horizontal, 2)
    } else {
      Color.clear
    }
  }

  private var accessibilityLabel: String {
    let formatter = DateFormatter()
    formatter.dateStyle = .full
    formatter.timeStyle = .none
    if cell.isInPeriod {
      return formatter.string(from: cell.date)
    }
    return "\(formatter.string(from: cell.date)), outside selected period"
  }
}

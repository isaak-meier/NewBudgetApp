# iOS Budget App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a SwiftUI/SwiftData iPhone app that implements the approved design spec [`docs/superpowers/specs/2026-05-05-ios-budget-app-design.md`](../specs/2026-05-05-ios-budget-app-design.md): envelopes with rollover balances + spending, recurrence engine for recurring income/expense (occurrence-count per calendar month), one-off incomes, Dashboard + History + Settings, SwiftDate façade for calendar math only.

**Architecture:** Persist with SwiftData; compute recurrence, rollover, replay, and month totals in **`BusinessLogic/`** modules that know nothing about SwiftUI. SwiftUI observes queries or lightweight `@Observable` stores and calls into BusinessLogic for numbers. `ScenePhase` runs lazy catch-up rollover before UI reads `Envelope.balance`.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, iOS 17+, XCTest, Swift Package Manager dependency **SwiftDate** (`https://github.com/malcommac/SwiftDate`, pin a current release in Xcode).

**Git:** No `git` commands are run by the agent for this repo (user rule). Where a step says *Commit*, you run those commands locally.

---

## Collaboration: reserve recurrence for **you**

**You implement (most interesting logic):** `RecurrenceCalculator.occurrenceCount` — and any **private** helpers you want in **`RecurrenceCalculator.swift`** (`advance`, loop guards). This drives “2 vs 3 paychecks”, archive cutoffs, and optional `scheduleEnd`, on top of SwiftDate — the heart of the budget math engine.

**Agent / pairing partner does first:**

1. Adds **`EnumsFrequency.swift`** with **`Frequency`**.
2. Adds **`RecurrenceCalculatorTests.swift`** with the **full XCTest contract** from Task 4 (**RED** suite).
3. Adds **`RecurrenceCalculator.swift`** with a **`return 0` stub** in `occurrenceCount` (**RED** XCTAssert failures — not `fatalError`, so the runner stays alive).
4. After your implementation greens **⌘U**, recurrence-dependent layers (notably **`MonthlyDashboardSummaryCalculator`**, Task 7) can safely land.

**Task ordering:** Tasks **5** and **6** do **not** call `RecurrenceCalculator`. **`MonthlyDashboardSummaryCalculator` (Task 7)** does — treat **Task 7 as blocked** until your recurrence implementation passes its tests.

---

## Planned file tree (targets: `NewBudgetApp`, `NewBudgetAppTests`)

```
NewBudgetApp/
  NewBudgetAppApp.swift
  Persistence/
    Models/
      Envelope.swift
      EnvelopeTransaction.swift
      RecurringItem.swift
      OneOffIncome.swift
      EnumsFrequency.swift
    AppPersistentContainer.swift
  BusinessLogic/
    BudgetCalendar.swift
    YearMonth.swift
    RecurrenceCalculator.swift
    RolloverEngine.swift
    EnvelopeMonthReplay.swift
    MonthlyDashboardSummary.swift
  Shared/
    RolloverUserDefaults.swift
    CurrencyFormatting.swift
  Stores/
    BudgetStore.swift
  Features/
    RootTabView.swift
    Dashboard/
      DashboardView.swift
    History/
      HistoryView.swift
    Settings/
      SettingsView.swift
    Sheets/
      AddEnvelopeSheet.swift
      AddRecurringSheet.swift
      AddExpenseSheet.swift
      AddOneOffIncomeSheet.swift
    Detail/
      EnvelopeDetailView.swift

NewBudgetAppTests/
  BudgetCalendarTests.swift
  RecurrenceCalculatorTests.swift
  RolloverEngineTests.swift
  EnvelopeMonthReplayTests.swift
  MonthlyDashboardSummaryTests.swift
```

---

### Task 1: Create Xcode project + folder skeleton

**Files:**
- Create: Xcode project **`NewBudgetApp.xcodeproj`** alongside `docs/` inside repo root `new budget app/`
- Create: grouping folders mirroring tree above inside `NewBudgetApp/` target membership

**Settings (Xcode wizard):**

- Interface: SwiftUI · Lifecycle: SwiftUI App · Storage: SwiftData unchecked at wizard (still add `@Model`s manually later)
- Language: Swift · Minimum deployment **iOS 17.0**

- [ ] **Step 1: Create project**

Run: Xcode **File ▸ New ▸ Project ▸ iOS ▸ App ▸ Product Name:** `NewBudgetApp` · **Team:** Personal · Bundle ID style `your.domain.NewBudgetApp` · **SwiftData** ✓ optional (we add models ourselves)

- [ ] **Step 2: Add empty Swift files**

Add each path from the tree as an empty `.swift`, each checked into **`NewBudgetApp`** target · test target picks up `NewBudgetAppTests/**/*.swift`.

- [ ] **Step 3: Commit *(you run)***

```bash
cd "/Users/isaak/Local System/Super Code/Git/new budget app"
git add NewBudgetApp NewBudgetApp.xcodeproj NewBudgetAppTests
git commit -m "chore(ios): scaffold NewBudgetApp target and folders"
```

---

### Task 2: Add SwiftDate via SPM

**Files:**
- Modify: Xcode project SPM dependencies

- [ ] **Step 1: Add package**

URL: **`https://github.com/malcommac/SwiftDate`** · Dependency Rule: Up to Next Major **`7.0.0`** (or whichever latest resolves cleanly on your Xcode)

Attach product **SwiftDate** → target **`NewBudgetApp`** + **`NewBudgetAppTests`**

- [ ] **Step 2: Commit *(you run)***

```bash
git commit -am "deps: add SwiftDate via SPM"
```

---

### Task 3: YearMonth + BudgetCalendar + tests (TDD)

**Files:**
- Create: `NewBudgetApp/BusinessLogic/YearMonth.swift`
- Create: `NewBudgetApp/BusinessLogic/BudgetCalendar.swift`
- Create: `NewBudgetAppTests/BudgetCalendarTests.swift`

- [ ] **Step 1: Write failing tests**

Paste into `BudgetCalendarTests.swift`:

```swift
import XCTest
@testable import NewBudgetApp

final class BudgetCalendarTests: XCTestCase {

  func testMonthBounds_calendarGregorian_laMay2026() throws {
    let cal = Calendar(identifier: .gregorian)
    var localeCal = cal
    localeCal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let bounds = BudgetCalendar.monthBounds(year: 2026, month: 5, calendar: localeCal)

    var comp = DateComponents()
    comp.calendar = localeCal
    comp.timeZone = localeCal.timeZone
    comp.year = 2026
    comp.month = 5
    comp.day = 1
    comp.hour = 0
    comp.minute = 0
    comp.second = 0
    let expectedStart = try XCTUnwrap(comp.date)

    comp.month = 6
    comp.day = 1
    let june1 = try XCTUnwrap(comp.date)
    let expectedEnd = try XCTUnwrap(localeCal.date(byAdding: .second, value: -1, to: june1))

    XCTAssertEqual(bounds.start, expectedStart)
    XCTAssertEqual(bounds.end, expectedEnd)
  }

  func testYearMonth_initFromDate_roundTrip() {
    let cal = Calendar(identifier: .gregorian)
    var comp = DateComponents()
    comp.calendar = cal
    comp.timeZone = cal.timeZone
    comp.year = 2028
    comp.month = 2
    comp.day = 29
    let date = comp.date!

    XCTAssertEqual(YearMonth(year: 2028, month: 2), YearMonth(containing: date, calendar: cal))
  }
}
```

Run **⌘U** → expect **FAIL** (types missing).

- [ ] **Step 2: Implement ** `YearMonth.swift`

```swift
import Foundation

struct YearMonth: Hashable, Comparable, Sendable {
  var year: Int
  var month: Int // 1...12

  static func < (lhs: YearMonth, rhs: YearMonth) -> Bool {
    if lhs.year != rhs.year { return lhs.year < rhs.year }
    return lhs.month < rhs.month
  }

  /// First instant of `(year, month)` in supplied calendar/timezone.
  static func starting(year: Int, month: Int, calendar: Calendar) -> Date {
    var c = DateComponents()
    c.calendar = calendar
    c.timeZone = calendar.timeZone
    c.year = year
    c.month = month
    c.day = 1
    c.hour = 0
    c.minute = 0
    c.second = 0
    return calendar.date(from: c)!
  }

  init(year: Int, month: Int) {
    precondition((1...12).contains(month))
    self.year = year
    self.month = month
  }

  init(containing date: Date, calendar: Calendar) {
    let y = calendar.component(.year, from: date)
    let m = calendar.component(.month, from: date)
    self.init(year: y, month: m)
  }

  func nextMonth(calendar: Calendar) -> YearMonth {
    let d = Self.starting(year: year, month: month, calendar: calendar)
    guard let bumped = calendar.date(byAdding: .month, value: 1, to: d) else {
      fatalError("calendar advancement failed")
    }
    let y = calendar.component(.year, from: bumped)
    let m = calendar.component(.month, from: bumped)
    return YearMonth(year: y, month: m)
  }
}
```

**Spec tie-in:** deterministic month bounds per §5 (locale calendar). SwiftDate is required for project-wide date math—**wrap** it here (see next file) so later modules don’t import `Calendar` ad hoc.

- [ ] **Step 3: Implement ** `BudgetCalendar.swift`

```swift
import Foundation
import SwiftDate

enum BudgetCalendar {
  /// Library-backed façade: uses SwiftDate `Region` + `Calendar` to align with spec §7.
  static func monthBounds(year: Int, month: Int, region: Region = .current) -> (start: Date, end: Date) {
    let calendar = region.calendar
    let start = YearMonth.starting(year: year, month: month, calendar: calendar)
    let ym = YearMonth(year: year, month: month)
    let next = ym.nextMonth(calendar: calendar)
    let nextStart = YearMonth.starting(year: next.year, month: next.month, calendar: calendar)
    let end = calendar.date(byAdding: .second, value: -1, to: nextStart)!
    return (start, end)
  }

  static func yearMonth(containing date: Date, region: Region = .current) -> YearMonth {
    YearMonth(containing: date, calendar: region.calendar)
  }

  static func allYearMonths(from start: YearMonth, through end: YearMonth, calendar: Calendar) -> [YearMonth] {
    var out: [YearMonth] = []
    var cursor = start
    while cursor <= end {
      out.append(cursor)
      cursor = cursor.nextMonth(calendar: calendar)
    }
    return out
  }
}
```

Update tests to call `BudgetCalendar.monthBounds` with explicit `Region(calendar: localeCal)` if needed so `SwiftDate.Region` participates.

Minimal fix in **`BudgetCalendarTests`** — swap to:

```swift
let region = Region(calendar: localeCal, timezone: localeCal.timeZone, locale: localeCal.locale ?? .current)
let bounds = BudgetCalendar.monthBounds(year: 2026, month: 5, region: region)
```

(and import SwiftDate).

Run **⌘U** → **PASS**.

- [ ] **Step 4: Commit *(you run)***

```bash
git commit -am "feat(budget): BudgetCalendar façade + YearMonth helpers"
```

---

### Task 4: RecurrenceCalculator — stub + tests (**Isaak implements** `occurrenceCount`)

Canonical behavior (must match SwiftDate stepping + design spec §5):

- Repeated instants equal **`anchor`** then **`anchor` advanced by `Frequency`** forever (conceptually): **day/week** use **`interval` multiples of `.days`** for week use **`7 * interval`** to match §5 wording.
- **month / year**: step with SwiftDate **`DateInRegion + interval.months / .years`**.
- **`archivedAt`:** disallow any occurrence with **`date ≥ archivedAt`** — if skipping forward reaches a disallowed instant before entering the `[window]` return **0** additional hits as appropriate per tests.
- **`scheduleEnd`:** disallow any occurrence with **`date > scheduleEnd`** (**`scheduleEnd` itself is permitted**).
- **`windowStart`…`windowEnd`:** **`BudgetCalendar`** month bounds (**inclusive** `windowEnd`).
- If **`anchor > windowEnd`:** **`0`**.
- Must handle **skewed paycheck months** — see third test (**14-day cadence** in a 31-day month).

**Files**

- Create: `NewBudgetAppTests/RecurrenceCalculatorTests.swift` (**paste entire file — contract**)
- Create: `NewBudgetApp/BusinessLogic/EnumsFrequency.swift` (**or keep path** `Persistence/EnumsFrequency.swift`; target **NewBudgetApp**)
- Create: `NewBudgetApp/BusinessLogic/RecurrenceCalculator.swift` (**stub only** until you replace it)

---

- [ ] **Step A (assistant or pair): Frequency model**

Paste `EnumsFrequency.swift`:

```swift
import Foundation

struct Frequency: Codable, Hashable, Sendable {
  enum Unit: String, Codable, Sendable { case day, week, month, year }
  var unit: Unit
  var interval: Int

  init(unit: Unit, interval: Int) {
    precondition(interval >= 1)
    self.unit = unit
    self.interval = interval
  }
}
```

Commit *(you run)* if you checkpoint before tests.

---

- [ ] **Step B (assistant or pair): XCTest suite — RED before your implementation**

Paste **`RecurrenceCalculatorTests.swift`:**

```swift
import XCTest
import SwiftDate
@testable import NewBudgetApp

final class RecurrenceCalculatorTests: XCTestCase {

  private let regionLA: Region = {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    return Region(calendar: cal, timezone: cal.timeZone, locale: cal.locale ?? .current)
  }()

  func testWeeklyIntervalCountsFiveAnchoredMayFirst2026() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 5
    c.day = 1
    c.hour = 12 // noon avoids DST edge quirks
    let anchor = try XCTUnwrap(c.date)

    let window = BudgetCalendar.monthBounds(year: 2026, month: 5, region: regionLA)
    let freq = Frequency(unit: .week, interval: 1)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: freq,
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: nil,
      archivedAt: nil,
      region: regionLA
    )

    XCTAssertEqual(n, 5) // May 1, 8, 15, 22, 29
  }

  func testArchivedMidMonth_truncatesTrailingOccurrences() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 5
    c.day = 1
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    let window = BudgetCalendar.monthBounds(year: 2026, month: 5, region: regionLA)
    let freq = Frequency(unit: .day, interval: 10)

    c.day = 15
    let archived = try XCTUnwrap(c.date)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: freq,
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: nil,
      archivedAt: archived,
      region: regionLA
    )

    // May 1, 11 counted; May 21 on/after May-15 archive → excluded — only two hits inside window
    XCTAssertEqual(n, 2)
  }

  /// Interesting case: uneven month lengths + non-week-aligned cadence (like “every 14 days”).
  func testFourteenDayCadenceHitsThreeTimesInJuly2026() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 7
    c.day = 3
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    let window = BudgetCalendar.monthBounds(year: 2026, month: 7, region: regionLA)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: Frequency(unit: .day, interval: 14),
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: nil,
      archivedAt: nil,
      region: regionLA
    )

    XCTAssertEqual(n, 3) // Jul 3, Jul 17, Jul 31
  }

  /// `scheduleEnd` is **inclusive** — last paycheck on the cutoff day counts; next hop after does not.
  func testScheduleEndInclusiveAllowsLastPaidDay() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 7
    c.day = 1
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    c.month = 7
    c.day = 22
    c.hour = 23
    c.minute = 59
    let scheduleEnd = try XCTUnwrap(c.date)

    let window = BudgetCalendar.monthBounds(year: 2026, month: 7, region: regionLA)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: Frequency(unit: .day, interval: 7),
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: scheduleEnd,
      archivedAt: nil,
      region: regionLA
    )

    XCTAssertEqual(n, 4) // Jul 1, 8, 15, 22 (Jul 29 after scheduleEnd → out)
  }
}
```

Run **⌘U** → everything **FAILs** counting-related assertions.

---

- [ ] **Step C (stub only — assistant):** `RecurrenceCalculator.swift`

```swift
import Foundation
import SwiftDate

enum RecurrenceCalculator {

  /// **STUB:** Replace with recurrence logic — tests define the contract.
  static func occurrenceCount(
    anchor: Date,
    frequency: Frequency,
    windowStart: Date,
    windowEnd: Date,
    scheduleEnd: Date?,
    archivedAt: Date?,
    region: Region
  ) -> Int {
    // Stub (RED): XCTest expectations fail until you replace this branch.
    _ = (
      anchor,
      frequency,
      windowStart,
      windowEnd,
      scheduleEnd,
      archivedAt,
      region
    )
    return 0
  }

  // Add private `advance` / helpers beside this method once real logic lands.
}
```

Commit *(you run)* as e.g. `test(budget): recurrence contract + RED stub`.

---

- [ ] **Step D (you):** delete the `return 0` stub — implement `occurrenceCount` (+ private helpers) until **⌘U** passes.

- [ ] **Step E (you run git):** e.g. `git commit -am "feat(budget): implement RecurrenceCalculator.occurrenceCount"`

---

### Task 5: RolloverEngine + pure tests

Implements **automatic allocation months** §6 with explicit v1 freeze:

**Rollover policy (commit this comment above the enum)**

- Credits apply only to **`YearMonth` values \(\gt\)** creation month \(\Rightarrow\) first credited month **`==`** `YM(createdAt).next(...)`.
- If `archivedAt` present, forbid credits for **`ym ≥ YM(containing archivedAt)`** calendar month containment rule (instant-level nuance delegated to **`YearMonth` comparison** helper using current calendar semantics).

```swift
// BusinessLogic/RolloverEngine.swift
import Foundation

struct EnvelopeRolloverInput: Sendable {
  var monthlyAllocation: Decimal
  var createdAt: Date
  var archivedAt: Date?
}

enum RolloverEngine {

  /// `true` if automatic credit fires when entering **`ym`**.
  static func shouldCreditMonth(
    _ ym: YearMonth,
    input: EnvelopeRolloverInput,
    calendar: Calendar
  ) -> Bool {
    let creation = YearMonth(containing: input.createdAt, calendar: calendar)
    let earliest = creation.nextMonth(calendar: calendar)
    guard ym >= earliest else {
      return false
    }

    if let archived = input.archivedAt {
      let archYM = YearMonth(containing: archived, calendar: calendar)
      if ym >= archYM {
        return false
      }
    }

    guard input.monthlyAllocation > .zero else { return false }
    return true
  }

  static func creditedBalanceAfterMonths(
    startingBalance balance: Decimal,
    input: EnvelopeRolloverInput,
    months: [YearMonth],
    calendar: Calendar
  ) -> Decimal {
    months.reduce(balance) { acc, ym in
      shouldCreditMonth(ym, input: input, calendar: calendar) ? acc + input.monthlyAllocation : acc
    }
  }
}
```

Paste **`RolloverEngineTests.swift`:**

```swift
import XCTest
@testable import NewBudgetApp

final class RolloverEngineTests: XCTestCase {

  private lazy var utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(secondsFromGMT: 0)!
    return c
  }()

  private func make(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
    var dc = DateComponents()
    dc.calendar = utc
    dc.timeZone = utc.timeZone
    dc.year = y
    dc.month = m
    dc.day = d
    dc.hour = hour
    return utc.date(from: dc)!
  }

  func testCreditsStartMonthAfterCreation() {
    let created = make(2026, 3, 10, hour: 15)

    let input = EnvelopeRolloverInput(monthlyAllocation: 100, createdAt: created, archivedAt: nil)

    let march = YearMonth(year: 2026, month: 3)
    let april = YearMonth(year: 2026, month: 4)

    XCTAssertFalse(RolloverEngine.shouldCreditMonth(march, input: input, calendar: utc))
    XCTAssertTrue(RolloverEngine.shouldCreditMonth(april, input: input, calendar: utc))
  }

  func testTwoExplicitMonthsDoubleAllocation() {
    let created = make(2026, 1, 15)
    let input = EnvelopeRolloverInput(monthlyAllocation: 40, createdAt: created, archivedAt: nil)

    let feb = YearMonth(year: 2026, month: 2)
    let mar = YearMonth(year: 2026, month: 3)

    let newBalance = RolloverEngine.creditedBalanceAfterMonths(
      startingBalance: 5,
      input: input,
      months: [feb, mar],
      calendar: utc
    )

    XCTAssertEqual(newBalance, 85) // 5 + 40 + 40
  }

  func testArchivingBlocksArchiveMonthForward() {
    let created = make(2026, 1, 5)
    let archived = make(2026, 6, 10, hour: 9)

    let input = EnvelopeRolloverInput(monthlyAllocation: 25, createdAt: created, archivedAt: archived)

    let may = YearMonth(year: 2026, month: 5)
    let june = YearMonth(year: 2026, month: 6)
    let july = YearMonth(year: 2026, month: 7)

    XCTAssertTrue(RolloverEngine.shouldCreditMonth(may, input: input, calendar: utc))
    XCTAssertFalse(RolloverEngine.shouldCreditMonth(june, input: input, calendar: utc))
    XCTAssertFalse(RolloverEngine.shouldCreditMonth(july, input: input, calendar: utc))
  }
}
```

- [ ] **Step 1: Apply ** `RolloverEngine.swift`

- [ ] **Step 2: Drop tests · ** ⌘U **→ green**

- [ ] **Step 3: Commit *(you run)***

```bash
git commit -am "feat(budget): rollover month eligibility helpers"
```

### Task 6: EnvelopeMonthReplay + tests

**Files**

- `NewBudgetApp/BusinessLogic/EnvelopeMonthReplay.swift`
- `NewBudgetAppTests/EnvelopeMonthReplayTests.swift`

Paste **`EnvelopeMonthReplay.swift`:**

```swift
import Foundation
import SwiftDate

struct EnvelopeMonthBreakdown: Equatable {
  var opening: Decimal
  var allocated: Decimal
  var spent: Decimal
  var closing: Decimal
}

enum EnvelopeMonthReplay {

  /// Replays from `birth = YM(containing createdAt)` up to-but-excluding **`target`**, accumulating the same
  /// automatic credits/spends enforced by **`RolloverEngine`**. The returned tuple describes **target** alone.
  static func breakdown(
    for target: YearMonth,
    region: Region,
    createdAt: Date,
    archivedAt: Date?,
    monthlyAllocation: Decimal,
    transactions: [(Date, Decimal)],
    initialBalanceSeed: Decimal
  ) -> EnvelopeMonthBreakdown {
    let calendar = region.calendar

    let envelope = EnvelopeRolloverInput(
      monthlyAllocation: monthlyAllocation,
      createdAt: createdAt,
      archivedAt: archivedAt
    )

    let birth = YearMonth(containing: createdAt, calendar: calendar)
    precondition(target >= birth, "Cannot replay earlier than envelope birth month")

    var rolling = initialBalanceSeed

    var cursor = birth
    while cursor < target {
      rolling = Self.closeWholeMonth(
        cursor,
        opening: rolling,
        envelope: envelope,
        monthlyAllocation: monthlyAllocation,
        transactions: transactions,
        region: region
      )

      cursor = cursor.nextMonth(calendar: calendar)
    }

    let openingTarget = rolling
    let allocated = RolloverEngine.shouldCreditMonth(target, input: envelope, calendar: calendar)
      ? monthlyAllocation
      : .zero
    let spent = summarizeMonthSpending(for: target, transactions: transactions, region: region)
    let closing = openingTarget + allocated - spent

    return EnvelopeMonthBreakdown(
      opening: openingTarget,
      allocated: allocated,
      spent: spent,
      closing: closing
    )
  }

  private static func closeWholeMonth(
    _ ym: YearMonth,
    opening: Decimal,
    envelope: EnvelopeRolloverInput,
    monthlyAllocation: Decimal,
    transactions: [(Date, Decimal)],
    region: Region
  ) -> Decimal {
    let calendar = region.calendar

    let allocated = RolloverEngine.shouldCreditMonth(ym, input: envelope, calendar: calendar)
      ? monthlyAllocation
      : .zero

    let spent = summarizeMonthSpending(for: ym, transactions: transactions, region: region)
    return opening + allocated - spent
  }

  private static func summarizeMonthSpending(
    for ym: YearMonth,
    transactions: [(Date, Decimal)],
    region: Region
  ) -> Decimal {
    let window = BudgetCalendar.monthBounds(year: ym.year, month: ym.month, region: region)
    return transactions.reduce(Decimal.zero) { aggregate, tuple in
      guard tuple.0 >= window.start, tuple.0 <= window.end else { return aggregate }
      return aggregate + tuple.1
    }
  }
}
```

`EnvelopeMonthReplayTests.swift`:

```swift
import XCTest
import SwiftDate
@testable import NewBudgetApp

final class EnvelopeMonthReplayTests: XCTestCase {

  private lazy var utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(secondsFromGMT: 0)!
    return c
  }()

  private lazy var region: Region = Region(calendar: utc, timezone: utc.timeZone, locale: .current)

  private func make(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    var dc = DateComponents()
    dc.calendar = utc
    dc.timeZone = utc.timeZone
    dc.year = year
    dc.month = month
    dc.day = day
    dc.hour = hour
    return utc.date(from: dc)!
  }

  func testFebruaryOpeningKeepsJanuarySeedAddsAllocation() {
    let created = make(2026, 1, 15)

    let result = EnvelopeMonthReplay.breakdown(
      for: YearMonth(year: 2026, month: 2),
      region: region,
      createdAt: created,
      archivedAt: nil,
      monthlyAllocation: 100,
      transactions: [],
      initialBalanceSeed: 10
    )

    XCTAssertEqual(result.opening, 10)
    XCTAssertEqual(result.allocated, 100)
    XCTAssertEqual(result.spent, 0)
    XCTAssertEqual(result.closing, 110)
  }

  func testMarchBalancesAfterFebruaryCreditAndSpend() {
    let created = make(2026, 1, 10)
    let februarySpend = make(2026, 2, 18)

    let breakdown = EnvelopeMonthReplay.breakdown(
      for: YearMonth(year: 2026, month: 3),
      region: region,
      createdAt: created,
      archivedAt: nil,
      monthlyAllocation: 50,
      transactions: [(februarySpend, 25)],
      initialBalanceSeed: 0
    )

    XCTAssertEqual(breakdown.opening, 25)
    XCTAssertEqual(breakdown.allocated, 50)
    XCTAssertEqual(breakdown.spent, 0)
    XCTAssertEqual(breakdown.closing, 75)
  }

  func testMarchSubtractsSpendHappeningInsideMarch() {
    let created = make(2026, 2, 15)
    let spend = make(2026, 3, 9)

    let breakdown = EnvelopeMonthReplay.breakdown(
      for: YearMonth(year: 2026, month: 3),
      region: region,
      createdAt: created,
      archivedAt: nil,
      monthlyAllocation: 40,
      transactions: [(spend, 37)],
      initialBalanceSeed: 0
    )

    XCTAssertEqual(breakdown.opening, 0)
    XCTAssertEqual(breakdown.allocated, 40)
    XCTAssertEqual(breakdown.spent, 37)
    XCTAssertEqual(breakdown.closing, 3)
  }

}
```

- [ ] Apply sources + tests → **⌘U**
- [ ] Commit *(you run)*

---

### Task 7: MonthlyDashboardSummary + tests

**Blocked until:** Task 4 recurrence tests **`⌘U` green** (real `occurrenceCount`, not the `return 0` stub).

Aggregates top-level numbers for Dashboard & History summaries using:

- recurrence counts × amount for **`RecurringItem`** DTO clones
- `OneOffIncome` inside month boundary
- sum envelope planned allocations §5

Expose:

```swift
struct RecurringTransaction {
  var name: String
  var amount: Decimal
  var kind: RecurringKind // keep `RecurringKind` in a standalone `Enums/RecurringKind.swift`
  var anchor: Date
  var frequency: Frequency
  var scheduleEnd: Date?
  var archivedAt: Date?
}

struct MonthlyDashboardSummary: Equatable {
  var recurringIncome: Decimal
  var recurringExpense: Decimal
  var oneOffIncome: Decimal
  var envelopePlans: Decimal
  var expectedIncome: Decimal { recurringIncome + oneOffIncome }
  var expectedOutgoing: Decimal { recurringExpense + envelopePlans }
  var surplus: Decimal { expectedIncome - expectedOutgoing }
}

enum MonthlyDashboardSummaryCalculator {
  static func summarize(
    yearMonth: YearMonth,
    region: Region,
    recurring: [RecurringTransaction],
    oneOffs: [(receivedAt: Date, amount: Decimal)],
    envelopes: [(createdAt: Date, archivedAt: Date?, monthlyAllocation: Decimal)]
  ) -> MonthlyDashboardSummary {
    let calendar = region.calendar
    let window = BudgetCalendar.monthBounds(year: yearMonth.year, month: yearMonth.month, region: region)

    var recurringIncome = Decimal.zero
    var recurringExpense = Decimal.zero

    for item in recurring {
      let hits = RecurrenceCalculator.occurrenceCount(
        anchor: item.anchor,
        frequency: item.frequency,
        windowStart: window.start,
        windowEnd: window.end,
        scheduleEnd: item.scheduleEnd,
        archivedAt: item.archivedAt,
        region: region
      )

      let magnitude = item.amount * Decimal(hits)
      switch item.kind {
      case .income: recurringIncome += magnitude
      case .expense: recurringExpense += magnitude
      }
    }

    let oneOffIncome = oneOffs.reduce(Decimal.zero) { acc, tuple in
      let ym = YearMonth(containing: tuple.receivedAt, calendar: calendar)
      guard ym == yearMonth else { return acc }
      return acc + tuple.amount
    }

    let envelopePlans = envelopes.reduce(Decimal.zero) { acc, envelope in
      let createdYM = YearMonth(containing: envelope.createdAt, calendar: calendar)
      let active: Bool = {
        guard yearMonth.year > createdYM.year ||
                (yearMonth.year == createdYM.year && yearMonth.month >= createdYM.month)
        else {
          return false
        }

        if let archived = envelope.archivedAt {
          let archivedYM = YearMonth(containing: archived, calendar: calendar)
          guard yearMonth.year < archivedYM.year ||
                  (yearMonth.year == archivedYM.year && yearMonth.month <= archivedYM.month)
          else {
            return false
          }
        }

        return true
      }()

      return active ? acc + envelope.monthlyAllocation : acc
    }

    return MonthlyDashboardSummary(
      recurringIncome: recurringIncome,
      recurringExpense: recurringExpense,
      oneOffIncome: oneOffIncome,
      envelopePlans: envelopePlans
    )
  }
}
```

`MonthlyDashboardSummaryTests.swift`:

```swift
import XCTest
import SwiftDate
@testable import NewBudgetApp

final class MonthlyDashboardSummaryTests: XCTestCase {

  private lazy var region: Region = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return Region(calendar: calendar, timezone: calendar.timeZone, locale: .current)
  }()

  func testHappyPathTotals() throws {
    var dc = DateComponents()
    dc.calendar = region.calendar
    dc.timeZone = region.timeZone
    dc.year = 2026
    dc.month = 7
    dc.day = 1
    dc.hour = 12
    let anchor = try XCTUnwrap(dc.date)

    let windowYM = YearMonth(year: 2026, month: 7)

    let recurringExpense = RecurringTransaction(
      name: "Rent-like",
      amount: 900,
      kind: .expense,
      anchor: anchor,
      frequency: Frequency(unit: .month, interval: 1),
      scheduleEnd: nil,
      archivedAt: nil
    )

    let recurringIncome = RecurringTransaction(
      name: "Pay",
      amount: 1_250,
      kind: .income,
      anchor: anchor,
      frequency: Frequency(unit: .month, interval: 1),
      scheduleEnd: nil,
      archivedAt: nil
    )

    dc.day = 20
    let bonusDate = try XCTUnwrap(dc.date)

    dc.day = 1
    dc.month = 6
    let envCreatedJune = try XCTUnwrap(dc.date)

    let summary = MonthlyDashboardSummaryCalculator.summarize(
      yearMonth: windowYM,
      region: region,
      recurring: [recurringExpense, recurringIncome],
      oneOffs: [(receivedAt: bonusDate, amount: 350)],
      envelopes: [(createdAt: envCreatedJune, archivedAt: nil, monthlyAllocation: 400)]
    )

    XCTAssertEqual(summary.recurringExpense, 900)
    XCTAssertEqual(summary.recurringIncome, 1250)
    XCTAssertEqual(summary.oneOffIncome, 350)
    XCTAssertEqual(summary.envelopePlans, 400)
    XCTAssertEqual(summary.surplus, 350 + 1250 - 900 - 400)
  }
}
```

- [ ] Paste production enum + XCTest · **⌘U**
- [ ] Commit *(you run)*

---

### Task 8: SwiftData model layer

Paste `@Model` types exactly per spec §4 into Persistence files; share **`Frequency`** + **`RecurringKind`** — move enums from `EnumsFrequency.swift` and add:

```swift
import SwiftData

enum RecurringKind: String, Codable {
  case expense, income
}
```

Relationships:

```swift
@Relationship(deleteRule: .cascade, inverse: \EnvelopeTransaction.envelope)
var transactions: [EnvelopeTransaction]
```

Ensure property names camelCase match BusinessLogic bridging initializers (`toCalculationInput()` extensions in `Stores/BudgetStore.swift` recommended).

**Tests:** lightweight in-memory **`ModelContainer`** compile smoke inside `BudgetStore` tests optional—skip UI.

- [ ] **Commit *(you run)***

---

### Task 9: App persistence container + rollover UserDefaults bridging

Implementation notes:

```swift
@main
struct NewBudgetAppApp: App {
  var sharedModelContainer: ModelContainer = AppPersistentContainer.make()
  @Environment(\.scenePhase) private var scenePhase
  var body: some Scene {
    WindowGroup {
      RootTabView()
        .modelContainer(sharedModelContainer)
        .onAppear { performCatchUp(sharedModelContainer) }
        .onChange(of: scenePhase) { _, phase in
          if phase == .active {
            performCatchUp(sharedModelContainer)
          }
        }
    }
  }

  private func performCatchUp(_ container: ModelContainer) {
    // fetch envelopes, decode last rollover via RolloverUserDefaults, mutate balances using RolloverEngine
  }
}
```

`RolloverUserDefaults`:

```swift
enum RolloverUserDefaults {
  private static let key = "budget.lastCompletedRolloverYearMonth"

  static func load(calendar: Calendar) -> YearMonth? { /* yyyy-MM decode */ mutating helpers */ }
}
```

Persist **completed** rollover month (**not upcoming**) after successful transactional save.

Wrap saves in **`ModelContext`** `try container.mainContext.transaction { }` batches.

**Spec tie-in §6** rollover ordering & error isolation per envelope **`do/catch`**.

- [ ] **Commit *(you run)***

---

### Task 10: BudgetStore bridging layer

Observable helper:

```swift
@Observable
final class BudgetStore {
  func dashboardSummary(selection: YearMonth) -> MonthlyDashboardSummary
  func history(for selection: YearMonth) -> [(EnvelopeMonthBreakdown, name: String)] // tighten tuple type
}
```

Pull SwiftData **`FetchDescriptor`** objects, map to structs, funnel through calculators.

Include API:

```swift
func deleteAll() throws // Settings wipe ModelContext
```

No SwiftUI imports.

Expose methods called by Views (`addEnvelope`, …) **inside** Views using `@Environment(\.modelContext)` OR fold into `BudgetStore` with injected context—pick one direction and stay consistent (**recommended:** `@Observable`/`@MainActor` coordinator struct `BudgetCoordinator` retaining `modelContext`). Keep files <200 LOC by splitting mutations vs queries.

- [ ] **Commit *(you run)***

---

### Task 11: SwiftUI shells — RootTabView, Dashboard skeleton

Wire **TabView** + placeholder child views verifying navigation.

Toolbar **Add Menu** placeholders.

Inject shared **`BudgetCoordinator`** `.environment(...)`.

Accessibility labels on FAB menu items.

- [ ] **Commit *(you run)***

---

### Task 12: Implement DashboardView

Bind `@Query`** **for envelopes / recurring / one-offs with sort descriptors.

Month picker binds `selection: YearMonth` state stored `@AppStorage`** optional.

Sections per spec UX §3 pulling numbers from **`BudgetCoordinator.dashboardSummary`** and per-envelope **`balance` / progress** \(spent/month / allocation\) using clipped txns aggregated via fetch or reducer.

Reuse `CurrencyFormatting` applying `FloatingDecimalFormatStyle`/`Decimal.FormatStyle`** iOS17.

- [ ] **Commit *(you run)***

---

### Task 13: Sheets + detail flows

Implement each SwiftUI sheet with validation rules §9.

**AddExpenseSheet** updates both SwiftData **transaction** + **`envelope.balance -= amount`**.

**AddRecurringSheet** segmented control **expense/income**.

Dismiss on success with `dismiss()`.

- [ ] **Commit *(you run)***

---

### Task 14: HistoryView read-only

Use same month navigation.

List each envelope row with opening/allocated/spent/closing from **`EnvelopeMonthReplay`**.

No edit controls.

- [ ] **Commit *(you run)***

---

### Task 15: SettingsView destructive reset

```swift
Button("Delete All Local Data", role: .destructive) { showConfirm = true }
```

On confirm: `try budgetCoordinator.deleteAll()` + reset `RolloverUserDefaults`.

- [ ] **Commit *(you run)***

---

### Task 16: Manual QA script (no UI tests v1)

Checklist (tick before App Store personal install):

- [ ] Fresh install: empty states show.
- [ ] Add envelope + recurring + one-off + expense updates summary numbers live.
- [ ] Change device date / fly month boundary — balances credit extra allocation when reopening **active** foreground.
- [ ] Archived envelope stops rollover next month boundary.
- [ ] Delete all clears data **and** last rollover sentinel.

Paste results into Notes.

---

## Plan self-review (author)

**1. Spec coverage mapping**

| Spec section | Covered by tasks |
| --- | --- |
| Tabs + Dashboard UX | Tasks 11–13 |
| History replay | Tasks 6, 14 |
| Rollover | Tasks 5, 9 |
| Recurrence occurrences | Tasks 4 (**you**: `occurrenceCount`), 7 |
| Data models | Task 8 |
| SwiftDate mandate | Tasks 3–4 façade + recurrence |
| Settings wipe | Task 15 |
| Non-goals (out of scope) | Not planned |

**Gaps consciously deferred post-v1**

- Charts, sync, widgets (explicit non-goals).
- Fancy envelope color picker UX — optional.

**2. Collaboration / TDD handoff sanity**

- `RecurrenceCalculator.occurrenceCount` ships as **`return 0` RED stub** plus full tests **before** you implement.
- Tear out `return 0` before trusting Task 7 numbers.

**3. Placeholder scan**

- Confirm no accidental second implementation slipped into **`RecurrenceCalculator.swift`** while landing tests.
- Align **creation-month allocation policy** wording between **Task 5** tests and product expectations.

**4. Type consistency checklist**

```text
Frequency     → shared codable enum (Persistence + BusinessLogic)
RecurringKind → shared string enum
YearMonth     → BusinessLogic primitive used across rollover + summary + replay
MonthlyDashboardSummary.surplus naming consistent with UI label "Surplus"
```

---

## Execution handoff

**Plan saved to **`docs/superpowers/plans/2026-05-06-ios-budget-app-implementation-plan.md`**. Two execution options:**

1. **Subagent-driven (recommended)** — dispatch fresh sub-agent per numbered task · review checkpoints after BusinessLogic milestones (Tasks 3–7) before SwiftData/UI.

2. **Inline execution** — walk tasks sequentially here with **executing-plans** skill checkpoints.

Which approach do you want?

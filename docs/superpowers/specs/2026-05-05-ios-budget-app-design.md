# iOS Budget App — Design Spec

**Date:** 2026-05-05  
**Repository:** `/Users/isaak/Local System/Super Code/Git/new budget app` (canonical copy of this spec)  
**Status:** Approved for implementation planning  
**Audience:** Sole developer (personal use)  
**Stack:** Swift 6, SwiftUI, SwiftData, iPhone only, iOS 17+, local persistence only  

---

## 1. Goals

Build a personal iOS budgeting app that answers, for any calendar month:

- How much income to expect (recurring + one-off).
- How much outgoing to expect (recurring bills + envelope **plans**).
- Remaining surplus or deficit (“expected”).
- Per-envelope rolled balance plus spend vs allocation for tracked variable spending.

Users create **envelopes on the fly** (e.g. Groceries $400/mo, Travel $500/mo). **Recurring expenses** (rent, bills, gas subscriptions) contribute to expected outgoing without logging every payment. Users **log envelope transactions only** for variable spending against envelopes.

---

## 2. Non-goals (v1)

- iCloud / multi-device sync, export/import backup flows.
- Bank linking, multi-currency accounts, institution model.
- iPad/Mac, widgets, notifications, Face ID, charts/analytics dashboards.
- Full double-entry bookkeeping, split transactions, attachments, OCR.

---

## 3. UX / Information architecture

**Navigation:** `TabView` with three tabs.

1. **Dashboard** — Single scrollable screen (Approach A):
   - Month control (month + year only).
   - Summary card: expected income vs expected outgoing vs surplus/deficit (see §5).
   - Sections: Envelopes, Recurring (expenses / income buckets), One-off incomes in month.
   - **Toolbar trailing `Menu` “Add”** with: Envelope, Recurring, Expense (pick envelope), One-off income.
   - Tap envelope → detail: transactions list, add expense, edit envelope, archive.
   - Tap recurring → edit sheet.

2. **History** — Same month picker, optimized for paging backward (e.g. prior/next arrows). Read-only recap for selected month \(M\): dashboard-style summary plus per-envelope **opening / allocation in \(M\) / spent in \(M\) / closing** (see §6).

3. **Settings** — Minimal: destructive “delete all local data” with confirmation (optional convenience). Currency formatting follows **system locale**.

**Lifecycle:** On `scenePhase == .active` and `onAppear`, run rollover catch-up (§6) before reading balances.

---

## 4. Data model (SwiftData)

Money uses **`Decimal`**, never `Double`. Store design-time colors as `String` (hex).

### `Envelope`

| Field | Description |
| ----- | ----------- |
| `id: UUID` | Primary identity |
| `name: String` | User label |
| `monthlyAllocation: Decimal` | Planned cap per rollover month |
| `balance: Decimal` | Rolling available balance after allocations and spends |
| `colorHex: String` | Accent for UI |
| `createdAt: Date` | Creation instant |
| `archivedAt: Date?` | Soft-delete |
| `transactions` | Cascade to `EnvelopeTransaction` |

### `EnvelopeTransaction`

| Field | Description |
| ----- | ----------- |
| `id: UUID` | |
| `amount: Decimal` | Positive spend; negative for refund/correction (v1) |
| `note: String?` | |
| `occurredAt: Date` | |
| `envelope` | Inverse relationship |

### `RecurringItem` (expense and income unified)

| Field | Description |
| ----- | ----------- |
| `id: UUID` | |
| `name: String` | |
| `amount: Decimal` | Always stored positive |
| `kind: RecurringKind` | `.expense` \| `.income` |
| `frequency: Frequency` | See below |
| `startDate: Date` | Anchor for recurrence |
| `endDate: Date?` | nil = ongoing |
| `createdAt: Date` | |
| `archivedAt: Date?` | |

`enum RecurringKind: String, Codable { case expense, income }`

`struct Frequency: Codable, Hashable`  

- `unit: enum { day, week, month, year }`
- `interval: Int` (≥ 1) — every *N* units from anchor stepping forward  

No per-transaction ledger for recurring items in v1; contribution is purely computed from recurrence (§5).

### `OneOffIncome`

| Field | Description |
| ----- | ----------- |
| `id: UUID` | |
| `name: String` | |
| `amount: Decimal` | |
| `receivedAt: Date` | Pins to calendar month |

### App bookkeeping (non-SwiftData)

- `UserDefaults` key for **last completed global rollover month** (`yyyy-MM`) so skipped calendar months reconcile on next launch.

---

## 5. Computation rules

Uses **SwiftDate-backed helpers** exclusively for date math (§7). Views and stores do **not** call `Calendar` arithmetic ad hoc.

### Active entities in month \(M\)

Month bounds **`monthStart(M)`** / **`monthEnd(M)`** always come from the **`BusinessLogic`** SwiftDate façade (viewer locale = system initially).

#### `RecurringItem` temporal overlap with \(M\)

An item **may** produce occurrences in \(M\) only if:

1. `startDate ≤ monthEnd(M)`; and  
2. `endDate == nil ∨ endDate ≥ monthStart(M)` (schedule intersects \(M\) at least one day).

#### `RecurringItem` archived-at filtering (contribution sums)

While generating occurrences clipped to **`endDate`**, also clip to **`archivedAt`** when set: **no occurrences on or after `archivedAt`**. Items with `archivedAt ≤ monthStart(M)` contribute **no** recurrence amount to \(M\).

(In **History** replay, occurrences that really happened earlier in \(M\) before archival still behave per the preceding sentence—replay tests lock this nuance down.)

#### `Envelope` eligibility for summaries in \(M\)

Treat an envelope as **present for UI / aggregates in \(M\)** iff `createdAt ≤ monthEnd(M)` **and** `(archivedAt == nil ∨ archivedAt ≥ monthStart(M))`.

**Allocation crediting inside rollover** (when `balance += monthlyAllocation`) honors the stricter archival rules spelled out in §6—implement + unit-test boundary cases (“archived mid-year”, etc.).

### Recurring contribution in \(M\)

For each **`RecurringItem`** satisfying the temporal + archival rules above, count **occurrences** whose scheduled instants fall inside \([\,monthStart(M)\,...\,\,monthEnd(M)\,]\). Step forward from `startDate` using `frequency`; respect both `endDate` and **`archivedAt`** clipping boundaries.

Contribution = **`occurrences × amount`**.

### Dashboard summary for \(M\)

- **Planned envelope spend:** ∑ `monthlyAllocation` across envelopes counted active for \(M\).
- **Recurring expense sum:** ∑ contributions for `.expense`.
- **Recurring income sum:** ∑ contributions for `.income`.
- **One-off incomes:** ∑ `OneOffIncome` with `receivedAt` in \(M\).

**Expected total outgoing:** `recurringExpensesSum + envelopePlannedSum`.

**Expected income:** `recurringIncomeSum + oneOffSum`.

**Expected surplus:** `expectedIncome − expectedTotalOutgoing`.

### Envelope spend in \(M\)

∑ **`amount`** over transactions with **`occurredAt` ∈ \(M\)** — positive entries increase spend totals, **negative amounts** (refund/correction) reduce them.

### Stored balance mutation

On **expense saved:** `envelope.balance -= amount` (refund adjusts per sign).

---

## 6. Rollover and history reconstruction

### Rollover (all envelopes, user choice **b** — rollover for every envelope)

Stored `balance` is authoritative **now**. Calendar month rollover (lazy):

For each envelope that should receive funds in skipped months sequentially from `LastRolloverMonth + 1` through current month:

`balance += monthlyAllocation`

Archived envelopes stop receiving allocations **after** their archive month rule (implement + test precisely).

Persist `LastRolloverMonth` after success.

Runs on foreground / appear; tolerate partial failure per envelope without corrupting unrelated rows (log + alert).

### History month breakdown (replay)

For each envelope and calendar month \(M\), derive:

- Opening balance start of \(M\)
- `+allocation` credited in \(M\)
- `−spent` during \(M\)
- Closing balance end of \(M\)

Compute by **replay** from envelope creation forward through \(M\) (acceptable cost for personal data volume). Replay uses the same rollover rules as live app and SwiftDate façade for inclusivity boundaries.

History tab is **read-only**; editing requires returning to Dashboard for current/month context.

---

## 7. Date and time dependency

**Mandatory:** Integrate **`SwiftDate`** via Swift Package Manager (pin version in Xcode).

### Rules

- **All date math** (month start/end, interval stepping for recurrence occurrence counting, multi-month rollover iteration, inclusivity comparisons) flows through **`BusinessLogic`** façade types — e.g. `BudgetCalendar` / `BudgetRecurrence` — implemented with **SwiftDate** (and optionally its recurrence APIs if mapping from `Frequency` is clean).
- **No** duplicated `Calendar.current.date(byAdding:…)`/`DateComponents` logic in Views or Stores.
- **Boundary:** Persist `Foundation.Date` only. Convert at Persistence ↔ BusinessLogic boundaries.
- **`DatePicker` / SwiftUI**: framework-driven; normalization after selection still passes through façade.

During implementation: if SwiftDate recurrence does not cleanly express `Frequency`, use SwiftDate for core calendar math plus a narrowly scoped recurrence iterator—still encapsulated in **`BusinessLogic`**, heavily unit-tested—not hand-rolled snippets in feature code.

---

## 8. Project structure (conceptual folders)

Swift files inside app target grouped as:

```
Persistence/Models/

BusinessLogic/
  BudgetCalendar.swift          // SwiftDate façade: month intervals, inclusivity
  RecurrenceCalculator.swift    // occurrence counts / iteration
  RolloverService.swift
  EnvelopeReplay.swift
  MonthlySummary.swift            // structs for UI summaries

Features/
  RootTabView.swift
  Dashboard/*
  History/*
  Settings/*
  Sheets/*

Shared/
  CurrencyFormatting.swift

Tests/
  BusinessLogic/*Tests.swift
```

**Dependency rule:** `Features` → `BusinessLogic`, `Persistence`. `BusinessLogic` **must not** import SwiftUI.

---

## 9. Error handling & validation

Validate on save:

- Positive amounts except explicit refund (negative envelope txn).
- `frequency.interval ≥ 1`
- Non-empty trimmed names.
- When both set: `endDate ≥ startDate`.

Persist failures surface as **`alert` + `Logger`** entries.

---

## 10. Testing strategy

Focus on **`BusinessLogic`** unit tests (`XCTest` or Swift Testing per template):

- Occurrence fixtures: biweekly/long-month variance, irregular `interval`, `endDate` clipping.
- Multi-month rollover with skipped app opens.
- Archival stops allocations.
- Replay-derived envelope stats match handcrafted scenarios.

No UI automation in v1. SwiftUI previews use in-memory `ModelContainer`.

---

## 11. Self-review checklist (author)

| Check | Status |
| ----- | ------ |
| No `TBD` scope holes for v1 | OK |
| Data model aligns with rollover + replay narrative | OK |
| Surplus formula explicit | OK |
| Date math outsourced to SPM + façade | OK |
| Personal scope not bloated into product | OK |

---

## 12. Open iteration notes

Dashboard layout (“Approach A”) is intentional but **eligible for iterative polish** once running (spacing, typography, condensed summary). Behavioral contracts in §5–7 should change only via updated spec commits.

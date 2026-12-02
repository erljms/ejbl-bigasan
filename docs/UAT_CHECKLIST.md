# EJBL Bigasan — User Acceptance Testing (UAT) Suite & Scorecard

**Project:** EJBL: An Integrated Sales, Expense Tracking, Basic Bookkeeping, and FIFO Inventory Management System for EJBL Bigasan  
**Store Location:** Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal, 1860  
**Target Environments:**
- **Android APK (Release):** `app-release.apk` (installed on staff/owner Android phone)
- **Web PWA (Vercel Production):** `https://<your-vercel-app>.vercel.app` (installed via Chrome/Edge "Install App" or Safari "Add to Home Screen")
- **Live Shared Backend:** Supabase PostgreSQL (`kethuvbugykkazolcxme.supabase.co`)

---

## Pre-Test Setup Checklist

- [ ] Install rebuilt `app-release.apk` (no demo shortcuts) on the Android test phone.
- [ ] Open the live Vercel Web PWA URL on desktop or mobile browser and install it to Home Screen / Desktop (`Install EJBL Bigasan`).
- [ ] Prepare live Supabase Auth credentials for the 3 RBAC roles:
  - **Admin / Business Owner** (`admin`)
  - **Manager** (`manager`) — optional if testing with separate manager login
  - **Staff / Delivery Helper** (`staff`)
- [ ] Record starting Stock Kg, Cash Box balance, and GCash/Online balance before running mutations.

---

## Test Suite 1 — Auth Lock, RBAC & Real-Time Cross-Platform Sync (APK ↔ Web PWA)

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-1.1 | **Zero Demo Shortcuts** | Launch app on a fresh session (signed out). Inspect Login screen. | Only email/password form, `Forgot password?`, and `Sign in →` appear. **NO** `Quick demo access` or instant role buttons exist. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-1.2 | **Login Validation** | Tap `Sign in →` with empty email, malformed email, or wrong password. | Clear inline error message stays on Login screen; app never enters `MainShellScreen`. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-1.3 | **Owner Login & Full Nav** | Sign in with Admin/Owner email & password. Inspect bottom navigation bar & Profile. | Logs in cleanly via Supabase Auth. All 5 tabs visible (`Log`, `Inventory`, `Records`, `Books`, `Profile`). **NO** `Switch Role` button in Profile. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-1.4 | **Staff RBAC Lock** | Sign out and sign in as `staff` (delivery helper). Inspect navigation & POS buttons. | Only `Log`, `Inventory`, `Profile` tabs visible (`Records` and `Books` hidden). `Override price` and `Void` controls disabled/blocked. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-1.5 | **APK → Web PWA Live Sync** | On Android APK (Owner), create a Walk-in Cash Sale (`SI`, 1 kg Sinandomeng). Next, open/refresh the Vercel Web PWA signed in as Owner. | The exact new sale, generated invoice number, updated cash balance, and reduced stock kg appear identically on the Web PWA. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |

---

## Test Suite 2 — FIFO Stock Intake & Auto-COGS (`receive_stock`)

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-2.1 | **Receive New FIFO Batch** | Go to `Inventory` → tap `Receive Stock`. Select a rice variety, enter quantity (kg), unit cost/kg, supplier, and payment method (`cash`). Submit. | New active batch appears under that variety ordered oldest-first; `current_stock_kg` increases accurately. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-2.2 | **Auto-COGS Expense & CDJ** | Open `Records` and `Books → CDJ` after UAT-2.1. | An automatic `COGS` expense (`qty × unit_cost`) and corresponding Cash Disbursements Journal (`CDJ`) entry are posted without manual entry. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |

---

## Test Suite 3 — Log In POS (`SI` vs `NSI`, Payment Methods, Low-Stock Alert)

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-3.1 | **Receipted Sale (`SI`)** | On `Log → Add Sales`, record an `SI` sale via `Cash` or `GCash` and save. | Sale saves with `SI` number, FIFO batch deduction executes oldest-first, Cashbook updates, and `CRJ` + `GL` BIR entries auto-post. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-3.2 | **Non-Receipted Sale (`NSI`)** | On `Log → Add Sales`, switch invoice type to `NSI` and save a sale. | Sale saves with `NSI` number, FIFO stock & Cashbook update, and **NO** BIR `CRJ`/`GL` entry is posted (`SI`-only rule). | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-3.3 | **Low-Stock Reorder Alert** | Check a variety whose remaining kg falls below its `ordering_point_kg` (e.g., after a large sale or low stock). | Low-stock warning badge/bell alert displays clearly on `Inventory` and `Log`. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |

---

## Test Suite 4 — B2B Consignment Delivery & Collection

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-4.1 | **Record Consignment Delivery** | On `Log → Add Sales`, select `SI` + delivery, toggle `Consignment sale`, pick client (e.g., `GA-RA-HE Carinderia`), and save. | Sale saves as `unpaid` (`payment_status`), client's total AR balance increases by the order total, and `GJ` / `GL` AR entries post (cash balance unchanged). | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-4.2 | **Partial/Full AR Collection** | In `Records → Consignment`, tap `Collect Payment` for the client, enter partial or full amount + method (`GCash`/`Cash`) + reference no. Submit. | Client AR balance reduces accurately, payment records against oldest open invoice, Cashbook/GCash balance increases, and `CRJ` reflects the collection. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |

---

## Test Suite 5 — Void/Cancel with FIFO Restoration & Immutable Audit Log

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-5.1 | **Void Active Sale (`Owner/Manager`)** | Locate an active sale created in UAT-3.x, tap `Void`, enter a valid reason (e.g. `"Customer cancelled before pickup"`), confirm. | Sale marks as `voided` (never deleted), deducted kg restores back into the exact FIFO `stock_batches`, cash/GCash box reverses, BIR reversal entry posts (if `SI`), and `void_audit_logs` stores the immutable snapshot. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-5.2 | **Void Regular Expense** | Record a small `FUEL` or `SUPPLIES` expense, then void it with a valid reason. | Expense marks `voided`, Cash/GCash balance restores, reversal posts to `CDJ`/`GL`, and `void_audit_logs` records the action. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-5.3 | **Auto-COGS Expense Guard** | Attempt to create or void a manual `COGS` restock expense improperly (if exposed). | Backend rejects manual `COGS` expense creation cleanly via Supabase Migration `004` guardrails. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |

---

## Test Suite 6 — EOD Cash Reconciliation, Capital/Drawings & BIR PDF Export

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-6.1 | **EOD Cash Box Reconciliation** | In `Records`, enter physical counted Cash Box amount + optional notes and save reconciliation. | Record upserts cleanly into `daily_cash_reconciliations` for today (Asia/Manila date) and shows variance (`counted - expected`). | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-6.2 | **Capital Contribution & Withdrawal** | Open `Books → Capital`, add an Owner Capital Contribution, then add a Personal Withdrawal. | Contributions post via `record_capital_entry` and withdrawals post via `PERSONAL_WITHDRAWAL`; totals and Capital ledger update accurately across both APK and Web PWA. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-6.3 | **BIR Books PDF Export** | In `Books`, select a book (`CRJ`, `CDJ`, `GJ`, `GL`, or `Capital`) and trigger PDF export/print preview. | Clean BIR-aligned printable report renders without crash on both Android and Web PWA browser print/download dialog. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |

---

## Test Suite 7 — Input Validation & Web PWA Install Verification

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes |
|---|---|---|---|---|---|---|
| UAT-7.1 | **Anti-Gibberish / Profanity Validation** | Attempt to submit gibberish (e.g., `"asdfasdf"`, `"zzzzzz"`) or invalid text in client/expense/variety name fields. | `InputValidator` blocks submission with clear inline validation feedback. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | |
| UAT-7.2 | **PWA Install & Launch (`Standalone`)** | Install Web PWA from Chrome/Edge address bar (or iOS Safari Share → Add to Home Screen) and launch from desktop/home icon. | Launches in standalone app window with EJBL Bigasan icon (`#2C5E2E` theme color), zero browser 404 console errors for `manifest.json` or `icons/*.png`. | N/A | [ ] Pass / [ ] Fail | |

---

## UAT Sign-Off Summary

| Role / Reviewer | Name | Environment Tested | Date Tested | Overall Verdict | Signature / Remarks |
|---|---|---|---|---|---|
| **Business Owner (End User)** | | [ ] APK  [ ] Web PWA | | [ ] Approved / [ ] Rework | |
| **Capstone Backend Lead** | Earl James Benagua | [ ] APK  [ ] Web PWA | | [ ] Approved / [ ] Rework | |
| **Capstone Lead / QA** | | [ ] APK  [ ] Web PWA | | [ ] Approved / [ ] Rework | |

### Defect / Issue Log (If Any)
| Ticket # | UAT ID | Platform (APK / PWA) | Description of Issue | Severity | Status |
|---|---|---|---|---|---|
| | | | | | |

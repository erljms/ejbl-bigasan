# EJBL Bigasan — User Acceptance Testing (UAT) Suite & Scorecard

**Project:** EJBL: An Integrated Sales, Expense Tracking, Basic Bookkeeping, and FIFO Inventory Management System for EJBL Bigasan  
**Store Location:** Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal, 1860  
**Target Environments:**
- **Android APK (Release):** `app-release.apk` (`56.2 MB`, built from commit `2c62c01` — demo-free + expense void + Combo A 30-day velocity)
- **Web PWA (Vercel Production):** `https://ejbl-bigasan.vercel.app` (deployed via GitHub Actions CI on `main`, verified at commit `2c62c01`)
- **Live Shared Backend:** Supabase PostgreSQL (`kethuvbugykkazolcxme.supabase.co`, seeded with `supabase/seeds/002_import_excel_snapshot.sql`)
- **Web PWA Automated Live QA Run Dates:** December 2, 2026 (`Suites 1–7` pre-import mutations + `Suite 8` post-import verification under `Business Owner` authenticated session)

---

## Pre-Test Setup Checklist

- [ ] Install rebuilt `app-release.apk` (no demo shortcuts) on the Android test phone.
- [x] Deploy live Vercel Web PWA (`https://ejbl-bigasan.vercel.app`) with valid `manifest.json`, PWA icons, and `flutter_bootstrap.js`.
- [ ] Prepare live Supabase Auth credentials for the 3 RBAC roles:
  - **Admin / Business Owner** (`admin`) — *Tested live on Web PWA (Dec 2, 2026)*
  - **Manager** (`manager`) — *optional if testing with separate manager login*
  - **Staff / Delivery Helper** (`staff`) — *Pending on-device/browser Staff test (`UAT-1.4`)*
- [x] Record starting Stock Kg (`BP BUCO PANDAN: 98 kg`), Cash Box balance (`₱300.00`), and GCash/Online balance (`-₱4,304.80`) before running Web PWA mutations.

---

## Test Suite 1 — Auth Lock, RBAC & Real-Time Cross-Platform Sync (APK ↔ Web PWA)

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-1.1 | **Zero Demo Shortcuts** | Launch app on a fresh session (signed out). Inspect Login screen. | Only email/password form, `Forgot password?`, and `Sign in →` appear. **NO** `Quick demo access` or instant role buttons exist. | [ ] Pass / [ ] Fail | [x] Pass | Verified live at `https://ejbl-bigasan.vercel.app`; zero demo buttons or `Switch Role` UI. |
| UAT-1.2 | **Login Validation** | Tap `Sign in →` with empty email, malformed email, or wrong password. | Clear inline error message stays on Login screen; app never enters `MainShellScreen`. | [ ] Pass / [ ] Fail | [x] Pass | Verified empty submit (`Email address is required.`) & `notanemail` (`Email must include "@" and "."`). |
| UAT-1.3 | **Owner Login & Full Nav** | Sign in with Admin/Owner email & password. Inspect bottom navigation bar & Profile. | Logs in cleanly via Supabase Auth. All 5 tabs visible (`Log`, `Inventory`, `Records`, `Books`, `Profile`). **NO** `Switch Role` button in Profile. | [ ] Pass / [ ] Fail | [x] Pass | Verified 5 tabs, `FULL ACCESS / Owner permissions`, `No archived items found.` in Archive. |
| UAT-1.4 | **Staff RBAC Lock** | Sign out and sign in as `staff` (delivery helper). Inspect navigation & POS buttons. | Only `Log`, `Inventory`, `Profile` tabs visible (`Records` and `Books` hidden). `Override price` and `Void` controls disabled/blocked. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | *Pending manual sign-in with Staff account (`001_verify_rpcs_and_rls.sql` SQL RLS already verified `8/8`).* |
| UAT-1.5 | **APK → Web PWA Live Sync** | On Android APK (Owner), create a Walk-in Cash Sale (`SI`, 1 kg rice). Next, open/refresh the Vercel Web PWA signed in as Owner. | The exact new sale, generated invoice number, updated cash balance, and reduced stock kg appear identically on the Web PWA. | [ ] Pass / [ ] Fail | [ ] Pass / [ ] Fail | *Pending physical phone APK run (`BP BUCO PANDAN` has `102 kg` stock ready).* |

---

## Test Suite 2 — FIFO Stock Intake & Auto-COGS (`receive_stock`)

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-2.1 | **Receive New FIFO Batch** | Go to `Inventory` → tap `Receive stock`. Select a rice variety, enter quantity (kg), unit cost/kg, supplier, and payment method (`cash`). Submit. | New active batch appears under that variety ordered oldest-first; `current_stock_kg` increases accurately. | [ ] Pass / [ ] Fail | [x] Pass | `BP BUCO PANDAN` `98 kg → 108 kg` (`10 kg @ ₱40.00/kg`, `UAT Rice Mill`, Cash); fixed SnackBar `context` bug (`970663a`). |
| UAT-2.2 | **Auto-COGS Expense & CDJ** | Open `Records` and `Books → CDJ` after UAT-2.1. | An automatic `COGS` expense (`qty × unit_cost`) and corresponding Cash Disbursements Journal (`CDJ`) entry are posted without manual entry. | [ ] Pass / [ ] Fail | [x] Pass | Auto-posted `-₱400.00` COGS expense + `CDJ ₱6,600.00 → ₱7,000.00` (`Balanced`). |

---

## Test Suite 3 — Log In POS (`SI` vs `NSI`, Payment Methods, Low-Stock Alert)

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-3.1 | **Receipted Sale (`SI`)** | On `Log → Add Sales`, record an `SI` sale via `Cash` or `GCash` and save. | Sale saves with `SI` number, FIFO batch deduction executes oldest-first, Cashbook updates, and `CRJ` + `GL` BIR entries auto-post. | [ ] Pass / [ ] Fail | [x] Pass | `SI #9` (`2 kg BP BUCO PANDAN`, `₱95.20`, Cash): `108 → 106 kg`, `CRJ ₱2,595.20 → ₱2,690.40` (`Balanced`). |
| UAT-3.2 | **Non-Receipted Sale (`NSI`)** | On `Log → Add Sales`, switch invoice type to `NSI` and save a sale. | Sale saves with `NSI` number, FIFO stock & Cashbook update, and **NO** BIR `CRJ`/`GL` entry is posted (`SI`-only rule). | [ ] Pass / [ ] Fail | [x] Pass | `NSI-009` (`1 kg BP BUCO PANDAN`, `₱47.60`, Cash): `106 → 105 kg`, `CRJ` unchanged at `₱2,690.40`. |
| UAT-3.3 | **Low-Stock Reorder Alert** | Check a variety whose remaining kg falls below its `ordering_point_kg` (e.g., after a large sale or low stock). | Low-stock warning badge/bell alert displays clearly on `Inventory` and `Log`. | [ ] Pass / [ ] Fail | [x] Pass | Fixed pluralization (`22 varieties are running low`); confirmed live on `Inventory` after commit `970663a`. |

---

## Test Suite 4 — B2B Consignment Delivery & Collection

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-4.1 | **Record Consignment Delivery** | On `Log → Add Sales`, select `SI` + delivery, toggle `Consignment sale`, pick client (`GA-RA-HE`), and save. | Sale saves as `unpaid` (`payment_status`), client's total AR balance increases by the order total, and `GJ` / `GL` AR entries post (cash balance unchanged). | [ ] Pass / [ ] Fail | [x] Pass | `SI #10` (`2 kg BP BUCO PANDAN`, `₱95.20`, `GA-RA-HE`): `103 → 101 kg`, Pending `₱95.20`, `GJ` posted Dr AR / Cr Sales (`Balanced`). |
| UAT-4.2 | **Partial/Full AR Collection** | In `Records → Consignments`, tap `Collect Payment` for the client, enter partial or full amount + method (`Cash`/`GCash`) + reference no. Submit. | Client AR balance reduces accurately, payment records against oldest open invoice, Cashbook/GCash balance increases, and `CRJ` reflects the collection. | [ ] Pass / [ ] Fail | [x] Pass | Collected `₱95.20` (`Cash`, Ref `UAT-CON-001`): `GA-RA-HE` returned to `Settled` (`₱0.00`); `CRJ +₱95.20 → ₱2,785.60` (`Balanced`). |

---

## Test Suite 5 — Void/Cancel with FIFO Restoration & Immutable Audit Log

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-5.1 | **Void Active Sale (`Owner/Manager`)** | Locate an active sale created in UAT-3.x, tap `Void`, enter a valid reason (e.g. `"UAT test sale rollback verification"`), confirm. | Sale marks as `voided` (never deleted), deducted kg restores back into the exact FIFO `stock_batches`, cash/GCash box reverses, BIR reversal entry posts (if `SI`), and `void_audit_logs` stores the immutable snapshot. | [ ] Pass / [ ] Fail | [x] Pass | Voided `NSI-009` (`HTTP 204` on `void_sale`): `101 → 102 kg` restored, Audit Log shows `SALE Voided`. |
| UAT-5.2 | **Void Regular Expense** | Record a small `FUEL` or `SUPPLIES` expense, then void it with a valid reason. | Expense marks `voided`, Cash/GCash balance restores, reversal posts to `GJ`/`GL`, and `void_audit_logs` records the action. | [ ] Pass / [ ] Fail | [x] Pass | Caught missing Expense Void UI on initial run; fixed in `970663a` & verified voiding `"UAT delivery tricycle fuel test"` (`₱50.00`, `HTTP 204`, Cash Box restored `₱35.60 → ₱85.60`, GJ reversed `₱50.00`, Audit Log added). |
| UAT-5.3 | **Auto-COGS Expense Guard** | Confirm `COGS` restock expenses cannot be manually created/voided improperly. | `COGS` restock expenses hide the `Void` button in UI and backend rejects improper manual `COGS` creation/voids via Migration `004` guardrails. | [ ] Pass / [ ] Fail | [x] Pass | Verified `BUCO PANDAN (BP)` & `AROMA MASTER CHEF (AM)` `COGS` entries show zero `Void` buttons in both `Log` & `Records`. |

---

## Test Suite 6 — EOD Cash Reconciliation, Capital/Drawings & BIR PDF Export

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-6.1 | **EOD Cash Box Reconciliation** | In `Records → Cashbook`, enter physical counted Cash Box amount and tap `Save count`. | Record upserts cleanly into `daily_cash_reconciliations` for today (Asia/Manila date) and shows variance (`counted - expected`). | [ ] Pass / [ ] Fail | [x] Pass | Entered `135.60` matching expected cash (`HTTP 201`), displayed `+₱0.00` variance. *(Note: UI has `Counted cash` only, no `Notes` input field.)* |
| UAT-6.2 | **Capital Contribution & Withdrawal** | Open `Books → Capital`, add an Owner Capital Contribution, then add a Personal Withdrawal. | Contributions post via `record_capital_entry` and withdrawals post via `PERSONAL_WITHDRAWAL`; totals and Capital ledger update cleanly. | [ ] Pass / [ ] Fail | [x] Pass | Added `₱100` contribution + `₱100` withdrawal (net `₱0.00`, 2 entries, balanced in `GL`). *(Note: `v_cashbook_entries` reflects sales cash minus withdrawals; opening/added capital stays in `capital_entries` + `GL`.)* |
| UAT-6.3 | **BIR Books PDF Export** | In `Books`, select a book (`CRJ`, `CDJ`, `GJ`, `GL`, or `Capital`) and trigger `Export PDF` → `Download PDF`. | Clean BIR-aligned printable report executes cleanly without crash or console/network errors. | [ ] Pass / [ ] Fail | [x] Pass | Tested `All 4 BIR Books` and `CRJ` on Web PWA: zero console/network errors, print/PDF iframe invoked cleanly. *(Verify native Android share/print dialog on APK.)* |

---

## Test Suite 7 — Input Validation & Web PWA Install Verification

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026) |
|---|---|---|---|---|---|---|
| UAT-7.1 | **Anti-Gibberish / Profanity Validation** | Attempt to submit gibberish (e.g., `"asdfasdf"`, `"zzzzzz"`) or invalid text in client/expense/variety name fields. | `InputValidator` blocks submission with clear inline/snackbar validation feedback. | [ ] Pass / [ ] Fail | [x] Pass | Verified `asdfasdf` in Expense Description rejected cleanly (`"Please enter a valid, readable Expense description."`) with zero Supabase writes. |
| UAT-7.2 | **PWA Install & Launch (`Standalone`)** | Verify PWA assets (`manifest.json`, icons, `flutter_bootstrap.js`) and install Web PWA (`Install App` / `Add to Home Screen`). | Manifest/icons return HTTP 200 with zero 404/console errors; launches cleanly as standalone app. | N/A | [x] Pass* | HTTP 200 verified on `manifest.json`, `icons/Icon-192.png`, `favicon.png`, `flutter_bootstrap.js`; confirm final mobile/desktop OS "Install App" prompt during owner sign-off. |

---

## Test Suite 8 — Combo A Decision Support & Real Excel Data Snapshot Verification *(Post-Import)*

| ID | Test Scenario | Steps to Execute | Expected Result | Android APK | Web PWA | Notes (Dec 2, 2026 Post-Import `2c62c01`) |
|---|---|---|---|---|---|---|
| UAT-8.1 | **Batch Rotation & Aging Tiers** | After running `002_import_excel_snapshot.sql`, open `Inventory` and inspect batch aging badges across stocked varieties. | Oldest FIFO batches classify accurately into `Fresh (<15d)`, `Aging (15–29d)`, and `Sell First (>=30d)` badges plus store-wide rotation banner. | [ ] Pass / [ ] Fail | [x] Pass | Verified `10` stocked varieties (`BP`, `JD`, `JR`, `MC`, `MCL`, `MO`, `O`, `PH`, `SCB`, `SH`), `16` low-stock alerts, & `9` aging batches led by `MC · MAGIC CASTLE` (`Sell First · 42d`, `525 kg`). |
| UAT-8.2 | **30-Day Rolling Velocity Forecasts** | Inspect Days-of-Stock forecasts on stocked varieties (`BP`, `JD`, `MC`) and sold-out active varieties (`AM`, `CP`, `PT`). | 30-day rolling velocity calculates `avgDailyKgSold`, remaining days of stock, and suggested restock sack counts without fabricating Nov dates. | [ ] Pass / [ ] Fail | [x] Pass | Verified live forecasts: `BP ~25.5d @ 4.0 kg/day`, `JD ~37.5d @ 2.0 kg/day`, `MC ~99.8d @ 5.3 kg/day`, plus `0 kg` restock prompts (`AM ~10 sacks`, `CP ~4 sacks`, `PT ~5 sacks`). |
| UAT-8.3 | **Puhunan Margin Protector Alerts** | Review Inventory cards as Owner for supplier *puhunan* margin warnings and suggested retail prices. | Varieties below `10%` margin (or `<15%` with cost hike) display red/amber Margin Protector alerts and suggested `₱/kg` adjustments (hidden from Staff). | [ ] Pass / [ ] Fail | [x] Pass | Top banner flagged `SWEET HASMINE (-5.6%, suggest ₱60.00/kg)`; inline alerts verified on `SH` (`-5.6%`), `MO` (`5.3%`, `₱41.00`), `MC` (`8.8%`, `₱52.00`), & `JD` (`9.6%`, `₱56.00`). |
| UAT-8.4 | **FIFO Profit Card & Consignment AR** | Open `Records → Cashbook` and `Records → Consignments`; cross-check Daily Log `All Transactions`. | Cashbook computes `Gross Profit = Revenue − FIFO COGS` and `Net Profit = Gross Profit − OpEx` (excluding restock COGS & drawings); `GA-RA-HE` displays imported `₱2,500.00` AR. | [ ] Pass / [ ] Fail | [x] Pass | `Cash Box ₱4,075.60`, `GCash -₱514.80`, `FIFO Gross Profit ₱4,928.80 (15.3%)`, `OpEx ₱1,600.00`, `Net Profit ₱3,328.80`; `GA-RA-HE` Pending `₱2,500.00`; `COGS` rows hide `Void` (`UAT-5.3`) & `asdfasdf` blocked (`UAT-7.1`). |
| UAT-8.5 | **Post-Import BIR Books & Capital Sync** | Inspect `Books → CRJ`, `CDJ`, `GJ`, `GL`, and `Capital` after Excel import. | All 4 BIR books show exact `Balanced` debits/credits (`CRJ + CDJ + GJ == GL`); Capital displays `₱80,000.00` opening capital (`03 May 2026`) minus withdrawals. | [ ] Pass / [ ] Fail | [x] Pass | `CRJ ₱23,925.60`, `CDJ ₱26,110.00`, `GJ ₱82,745.20`, `GL ₱132,780.80` (all `Balanced`, `0` console / `0` HTTP errors); Capital net `₱77,500.00` (`6 entries`). |

---

## UAT Sign-Off Summary

| Role / Reviewer | Name | Environment Tested | Date Tested | Overall Verdict | Signature / Remarks |
|---|---|---|---|---|---|
| **Business Owner (End User)** | | [ ] APK  [ ] Web PWA | | [ ] Approved / [ ] Rework | |
| **Capstone Backend Lead** | Earl James Benagua | [ ] APK  [x] Web PWA | 2026-12-02 | [x] Web PWA QA Passed (APK pending) | Web PWA Suites `1.1–1.3`, `2–7` (pre-import mutations) and Suite `8` (post-import `002_import_excel_snapshot.sql` + `2c62c01`) all passed with 0 console/HTTP errors. |
| **Capstone Lead / QA** | | [ ] APK  [ ] Web PWA | | [ ] Approved / [ ] Rework | |

### Defect / Issue Log (Dec 2, 2026 QA Cycle)
| Ticket # | UAT ID | Platform (APK / PWA) | Description of Issue | Severity | Status |
|---|---|---|---|---|---|
| QA-01 | UAT-2.1 | Both (`inventory_screen.dart`) | Popped modal `context` before `ScaffoldMessenger.of(context)` threw unmounted ancestor warning on `Receive stock`, and alert banner read `"22 variety is running low"`. | Low/Med | **Fixed** in `970663a` |
| QA-02 | UAT-5.2 | Both (`daily_log_screen.dart`, `business_records_screen.dart`) | `voidExpense` backend RPC existed, but no `Void` button was wired into Expense cards in `Daily Log`, `All Transactions`, or `Business Records`. | High | **Fixed & Verified** in `970663a` |
| QA-03 | UAT-6.2 | Shared DB (`v_cashbook_entries`) | Owner Capital Contributions update `capital_entries` & `GL`, while `v_cashbook_entries` only sums sales inflows minus expenses/drawings (reconcile note if owner expects opening cash capital inside Cashbox card). | Info / Design Note | Logged for owner review |

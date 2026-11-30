# EJBL System Architecture & Database Design (Flutter + Supabase)

**Status (Nov 30, 2026):**
- **Applied on Supabase:** Backend migrations `001`–`003` and the seed.
- **Ready to Apply in SQL Editor:** `supabase/migrations/004_security_and_accounting_fixes.sql` (fixes the Nov 29 security & void accounting defects) + upgraded `supabase/tests/001_verify_rpcs_and_rls.sql` (Tests 1–8 including real `SET LOCAL ROLE authenticated` RLS checks).
- **Implemented:** Unified root Flutter & Dart app (`lib/`, `android/`, `web/`) wired to `EjblBackendService` + `EjblRepository`.
- **Remaining Open Items:** See section 5.


**Stack:** Flutter & Dart (**Android & Web / PWA**, online-only; native iOS excluded) + Supabase (PostgreSQL, Auth, Row Level Security, SQL RPC Functions).

---

## 1. System Architecture Overview

```mermaid
flowchart LR
  subgraph InternalUsers["Internal Users (Android & Web / PWA)"]
    Staff["Employee / Staff\n(Log In/Out, View Inventory)"]
    Manager["Manager\n(Log CRUD/Void, Price Override,\nFull Inventory, View Business Records)"]
    Admin["Admin / Owner\n(Full Access, Void Audit,\nCapital, 4 BIR Books + PDF)"]
  end

  subgraph FlutterApp["Flutter & Dart App (Android + Web PWA, Online-Only)"]
    UI["Role-Guarded Screens (go_router)\nLog | Inventory | Consignment |\nBusiness Records | Void Audit | BIR Books"]
    State["State & Repositories (flutter_riverpod)"]
    PDF["On-Device PDF Generator (pdf + printing)\n4 BIR Books Export Only"]
  end

  subgraph Supabase["Supabase Cloud Backend (HTTPS / TLS)"]
    Auth["Supabase Auth (Email/Password + JWT)"]
    RLS["PostgreSQL Row Level Security\n(current_user_role())"]
    RPC["Atomic SQL RPC Functions\nreceive_stock() | create_sale() | void_sale() |\nrecord_consignment_payment() |\nrecord_expense() | void_expense()"]
    DB[("PostgreSQL Database\n14 Tables + 2 Auto Views")]
  end

  Staff --> UI
  Manager --> UI
  Admin --> UI
  UI --> State
  Admin -.-> PDF
  UI --> PDF
  State -- "HTTPS + JWT (anon key only)" --> Auth
  State -- "HTTPS + JWT" --> RLS
  State -- "HTTPS + JWT" --> RPC
  Auth --> RLS
  RLS --> DB
  RPC --> DB
```

---

## 2. Entity Relationship Diagram (Core Tables)

```mermaid
erDiagram
  profiles ||--o{ sales : creates
  profiles ||--o{ expenses : creates
  profiles ||--o{ stock_batches : receives
  profiles ||--o{ void_audit_logs : voids
  profiles ||--o{ bir_ledger_entries : posts

  rice_varieties ||--o{ stock_batches : stocked_in
  rice_varieties ||--o{ sale_items : sold_as
  suppliers ||--o{ stock_batches : supplies
  expenses |o--o| stock_batches : auto_cogs_link

  consignment_clients ||--o{ sales : consignment_for
  sales ||--|{ sale_items : contains
  sales ||--o{ sale_payments : paid_by
  sale_items ||--|{ sale_fifo_allocations : deducts_from
  stock_batches ||--o{ sale_fifo_allocations : allocated_to

  expenses |o--o| capital_entries : withdrawal_link
```

---

## 3. Flutter Project Structure (Unified Root)

```text
ejbl-capstone/
├── android/ & web/                       # Mobile (Android) & Web PWA build targets
├── lib/
│   ├── main.dart                         # App entry, Supabase initialization, session restore, RBAC shell
│   ├── core/supabase/supabase_config.dart # Reads SUPABASE_URL / SUPABASE_ANON_KEY from --dart-define
│   ├── core/utils/input_validator.dart   # Domain input validation & gibberish guard
│   ├── models/                           # UserProfile, RiceVariety, SaleModel, ExpenseModel, StockBatch, BirEntryModel, etc.
│   ├── providers/app_providers.dart      # Riverpod providers backed by EjblRepository
│   ├── services/ejbl_backend_service.dart # Wraps all 7 RPCs + Supabase reads
│   ├── services/ejbl_repository.dart     # Live Supabase sync + demo offline fallback
│   └── features/                         # auth, daily_log, inventory, business_records, bir_books, profile
└── test/                                 # Widget & input validator unit tests
```

---

## 4. Key Engineering Safeguards
1. **Server-Side RBAC (Never UI-Only):** *(Intended; see gaps 1–3 in section 5.)* Supabase RLS enforces `staff`, `manager`, and `admin` permissions at the database layer. Guide-price overrides are checked inside `create_sale()`.
2. **Atomic FIFO & Concurrency Safety:** `create_sale()` locks eligible `stock_batches` rows (`FOR UPDATE`) ordered by `received_date ASC, created_at ASC`, splits deductions across batches when needed, records exact `sale_fifo_allocations`, updates `sales`, inserts `sale_payments`, and posts to `bir_ledger_entries` inside one PostgreSQL transaction.
3. **Lossless Void / Cancel:** `void_sale()` never deletes rows—it marks the sale/payments `voided`, restores exact kilograms back to the exact original `stock_batches` via `sale_fifo_allocations`, appends a frozen JSONB snapshot to `void_audit_logs`, and posts reversing entries in `bir_ledger_entries`.
4. **Pending Bookkeeper Confirmation:** `bir_ledger_entries` uses a clean normalized ledger schema (`book_type`, `entry_date`, `reference_no`, `particulars`, `account_code`, `account_title`, `debit`, `credit`) so PDF column layouts can be adjusted in Flutter without rewriting the core transaction engine once the bookkeeper/accountant confirms exact BIR columns.

---

## 5. Open Issues & Migration `004` Status (Nov 30, 2026)

### Resolved in `supabase/migrations/004_security_and_accounting_fixes.sql` *(Run in SQL Editor)*
1. **Inactive/NULL user guard:** Every RPC now checks `v_uid IS NULL OR v_role IS NULL OR v_role NOT IN (...)`, and `EXECUTE` is revoked from `PUBLIC, anon`.
2. **Direct table write bypasses:** Dropped direct `INSERT`/`UPDATE` RLS policies on `sales`, `sale_items`, `sale_payments`, `expenses`, and `stock_batches`; `capital_entries` is `SELECT`-only; `bir_ledger_entries` allows Admin `SELECT`/`INSERT(is_manual)`/`UPDATE` only (no `DELETE`); `daily_cash_reconciliations` allows Admin `INSERT`/`UPDATE` only (no `DELETE`).
3. **Staff `v_cashbook_entries` leak:** View now filters `AND public.current_user_role() IN ('manager', 'admin')` with `security_invoker = true`.
4. **Split/GCash/Consignment `void_sale` reversal & Manila dates:** `void_sale()` and `void_expense()` now use `(NOW() AT TIME ZONE 'Asia/Manila')::DATE`; `void_sale()` credits exact collected `Cash on Hand`, `Cash in Bank / GCash`, and unpaid `Accounts Receivable - Consignment`; `void_expense()` on `PERSONAL_WITHDRAWAL` credits `Owner Drawings`; `record_expense('COGS')` is blocked.
5. **Capital contributions RPC:** Added `record_capital_entry()` (Admin-only) posting balanced `GJ` + `GL` entries, wired in `EjblBackendService.recordCapitalEntry()`.

### Remaining Operational / Product Items (Pending Owner & Bookkeeper Decisions)
1. **Go-live sequence numbers:** Run `setval('public.si_invoice_seq', ...)` / `setval('public.nsi_invoice_seq', ...)` before launch to match EJBL Bigasan's physical SI booklet; SI gap prevention on rolled-back `create_sale` (or advisory sequence table) can be decided pre-launch.
2. **Pricing rule & BIR layout confirmations:** Confirm per-order vs. per-line 3+ sack tier and KG wholesale pricing (`wholesale_kg_price`) with the store owner, plus exact 4 BIR Book column layouts with the bookkeeper/accountant.
3. **Optional Manager Log edit & stock batch reversal RPC:** If Managers need in-place non-financial edits (e.g., notes) or direct COGS batch reversal without void/re-receive, add scoped RPCs post-proposal defense.

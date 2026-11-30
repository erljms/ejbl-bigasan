# EJBL System Architecture & Database Design (Flutter + Supabase)

**Status (Nov 29, 2026):**
- **Implemented:** Backend migrations `001`–`003` and the seed, applied to the team's Supabase project. The RPC rollback test (`supabase/tests/001_verify_rpcs_and_rls.sql`) passed, but it does not exercise RLS policies.
- **Implemented:** A Flutter backend-console scaffold (login + read checks).
- **Planned:** The feature screens, routing, state management and PDF export described below.
- **Known open issues:** See section 5.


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

## 3. Flutter Project Structure

### 3.1 Current (implemented)
```text
app/lib/
├── main.dart                         # Config check, login gate, backend verification screen
├── core/supabase_config.dart         # Reads SUPABASE_URL / SUPABASE_ANON_KEY from --dart-define
├── models/ejbl_models.dart           # UserRole, UserProfile, InventorySummaryItem, SaleItemInput, PaymentInput
└── services/ejbl_backend_service.dart  # Wraps the 6 RPCs + reads (profiles, views, BIR, void logs)
```
Current dependencies: `material_ui`, `supabase_flutter`, `intl`. **`go_router`, `flutter_riverpod`, `pdf`, and `printing` are not installed yet.**

### 3.2 Target (planned, layered, feature-first)

```text
app/lib/
├── main.dart
├── app.dart
├── core/
│   ├── config/supabase_config.dart      # Env vars via --dart-define (never commit secrets)
│   ├── router/app_router.dart           # go_router with role-based route guards
│   ├── theme/app_theme.dart
│   └── utils/formatters.dart            # PHP currency, kg/sack helpers
├── features/
│   ├── auth/                            # Login, session provider, current_user_role
│   ├── log/                             # Log In (multi-item SI/NSI sales, split pay) & Log Out (expenses)
│   ├── inventory/                       # Stock summary, low-stock badge, FIFO batches, Receive Stock, Price Guide
│   ├── consignment/                     # B2B client accounts, unpaid/partial balances, record collection
│   ├── business_records/                # Auto Cashbook, Expenses, Daily Cash Box reconciliation (sobra/short)
│   ├── void_audit/                      # Immutable voided/cancelled log viewer for Owner/Admin
│   └── bir_books/                       # GL, CRJ, CDJ, GJ tabs + Capital + Owner manual edits + PDF export
```

---

## 4. Key Engineering Safeguards
1. **Server-Side RBAC (Never UI-Only):** *(Intended; see gaps 1–3 in section 5.)* Supabase RLS enforces `staff`, `manager`, and `admin` permissions at the database layer. Guide-price overrides are checked inside `create_sale()`.
2. **Atomic FIFO & Concurrency Safety:** `create_sale()` locks eligible `stock_batches` rows (`FOR UPDATE`) ordered by `received_date ASC, created_at ASC`, splits deductions across batches when needed, records exact `sale_fifo_allocations`, updates `sales`, inserts `sale_payments`, and posts to `bir_ledger_entries` inside one PostgreSQL transaction.
3. **Lossless Void / Cancel:** `void_sale()` never deletes rows—it marks the sale/payments `voided`, restores exact kilograms back to the exact original `stock_batches` via `sale_fifo_allocations`, appends a frozen JSONB snapshot to `void_audit_logs`, and posts reversing entries in `bir_ledger_entries`.
4. **Pending Bookkeeper Confirmation:** `bir_ledger_entries` uses a clean normalized ledger schema (`book_type`, `entry_date`, `reference_no`, `particulars`, `account_code`, `account_title`, `debit`, `credit`) so PDF column layouts can be adjusted in Flutter without rewriting the core transaction engine once the bookkeeper/accountant confirms exact BIR columns.

---

## 5. Known Open Issues (found in the Nov 29, 2026 review; not fixed yet)
These are defects in the current migrations `001`–`003`. They are planned for a future migration `004`.

**Security**
1. **Inactive users pass RPC role checks.** `current_user_role()` returns `NULL` for inactive users, and `IF NULL NOT IN (...)` does not raise. Every RPC guard needs an explicit `v_role IS NULL` check.
2. **Direct table writes bypass the RPCs.**
   - The `INSERT` policies on `sales`, `sale_items`, `sale_payments` and `expenses` let any role write rows directly. That skips price-override checks, FIFO deduction, invoice numbering, the Admin-only withdrawal check and BIR posting.
   - The `UPDATE` policies on `sales`, `expenses` and `stock_batches` let Managers change status or stock without a void audit log.
   - None of these policies checks `created_by = auth.uid()`.
3. **Staff can read `v_cashbook_entries`** for their own payments, because the view is `security_invoker` and they can read their own `sale_payments`. The spec says Staff have no Business Records access.
4. **The `bir_ledger_entries` policy is `FOR ALL`,** so Admin can hard-delete BIR rows.

**Invoice numbering**

5. **SI numbers can gap.** `nextval()` is not rolled back, so a failed `create_sale` uses up an SI number. That breaks the match with the physical receipt booklet.
6. **The sequences start at 1.** The existing workbook's SI booklet is already past 139, and NSI numbers run `NSI-000`–`NSI-175`. The sequences must be set (`setval`) before go-live.

**Bookkeeping**

7. **`void_sale` posts the wrong reversal.**
   - It always credits *Cash on Hand*, even for GCash/bank payments.
   - For partly paid consignment sales, it reverses the full Accounts Receivable and does not reverse the cash already collected.
8. **`void_expense` uses the wrong account for withdrawals.** On a `PERSONAL_WITHDRAWAL` it credits *Operating Expense – PERSONAL_WITHDRAWAL*, but the original entry debited *Owner Drawings*.
9. **Manual COGS expenses are stuck.** `record_expense` accepts category `COGS`, but `void_expense` refuses to void COGS, and no stock-batch reversal RPC exists yet.
10. **Some planned features have no RPC yet:**
    - opening capital and owner contributions (`OWN-xxx`), which therefore don't post to the BIR books;
    - daily cash reconciliation;
    - manual BIR entries and edits;
    - Manager "edit Log record".

**Pricing and dates**

11. **The pricing rules need confirmation.** KG sales always use `retail_kg_price` (`wholesale_kg_price` is unused), and the 3+ sack tier is checked per line item, not per order. Confirm both rules with the owner.
12. **Void entry dates use `CURRENT_DATE` (UTC).** A void made before 08:00 Philippine time is dated the previous day.

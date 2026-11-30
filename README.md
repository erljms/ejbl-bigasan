# EJBL Bigasan: Integrated Sales, Expense Tracking, Basic Bookkeeping, and FIFO Inventory Management System

An internal-use cross-platform mobile application engineered for **EJBL Bigasan** (San Isidro, Rodriguez, Rizal) to replace disconnected sales notebooks, multi-sheet Excel workbooks, and manual transcription into statutory BIR books of accounts.

Built with **Flutter & Dart** and connected to **Supabase (PostgreSQL, Auth, RLS, & Atomic RPC Stored Procedures)**.

---

## 📱 System Modules & Architectural Design

The system implements the four core integrated modules and internal role-based access control (RBAC) defined in the Capstone research specification:

1. **Daily Log (Log In / Log Out)**:
   - **Sales Invoice (SI)** with continuous sequential numbering starting from 1 for customers requesting official receipts.
   - **Non-Sales Invoice (NSI)** with auto-generated sequential internal references for customers declining receipts.
   - Dual unit measurement: 25-kg sacks and retail kilograms (fractional kg/grams supported).
   - Fulfillment classification: Walk-in vs. Delivery, with Delivery Fees tracked separately as store income.
   - Payment method support: Cash, GCash, Bank/Others, and B2B Consignment arrangements.
   - Single-entry auto-propagation: Saving a sale atomically deducts FIFO inventory, creates payment records, and updates Cashbook and BIR Ledgers.

2. **FIFO Inventory & Price Guide**:
   - Sequential First-In, First-Out (FIFO) stock batch deduction based on acquisition cost (*puhunan/kg*).
   - Real-time stock overview with visual stock level indicators and equivalent sack calculations.
   - Low-stock warnings and "Reorder soon" badge when on-hand quantity drops below `ordering_point_kg`.
   - **Receive Stock (FIFO Intake)**: Dynamically logs delivery batches and automatically posts a corresponding Cost of Goods Sold (COGS) expense.
   - **Price Guide**: Variety codes (CP, MC, PH, DN, SC), retail prices, and wholesale sack rates linked directly to Daily Log encoding.

3. **Business Records (Cashbook, Consignments, & Expenses)**:
   - Live cashbox balance and GCash/online balances with daily net movement indicators.
   - Auto-populated today's cashbook feed showing inflows and outflows.
   - **Daily Reconciliation Widget**: "Does the cash box match?" — compares expected cash against counted cash to flag **Sobra (Overage)** or **Short (Shortage)** at store closing.
   - **Consignment Ledger**: Tracks B2B credit accounts (e.g., GA-RA-HE Carinderia, Caribbean Grill), contract balances, and records partial/full collections.

4. **BIR Books of Accounts & Capital**:
   - Auto-populated accounting ledgers conforming to statutory formats:
     - **General Ledger (GL)** (Balanced debits and credits across Cash, Revenue, AR, Inventory, and COGS).
     - **Cash Receipts Journal (CRJ)** (Cash sales and consignment collections).
     - **Cash Disbursements Journal (CDJ)** (Operating expenses and inventory restocks).
     - **General Journal (GJ)** (Consignment sales, adjustments, and void reversals).
   - **Owner's Equity & Capital Section**: Tracks initial capital, subsequent investments, and personal drawings.
   - **PDF Export Engine**: Generates formatted, printable, and downloadable BIR books for professional review.

5. **Immutable Void/Cancellation Audit Log**:
   - Prevents permanent hard-deletion of financial records.
   - Voids require a documented cancellation reason, log user identity and timestamp, restore deducted inventory back to FIFO batches, and post reversing journal entries.

---

## 👥 Internal Role-Based Access Control (RBAC Table 8)

| Capability / Use Case | Staff (Delivery Helper) | Store Manager | Admin / Owner |
| :--- | :---: | :---: | :---: |
| **Log In (Sales: SI/NSI, Consignment)** | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Log Out (Operating Expenses)** | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Price Guide Overrides** | ❌ Denied | ✅ Allowed | ✅ Allowed |
| **Void / Cancel Transactions** | ❌ Denied | ✅ Allowed (Audit Log) | ✅ Allowed (Audit Log) |
| **Inventory — View Stock & Prices** | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Inventory — Receive Stock (Auto COGS)** | ❌ Denied | ✅ Allowed | ✅ Allowed |
| **Business Records (Cashbook & Reconciliation)** | ❌ Denied | 👁 View-Only | ✅ Full Access |
| **Void Audit Log Review** | ❌ Denied | 👁 View Own | ✅ Full Access |
| **BIR Books of Accounts & Capital Section** | ❌ Denied | ❌ Denied | ✅ Full Access |
| **BIR Books PDF Export** | ❌ Denied | ❌ Denied | ✅ Full Access |

---

## 🗄️ Database Architecture (Supabase PostgreSQL)

All database scripts are located in `supabase/migrations/`:
- `20261122000000_ejbl_initial_schema.sql`: 14 normalized tables, continuous receipt sequences, and 4 atomic RPC procedures:
  - `receive_stock_rpc`: Multi-table atomic batch creation, COGS expense creation, and CDJ posting.
  - `create_sale_rpc`: Multi-item sequential FIFO deduction, batch depletion status updates, and CRJ/GL posting.
  - `void_sale_rpc`: Rollback of FIFO deductions, audit log snapshot insertion, and reversing journal entries.
  - `reconcile_cash_rpc`: Variance calculation (balanced / sobra / short) and closing log creation.
- `20261122000001_ejbl_rls_and_seed.sql`: Server-side Row Level Security (RLS) policies enforcing Table 8 permissions and authentic baseline seed data matching research records.

---

## 🚀 Running the Application

### Option A: Interactive Mobile Web & PWA Preview (Immediate)
You can test the entire mobile application immediately in any web browser without waiting for Flutter build tools:
1. Open [`web/index.html`](file:///d:/Pavillion/ejbl_bigasan/web/index.html) in your browser (or serve it with any local static HTTP server).
2. Use the top RBAC switcher bar to toggle between **Staff**, **Manager**, and **Owner** to test role restrictions, stock deductions, daily reconciliation, and BIR book exports.

### Option B: Flutter Mobile App (Android / iOS / Web)
```bash
# Navigate to project directory
cd d:/Pavillion/ejbl_bigasan

# Install Flutter dependencies
flutter pub get

# Run on connected Android device, emulator, or Chrome
flutter run -d chrome
# or for Android
flutter run -d android
```

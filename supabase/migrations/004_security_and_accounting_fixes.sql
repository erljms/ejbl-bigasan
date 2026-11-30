-- =============================================================================
-- Migration 004: Close Nov 29 Security, RLS, Void Accounting & Capital RPC Gaps
-- Run in Supabase SQL Editor AFTER 001, 002, and 003.
-- Safe to re-run (uses DROP POLICY IF EXISTS and CREATE OR REPLACE).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. TIGHTEN RLS POLICIES (Prevent RPC bypasses, hard deletes, & Staff Cashbook leak)
-- -----------------------------------------------------------------------------

-- Remove permissive direct INSERT/UPDATE policies on transactional tables.
-- All writes to sales, sale_items, sale_payments, expenses, and stock_batches
-- must execute through the validated SECURITY DEFINER RPC functions.
DROP POLICY IF EXISTS "sales_insert_all" ON public.sales;
DROP POLICY IF EXISTS "sales_update_mgr_admin" ON public.sales;
DROP POLICY IF EXISTS "sale_items_insert_all" ON public.sale_items;
DROP POLICY IF EXISTS "sale_payments_insert_all" ON public.sale_payments;
DROP POLICY IF EXISTS "expenses_insert_all" ON public.expenses;
DROP POLICY IF EXISTS "expenses_update_mgr_admin" ON public.expenses;
DROP POLICY IF EXISTS "stock_batches_insert_mgr_admin" ON public.stock_batches;
DROP POLICY IF EXISTS "stock_batches_update_mgr_admin" ON public.stock_batches;

-- BIR Ledger Entries: Admin SELECT, manual INSERT, & UPDATE only (NO DELETE)
DROP POLICY IF EXISTS "bir_entries_admin_only" ON public.bir_ledger_entries;
DROP POLICY IF EXISTS "bir_entries_select_admin" ON public.bir_ledger_entries;
DROP POLICY IF EXISTS "bir_entries_insert_manual_admin" ON public.bir_ledger_entries;
DROP POLICY IF EXISTS "bir_entries_update_admin" ON public.bir_ledger_entries;

CREATE POLICY "bir_entries_select_admin" ON public.bir_ledger_entries
  FOR SELECT USING (public.current_user_role() = 'admin');

CREATE POLICY "bir_entries_insert_manual_admin" ON public.bir_ledger_entries
  FOR INSERT WITH CHECK (
    public.current_user_role() = 'admin'
    AND is_manual = TRUE
    AND created_by = auth.uid()
  );

CREATE POLICY "bir_entries_update_admin" ON public.bir_ledger_entries
  FOR UPDATE
  USING (public.current_user_role() = 'admin')
  WITH CHECK (
    public.current_user_role() = 'admin'
    AND updated_by = auth.uid()
  );

-- Capital Entries: Admin SELECT only (all writes flow via record_capital_entry
-- or record_expense('PERSONAL_WITHDRAWAL') so BIR/Cashbook stay synchronized).
DROP POLICY IF EXISTS "capital_admin_only" ON public.capital_entries;
DROP POLICY IF EXISTS "capital_select_admin" ON public.capital_entries;

CREATE POLICY "capital_select_admin" ON public.capital_entries
  FOR SELECT USING (public.current_user_role() = 'admin');

-- Daily Cash Reconciliations: Manager/Admin SELECT; Admin INSERT/UPDATE (NO DELETE)
DROP POLICY IF EXISTS "recon_write_admin" ON public.daily_cash_reconciliations;
DROP POLICY IF EXISTS "recon_insert_admin" ON public.daily_cash_reconciliations;
DROP POLICY IF EXISTS "recon_update_admin" ON public.daily_cash_reconciliations;

CREATE POLICY "recon_insert_admin" ON public.daily_cash_reconciliations
  FOR INSERT WITH CHECK (
    public.current_user_role() = 'admin'
    AND recorded_by = auth.uid()
  );

CREATE POLICY "recon_update_admin" ON public.daily_cash_reconciliations
  FOR UPDATE
  USING (public.current_user_role() = 'admin')
  WITH CHECK (
    public.current_user_role() = 'admin'
    AND recorded_by = auth.uid()
  );

-- Cashbook View: Explicitly restrict to Manager and Admin (blocks Staff access)
CREATE OR REPLACE VIEW public.v_cashbook_entries AS
SELECT
  sp.id AS payment_id,
  sp.payment_date AS entry_date,
  s.invoice_type,
  s.invoice_no,
  s.is_consignment,
  cc.business_name AS consignment_client,
  CASE WHEN sp.method = 'cash' THEN sp.amount ELSE 0 END AS cash_amount,
  CASE WHEN sp.method IN ('gcash', 'bank_transfer') THEN sp.amount ELSE 0 END AS online_amount,
  sp.amount AS total_amount,
  sp.method,
  sp.reference_no,
  s.delivery_fee,
  sp.notes,
  sp.recorded_by
FROM public.sale_payments sp
JOIN public.sales s ON s.id = sp.sale_id
LEFT JOIN public.consignment_clients cc ON cc.id = s.consignment_client_id
WHERE sp.status = 'active'
  AND s.status = 'active'
  AND public.current_user_role() IN ('manager', 'admin');

ALTER VIEW public.v_cashbook_entries SET (security_invoker = true);

-- -----------------------------------------------------------------------------
-- 2. HARDENED ATOMIC RPC FUNCTIONS (Explicit NULL checks, Manila dates, exact voids)
-- -----------------------------------------------------------------------------

-- RPC 1: receive_stock() -> rejects NULL/inactive callers
CREATE OR REPLACE FUNCTION public.receive_stock(
  p_rice_variety_id UUID,
  p_supplier_id UUID,
  p_received_date DATE,
  p_qty_kg NUMERIC,
  p_unit_cost_per_kg NUMERIC,
  p_payment_method public.payment_method,
  p_supplier_invoice_no TEXT DEFAULT NULL,
  p_reference_no TEXT DEFAULT NULL,
  p_is_opening_balance BOOLEAN DEFAULT FALSE,
  p_notes TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_variety RECORD;
  v_total_cost NUMERIC(12,2) := ROUND(p_qty_kg * p_unit_cost_per_kg, 2);
  v_expense_id UUID := NULL;
  v_batch_id UUID;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role NOT IN ('manager', 'admin') THEN
    RAISE EXCEPTION 'Only active Manager or Admin users can receive inventory stock';
  END IF;

  SELECT code, name INTO v_variety FROM public.rice_varieties WHERE id = p_rice_variety_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Rice variety not found';
  END IF;

  IF NOT p_is_opening_balance THEN
    INSERT INTO public.expenses (
      expense_date, invoice_no, category, description,
      payment_method, reference_no, amount, payment_status, notes, created_by
    ) VALUES (
      p_received_date, p_supplier_invoice_no, 'COGS',
      FORMAT('%s (%s) - %s KG @ %s/KG', v_variety.name, v_variety.code, p_qty_kg, p_unit_cost_per_kg),
      p_payment_method, p_reference_no, v_total_cost, 'paid', p_notes, v_uid
    ) RETURNING id INTO v_expense_id;

    INSERT INTO public.bir_ledger_entries
      (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
    VALUES
      ('CDJ', p_received_date, p_supplier_invoice_no, 'Rice Restock - ' || v_variety.code, 'Merchandise Inventory / Purchases', v_total_cost, 0, 'expense', v_expense_id, v_uid),
      ('CDJ', p_received_date, p_supplier_invoice_no, 'Rice Restock - ' || v_variety.code, CASE WHEN p_payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, 0, v_total_cost, 'expense', v_expense_id, v_uid),
      ('GL',  p_received_date, p_supplier_invoice_no, 'Rice Restock - ' || v_variety.code, 'Merchandise Inventory / Purchases', v_total_cost, 0, 'expense', v_expense_id, v_uid),
      ('GL',  p_received_date, p_supplier_invoice_no, 'Rice Restock - ' || v_variety.code, CASE WHEN p_payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, 0, v_total_cost, 'expense', v_expense_id, v_uid);
  END IF;

  INSERT INTO public.stock_batches (
    rice_variety_id, supplier_id, received_date, initial_kg, remaining_kg,
    unit_cost_per_kg, supplier_invoice_no, is_opening_balance, expense_id, notes, created_by
  ) VALUES (
    p_rice_variety_id, p_supplier_id, p_received_date, p_qty_kg, p_qty_kg,
    p_unit_cost_per_kg, p_supplier_invoice_no, p_is_opening_balance, v_expense_id, p_notes, v_uid
  ) RETURNING id INTO v_batch_id;

  RETURN v_batch_id;
END;
$$;

-- RPC 2: create_sale() -> rejects NULL/inactive callers + keeps SI-only BIR posting
CREATE OR REPLACE FUNCTION public.create_sale(
  p_sale_date DATE,
  p_invoice_type public.invoice_type,
  p_fulfillment_type public.fulfillment_type,
  p_delivery_fee NUMERIC,
  p_is_consignment BOOLEAN,
  p_consignment_client_id UUID,
  p_items JSONB,
  p_payments JSONB DEFAULT '[]'::JSONB,
  p_notes TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_invoice_no TEXT;
  v_sale_id UUID;
  v_item JSONB;
  v_pay JSONB;
  v_variety RECORD;
  v_qty_kg NUMERIC(10,3);
  v_guide_price NUMERIC(12,4);
  v_applied_price NUMERIC(12,4);
  v_overridden BOOLEAN;
  v_line_total NUMERIC(12,2);
  v_rice_subtotal NUMERIC(12,2) := 0;
  v_sale_item_id UUID;
  v_needed_kg NUMERIC(10,3);
  v_take_kg NUMERIC(10,3);
  v_batch RECORD;
  v_item_cogs NUMERIC(12,4);
  v_total_paid NUMERIC(12,2) := 0;
  v_total_amount NUMERIC(12,2);
  v_pay_status public.payment_status;
  v_payment_id UUID;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role NOT IN ('staff', 'manager', 'admin') THEN
    RAISE EXCEPTION 'Unauthorized or inactive user account';
  END IF;

  IF p_items IS NULL OR COALESCE(jsonb_array_length(p_items), 0) = 0 THEN
    RAISE EXCEPTION 'Sale must include at least one item';
  END IF;

  IF p_invoice_type = 'SI' THEN
    v_invoice_no := nextval('public.si_invoice_seq')::TEXT;
  ELSE
    v_invoice_no := 'NSI-' || LPAD(nextval('public.nsi_invoice_seq')::TEXT, 3, '0');
  END IF;

  INSERT INTO public.sales (
    sale_date, invoice_type, invoice_no, fulfillment_type, delivery_fee,
    rice_subtotal, is_consignment, consignment_client_id,
    payment_status, amount_paid, notes, created_by
  ) VALUES (
    p_sale_date, p_invoice_type, v_invoice_no, p_fulfillment_type, COALESCE(p_delivery_fee, 0),
    0, p_is_consignment, p_consignment_client_id,
    'unpaid', 0, p_notes, v_uid
  ) RETURNING id INTO v_sale_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    SELECT * INTO v_variety FROM public.rice_varieties
    WHERE id = (v_item->>'rice_variety_id')::UUID AND is_active = TRUE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Rice variety not found or inactive';
    END IF;

    IF (v_item->>'unit') = 'SACK' THEN
      v_qty_kg := (v_item->>'qty_input')::NUMERIC * v_variety.sack_weight_kg;
      IF (v_item->>'qty_input')::NUMERIC >= 3 OR p_fulfillment_type = 'pickup' THEN
        v_guide_price := ROUND(v_variety.wholesale_sack_price / v_variety.sack_weight_kg, 4);
      ELSE
        v_guide_price := ROUND(v_variety.retail_sack_price / v_variety.sack_weight_kg, 4);
      END IF;
    ELSE
      v_qty_kg := (v_item->>'qty_input')::NUMERIC;
      v_guide_price := v_variety.retail_kg_price;
    END IF;

    v_applied_price := COALESCE((v_item->>'applied_price_per_kg')::NUMERIC, v_guide_price);
    v_overridden := (ABS(v_applied_price - v_guide_price) > 0.009);

    IF v_overridden AND v_role = 'staff' THEN
      RAISE EXCEPTION 'Staff are not authorized to override guide prices';
    END IF;

    v_line_total := ROUND(v_qty_kg * v_applied_price, 2);
    v_rice_subtotal := v_rice_subtotal + v_line_total;

    INSERT INTO public.sale_items (
      sale_id, rice_variety_id, qty_input, unit, qty_kg,
      guide_price_per_kg, applied_price_per_kg, price_overridden, line_total
    ) VALUES (
      v_sale_id, v_variety.id, (v_item->>'qty_input')::NUMERIC, (v_item->>'unit')::public.sale_unit,
      v_qty_kg, v_guide_price, v_applied_price, v_overridden, v_line_total
    ) RETURNING id INTO v_sale_item_id;

    v_needed_kg := v_qty_kg;
    v_item_cogs := 0;

    FOR v_batch IN
      SELECT id, remaining_kg, unit_cost_per_kg
      FROM public.stock_batches
      WHERE rice_variety_id = v_variety.id AND remaining_kg > 0
      ORDER BY received_date ASC, created_at ASC
      FOR UPDATE
    LOOP
      EXIT WHEN v_needed_kg <= 0;
      v_take_kg := LEAST(v_needed_kg, v_batch.remaining_kg);

      UPDATE public.stock_batches
      SET remaining_kg = remaining_kg - v_take_kg
      WHERE id = v_batch.id;

      INSERT INTO public.sale_fifo_allocations (sale_item_id, stock_batch_id, deducted_kg, unit_cost_per_kg)
      VALUES (v_sale_item_id, v_batch.id, v_take_kg, v_batch.unit_cost_per_kg);

      v_item_cogs := v_item_cogs + ROUND(v_take_kg * v_batch.unit_cost_per_kg, 4);
      v_needed_kg := v_needed_kg - v_take_kg;
    END LOOP;

    IF v_needed_kg > 0 THEN
      RAISE EXCEPTION 'Insufficient FIFO stock for rice code % (short by % kg)', v_variety.code, v_needed_kg;
    END IF;

    UPDATE public.sale_items SET total_fifo_cogs = v_item_cogs WHERE id = v_sale_item_id;
  END LOOP;

  v_total_amount := v_rice_subtotal + COALESCE(p_delivery_fee, 0);

  FOR v_pay IN SELECT * FROM jsonb_array_elements(COALESCE(p_payments, '[]'::JSONB))
  LOOP
    INSERT INTO public.sale_payments (
      sale_id, payment_date, method, amount, reference_no, recorded_by
    ) VALUES (
      v_sale_id, p_sale_date, (v_pay->>'method')::public.payment_method,
      (v_pay->>'amount')::NUMERIC, v_pay->>'reference_no', v_uid
    ) RETURNING id INTO v_payment_id;

    v_total_paid := v_total_paid + (v_pay->>'amount')::NUMERIC;

    IF p_invoice_type = 'SI' THEN
      INSERT INTO public.bir_ledger_entries
        (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
      VALUES
        ('CRJ', p_sale_date, v_invoice_no, 'Sale Payment (' || (v_pay->>'method') || ')', CASE WHEN (v_pay->>'method') = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, (v_pay->>'amount')::NUMERIC, 0, 'payment', v_payment_id, v_uid),
        ('CRJ', p_sale_date, v_invoice_no, 'Sale Revenue / Collection', CASE WHEN p_is_consignment THEN 'Accounts Receivable - Consignment' ELSE 'Sales Revenue' END, 0, (v_pay->>'amount')::NUMERIC, 'payment', v_payment_id, v_uid),
        ('GL',  p_sale_date, v_invoice_no, 'Sale Payment (' || (v_pay->>'method') || ')', CASE WHEN (v_pay->>'method') = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, (v_pay->>'amount')::NUMERIC, 0, 'payment', v_payment_id, v_uid),
        ('GL',  p_sale_date, v_invoice_no, 'Sale Revenue / Collection', CASE WHEN p_is_consignment THEN 'Accounts Receivable - Consignment' ELSE 'Sales Revenue' END, 0, (v_pay->>'amount')::NUMERIC, 'payment', v_payment_id, v_uid);
    END IF;
  END LOOP;

  IF NOT p_is_consignment AND v_total_paid < v_total_amount THEN
    RAISE EXCEPTION 'Non-consignment sales must be fully paid (due: %, paid: %)', v_total_amount, v_total_paid;
  END IF;

  IF v_total_paid >= v_total_amount THEN
    v_pay_status := 'paid';
  ELSIF v_total_paid > 0 THEN
    v_pay_status := 'partial';
  ELSE
    v_pay_status := 'unpaid';
  END IF;

  UPDATE public.sales
  SET rice_subtotal = v_rice_subtotal,
      amount_paid = v_total_paid,
      payment_status = v_pay_status
  WHERE id = v_sale_id;

  IF p_is_consignment AND p_invoice_type = 'SI' THEN
    INSERT INTO public.bir_ledger_entries
      (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
    VALUES
      ('GJ', p_sale_date, v_invoice_no, 'B2B Consignment Delivery', 'Accounts Receivable - Consignment', v_total_amount, 0, 'sale', v_sale_id, v_uid),
      ('GJ', p_sale_date, v_invoice_no, 'B2B Consignment Delivery', 'Sales Revenue', 0, v_total_amount, 'sale', v_sale_id, v_uid),
      ('GL', p_sale_date, v_invoice_no, 'B2B Consignment Delivery', 'Accounts Receivable - Consignment', v_total_amount, 0, 'sale', v_sale_id, v_uid),
      ('GL', p_sale_date, v_invoice_no, 'B2B Consignment Delivery', 'Sales Revenue', 0, v_total_amount, 'sale', v_sale_id, v_uid);
  END IF;

  RETURN v_sale_id;
END;
$$;

-- RPC 3: void_sale() -> Manila date + accurate split Cash / GCash / partial AR reversals
CREATE OR REPLACE FUNCTION public.void_sale(
  p_sale_id UUID,
  p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_sale RECORD;
  v_snapshot JSONB;
  v_alloc RECORD;
  v_void_date DATE := (NOW() AT TIME ZONE 'Asia/Manila')::DATE;
  v_cash_paid NUMERIC(12,2) := 0;
  v_online_paid NUMERIC(12,2) := 0;
  v_unpaid_ar NUMERIC(12,2) := 0;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role NOT IN ('manager', 'admin') THEN
    RAISE EXCEPTION 'Only active Manager or Admin users can void sales';
  END IF;
  IF LENGTH(TRIM(COALESCE(p_reason, ''))) = 0 THEN
    RAISE EXCEPTION 'A void/cancel reason is required';
  END IF;

  SELECT * INTO v_sale FROM public.sales WHERE id = p_sale_id FOR UPDATE;
  IF NOT FOUND OR v_sale.status = 'voided' THEN
    RAISE EXCEPTION 'Active sale not found';
  END IF;

  -- Measure collected cash/online breakdown BEFORE voiding payments
  SELECT
    COALESCE(SUM(amount) FILTER (WHERE method = 'cash'), 0),
    COALESCE(SUM(amount) FILTER (WHERE method IN ('gcash', 'bank_transfer')), 0)
  INTO v_cash_paid, v_online_paid
  FROM public.sale_payments
  WHERE sale_id = p_sale_id AND status = 'active';

  v_unpaid_ar := CASE
    WHEN v_sale.is_consignment THEN GREATEST(v_sale.total_amount - COALESCE(v_sale.amount_paid, 0), 0)
    ELSE 0
  END;

  SELECT jsonb_build_object(
    'sale', to_jsonb(v_sale),
    'items', COALESCE((SELECT jsonb_agg(to_jsonb(si)) FROM public.sale_items si WHERE si.sale_id = p_sale_id), '[]'::JSONB),
    'payments', COALESCE((SELECT jsonb_agg(to_jsonb(sp)) FROM public.sale_payments sp WHERE sp.sale_id = p_sale_id), '[]'::JSONB)
  ) INTO v_snapshot;

  FOR v_alloc IN
    SELECT sfa.stock_batch_id, sfa.deducted_kg
    FROM public.sale_fifo_allocations sfa
    JOIN public.sale_items si ON si.id = sfa.sale_item_id
    WHERE si.sale_id = p_sale_id
  LOOP
    UPDATE public.stock_batches
    SET remaining_kg = remaining_kg + v_alloc.deducted_kg
    WHERE id = v_alloc.stock_batch_id;
  END LOOP;

  UPDATE public.sales SET status = 'voided', updated_at = NOW() WHERE id = p_sale_id;
  UPDATE public.sale_payments SET status = 'voided' WHERE sale_id = p_sale_id;

  INSERT INTO public.void_audit_logs (record_type, record_id, original_snapshot, reason, voided_by)
  VALUES ('sale', p_sale_id, v_snapshot, TRIM(p_reason), v_uid);

  IF v_sale.invoice_type = 'SI' THEN
    INSERT INTO public.bir_ledger_entries
      (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
    VALUES
      ('GJ', v_void_date, v_sale.invoice_no, 'VOID REVERSAL: ' || TRIM(p_reason), 'Sales Returns & Allowances / Void', v_sale.total_amount, 0, 'void_reversal', p_sale_id, v_uid),
      ('GL', v_void_date, v_sale.invoice_no, 'VOID REVERSAL: ' || TRIM(p_reason), 'Sales Returns & Allowances / Void', v_sale.total_amount, 0, 'void_reversal', p_sale_id, v_uid);

    IF v_cash_paid > 0 THEN
      INSERT INTO public.bir_ledger_entries
        (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
      VALUES
        ('GJ', v_void_date, v_sale.invoice_no, 'VOID REVERSAL (Cash): ' || TRIM(p_reason), 'Cash on Hand', 0, v_cash_paid, 'void_reversal', p_sale_id, v_uid),
        ('GL', v_void_date, v_sale.invoice_no, 'VOID REVERSAL (Cash): ' || TRIM(p_reason), 'Cash on Hand', 0, v_cash_paid, 'void_reversal', p_sale_id, v_uid);
    END IF;

    IF v_online_paid > 0 THEN
      INSERT INTO public.bir_ledger_entries
        (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
      VALUES
        ('GJ', v_void_date, v_sale.invoice_no, 'VOID REVERSAL (GCash/Bank): ' || TRIM(p_reason), 'Cash in Bank / GCash', 0, v_online_paid, 'void_reversal', p_sale_id, v_uid),
        ('GL', v_void_date, v_sale.invoice_no, 'VOID REVERSAL (GCash/Bank): ' || TRIM(p_reason), 'Cash in Bank / GCash', 0, v_online_paid, 'void_reversal', p_sale_id, v_uid);
    END IF;

    IF v_unpaid_ar > 0 THEN
      INSERT INTO public.bir_ledger_entries
        (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
      VALUES
        ('GJ', v_void_date, v_sale.invoice_no, 'VOID REVERSAL (Consignment AR): ' || TRIM(p_reason), 'Accounts Receivable - Consignment', 0, v_unpaid_ar, 'void_reversal', p_sale_id, v_uid),
        ('GL', v_void_date, v_sale.invoice_no, 'VOID REVERSAL (Consignment AR): ' || TRIM(p_reason), 'Accounts Receivable - Consignment', 0, v_unpaid_ar, 'void_reversal', p_sale_id, v_uid);
    END IF;
  END IF;
END;
$$;

-- RPC 4: record_consignment_payment() -> rejects NULL/inactive callers
CREATE OR REPLACE FUNCTION public.record_consignment_payment(
  p_sale_id UUID,
  p_payment_date DATE,
  p_method public.payment_method,
  p_amount NUMERIC,
  p_reference_no TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_sale RECORD;
  v_new_paid NUMERIC(12,2);
  v_new_status public.payment_status;
  v_payment_id UUID;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role NOT IN ('staff', 'manager', 'admin') THEN
    RAISE EXCEPTION 'Unauthorized or inactive user account';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Payment amount must be greater than zero';
  END IF;

  SELECT * INTO v_sale FROM public.sales WHERE id = p_sale_id FOR UPDATE;
  IF NOT FOUND OR v_sale.status <> 'active' OR NOT v_sale.is_consignment THEN
    RAISE EXCEPTION 'Active consignment sale not found';
  END IF;

  v_new_paid := v_sale.amount_paid + p_amount;
  IF v_new_paid > v_sale.total_amount THEN
    RAISE EXCEPTION 'Payment exceeds remaining balance (remaining: %)', (v_sale.total_amount - v_sale.amount_paid);
  END IF;

  v_new_status := CASE WHEN v_new_paid >= v_sale.total_amount THEN 'paid' ELSE 'partial' END;

  INSERT INTO public.sale_payments (
    sale_id, payment_date, method, amount, reference_no, notes, recorded_by
  ) VALUES (
    p_sale_id, p_payment_date, p_method, p_amount, p_reference_no, p_notes, v_uid
  ) RETURNING id INTO v_payment_id;

  UPDATE public.sales
  SET amount_paid = v_new_paid,
      payment_status = v_new_status,
      updated_at = NOW()
  WHERE id = p_sale_id;

  IF v_sale.invoice_type = 'SI' THEN
    INSERT INTO public.bir_ledger_entries
      (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
    VALUES
      ('CRJ', p_payment_date, v_sale.invoice_no, 'Consignment Collection (' || p_method || ')', CASE WHEN p_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, p_amount, 0, 'payment', v_payment_id, v_uid),
      ('CRJ', p_payment_date, v_sale.invoice_no, 'Consignment Collection', 'Accounts Receivable - Consignment', 0, p_amount, 'payment', v_payment_id, v_uid),
      ('GL',  p_payment_date, v_sale.invoice_no, 'Consignment Collection (' || p_method || ')', CASE WHEN p_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, p_amount, 0, 'payment', v_payment_id, v_uid),
      ('GL',  p_payment_date, v_sale.invoice_no, 'Consignment Collection', 'Accounts Receivable - Consignment', 0, p_amount, 'payment', v_payment_id, v_uid);
  END IF;

  RETURN v_payment_id;
END;
$$;

-- RPC 5: record_expense() -> rejects NULL/inactive + blocks manual 'COGS' category
CREATE OR REPLACE FUNCTION public.record_expense(
  p_expense_date DATE,
  p_invoice_no TEXT,
  p_category public.expense_category,
  p_description TEXT,
  p_payment_method public.payment_method,
  p_amount NUMERIC,
  p_reference_no TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_expense_id UUID;
  v_debit_account TEXT;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role NOT IN ('staff', 'manager', 'admin') THEN
    RAISE EXCEPTION 'Unauthorized or inactive user account';
  END IF;
  IF p_category = 'COGS' THEN
    RAISE EXCEPTION 'COGS restock expenses must be recorded via receive_stock() to maintain FIFO batches';
  END IF;
  IF p_category = 'PERSONAL_WITHDRAWAL' AND v_role <> 'admin' THEN
    RAISE EXCEPTION 'Only Admin/Owner can record personal withdrawals';
  END IF;

  INSERT INTO public.expenses (
    expense_date, invoice_no, category, description,
    payment_method, reference_no, amount, payment_status, notes, created_by
  ) VALUES (
    p_expense_date, p_invoice_no, p_category, p_description,
    p_payment_method, p_reference_no, p_amount, 'paid', p_notes, v_uid
  ) RETURNING id INTO v_expense_id;

  IF p_category = 'PERSONAL_WITHDRAWAL' THEN
    INSERT INTO public.capital_entries (
      entry_date, reference_no, entry_type, payment_method, amount, description, linked_expense_id, created_by
    ) VALUES (
      p_expense_date, p_invoice_no, 'owner_withdrawal', p_payment_method, p_amount, p_description, v_expense_id, v_uid
    );
    v_debit_account := 'Owner Drawings';
  ELSE
    v_debit_account := 'Operating Expense - ' || p_category::TEXT;
  END IF;

  INSERT INTO public.bir_ledger_entries
    (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
  VALUES
    ('CDJ', p_expense_date, p_invoice_no, p_description, v_debit_account, p_amount, 0, 'expense', v_expense_id, v_uid),
    ('CDJ', p_expense_date, p_invoice_no, p_description, CASE WHEN p_payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, 0, p_amount, 'expense', v_expense_id, v_uid),
    ('GL',  p_expense_date, p_invoice_no, p_description, v_debit_account, p_amount, 0, 'expense', v_expense_id, v_uid),
    ('GL',  p_expense_date, p_invoice_no, p_description, CASE WHEN p_payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, 0, p_amount, 'expense', v_expense_id, v_uid);

  RETURN v_expense_id;
END;
$$;

-- RPC 6: void_expense() -> Manila date + exact Owner Drawings reversal account
CREATE OR REPLACE FUNCTION public.void_expense(
  p_expense_id UUID,
  p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_exp RECORD;
  v_void_date DATE := (NOW() AT TIME ZONE 'Asia/Manila')::DATE;
  v_credit_account TEXT;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role NOT IN ('manager', 'admin') THEN
    RAISE EXCEPTION 'Only active Manager or Admin users can void expenses';
  END IF;
  IF LENGTH(TRIM(COALESCE(p_reason, ''))) = 0 THEN
    RAISE EXCEPTION 'A void/cancel reason is required';
  END IF;

  SELECT * INTO v_exp FROM public.expenses WHERE id = p_expense_id FOR UPDATE;
  IF NOT FOUND OR v_exp.status = 'voided' THEN
    RAISE EXCEPTION 'Active expense not found';
  END IF;
  IF v_exp.category = 'COGS' THEN
    RAISE EXCEPTION 'COGS restock expenses must be adjusted via Inventory batch reversal to protect FIFO integrity';
  END IF;
  IF v_exp.category = 'PERSONAL_WITHDRAWAL' AND v_role <> 'admin' THEN
    RAISE EXCEPTION 'Only Admin/Owner can void personal withdrawals';
  END IF;

  UPDATE public.expenses SET status = 'voided', updated_at = NOW() WHERE id = p_expense_id;
  UPDATE public.capital_entries SET status = 'voided', updated_at = NOW() WHERE linked_expense_id = p_expense_id;

  INSERT INTO public.void_audit_logs (record_type, record_id, original_snapshot, reason, voided_by)
  VALUES ('expense', p_expense_id, to_jsonb(v_exp), TRIM(p_reason), v_uid);

  v_credit_account := CASE
    WHEN v_exp.category = 'PERSONAL_WITHDRAWAL' THEN 'Owner Drawings'
    ELSE 'Operating Expense - ' || v_exp.category::TEXT
  END;

  INSERT INTO public.bir_ledger_entries
    (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
  VALUES
    ('GJ', v_void_date, v_exp.invoice_no, 'VOID EXPENSE REVERSAL: ' || TRIM(p_reason), CASE WHEN v_exp.payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, v_exp.amount, 0, 'void_reversal', p_expense_id, v_uid),
    ('GJ', v_void_date, v_exp.invoice_no, 'VOID EXPENSE REVERSAL: ' || TRIM(p_reason), v_credit_account, 0, v_exp.amount, 'void_reversal', p_expense_id, v_uid),
    ('GL', v_void_date, v_exp.invoice_no, 'VOID EXPENSE REVERSAL: ' || TRIM(p_reason), CASE WHEN v_exp.payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, v_exp.amount, 0, 'void_reversal', p_expense_id, v_uid),
    ('GL', v_void_date, v_exp.invoice_no, 'VOID EXPENSE REVERSAL: ' || TRIM(p_reason), v_credit_account, 0, v_exp.amount, 'void_reversal', p_expense_id, v_uid);
END;
$$;

-- RPC 7: record_capital_entry() -> Admin-only capital contribution/opening + GJ/GL posting
CREATE OR REPLACE FUNCTION public.record_capital_entry(
  p_entry_date DATE,
  p_entry_type public.capital_entry_type,
  p_amount NUMERIC,
  p_description TEXT,
  p_payment_method public.payment_method DEFAULT 'cash',
  p_reference_no TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role public.user_role := public.current_user_role();
  v_uid UUID := auth.uid();
  v_cap_id UUID;
BEGIN
  IF v_uid IS NULL OR v_role IS NULL OR v_role <> 'admin' THEN
    RAISE EXCEPTION 'Only active Admin/Owner can record capital entries';
  END IF;
  IF p_entry_type = 'owner_withdrawal' THEN
    RAISE EXCEPTION 'Use record_expense(PERSONAL_WITHDRAWAL) for owner withdrawals so Cashbook and CDJ stay linked';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Capital amount must be greater than zero';
  END IF;
  IF LENGTH(TRIM(COALESCE(p_description, ''))) = 0 THEN
    RAISE EXCEPTION 'Capital entry description is required';
  END IF;

  INSERT INTO public.capital_entries (
    entry_date, reference_no, entry_type, payment_method, amount, description, created_by
  ) VALUES (
    p_entry_date, p_reference_no, p_entry_type, p_payment_method, p_amount, TRIM(p_description), v_uid
  ) RETURNING id INTO v_cap_id;

  INSERT INTO public.bir_ledger_entries
    (book_type, entry_date, reference_no, particulars, account_title, debit, credit, source_type, source_id, created_by)
  VALUES
    ('GJ', p_entry_date, p_reference_no, TRIM(p_description), CASE WHEN p_payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, p_amount, 0, 'capital', v_cap_id, v_uid),
    ('GJ', p_entry_date, p_reference_no, TRIM(p_description), 'Owner''s Capital', 0, p_amount, 'capital', v_cap_id, v_uid),
    ('GL', p_entry_date, p_reference_no, TRIM(p_description), CASE WHEN p_payment_method = 'cash' THEN 'Cash on Hand' ELSE 'Cash in Bank / GCash' END, p_amount, 0, 'capital', v_cap_id, v_uid),
    ('GL', p_entry_date, p_reference_no, TRIM(p_description), 'Owner''s Capital', 0, p_amount, 'capital', v_cap_id, v_uid);

  RETURN v_cap_id;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. LOCK DOWN FUNCTION EXECUTION GRANTS (authenticated only)
-- -----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.receive_stock(UUID, UUID, DATE, NUMERIC, NUMERIC, public.payment_method, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.receive_stock(UUID, UUID, DATE, NUMERIC, NUMERIC, public.payment_method, TEXT, TEXT, BOOLEAN, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.create_sale(DATE, public.invoice_type, public.fulfillment_type, NUMERIC, BOOLEAN, UUID, JSONB, JSONB, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_sale(DATE, public.invoice_type, public.fulfillment_type, NUMERIC, BOOLEAN, UUID, JSONB, JSONB, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.void_sale(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.void_sale(UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.record_consignment_payment(UUID, DATE, public.payment_method, NUMERIC, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_consignment_payment(UUID, DATE, public.payment_method, NUMERIC, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.record_expense(DATE, TEXT, public.expense_category, TEXT, public.payment_method, NUMERIC, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_expense(DATE, TEXT, public.expense_category, TEXT, public.payment_method, NUMERIC, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.void_expense(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.void_expense(UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.record_capital_entry(DATE, public.capital_entry_type, NUMERIC, TEXT, public.payment_method, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_capital_entry(DATE, public.capital_entry_type, NUMERIC, TEXT, public.payment_method, TEXT) TO authenticated;

-- -----------------------------------------------------------------------------
-- GO-LIVE REMINDER (Run once manually before production launch):
-- Align invoice sequences with EJBL Bigasan's current physical receipt booklet:
--   SELECT setval('public.si_invoice_seq', <LAST_PHYSICAL_SI_NUMBER>, true);
--   SELECT setval('public.nsi_invoice_seq', <LAST_NSI_NUMBER>, true);
-- -----------------------------------------------------------------------------

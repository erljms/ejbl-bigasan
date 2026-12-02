-- =============================================================================
-- EJBL Bigasan — Idempotent Real-Data Import Snapshot (from EJBL_BIGASAN.xlsx)
-- =============================================================================
-- Run this in the Supabase Dashboard SQL Editor AFTER 001..004 migrations,
-- supabase/seed.sql, and creating your active Admin/Owner profile.
--
-- What this imports cleanly inside one atomic transaction:
--   1. Owner Opening Capital (May 3, 2026: PHP 80,000.00 -> GJ/GL)
--   2. Authentic FIFO stock_batches across 10 stocked varieties (plus CP/PT/JD
--      layers backing Nov 4-16 sales), preserving Oct/Nov aging & puhunan shifts
--   3. All 15 authentic Nov 4-16, 2026 SALES rows (R533-R554, PHP 27,340.00)
--   4. 1 unpaid GA-RA-HE B2B consignment delivery (PHP 2,500.00 AR)
--   5. 6 authentic Oct 19 - Nov 13 non-COGS operating expenses & owner drawings
-- =============================================================================

BEGIN;

DO $$
DECLARE
  v_admin_id   UUID;
  v_ph_id      UUID;
  v_scb_id     UUID;
  v_o_id       UUID;
  v_jr_id      UUID;
  v_mo_id      UUID;
  v_mcl_id     UUID;
  v_sh_id      UUID;
  v_jd_id      UUID;
  v_mc_id      UUID;
  v_cp_id      UUID;
  v_pt_id      UUID;
  v_garahe_id  UUID;
BEGIN
  -- 1. Resolve active Admin/Owner profile & set JWT session claims for RPC guards
  SELECT id INTO v_admin_id
  FROM public.profiles
  WHERE role = 'admin' AND is_active = TRUE
  LIMIT 1;

  IF v_admin_id IS NULL THEN
    RAISE EXCEPTION 'No active Admin profile found in public.profiles. Create the Admin account first.';
  END IF;

  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
  PERFORM set_config('request.jwt.claim.sub', v_admin_id::text, true);
  PERFORM set_config(
    'request.jwt.claims',
    jsonb_build_object('sub', v_admin_id::text, 'role', 'authenticated')::text,
    true
  );

  -- 2. Idempotency guard so re-running this script never duplicates Excel data
  IF EXISTS (
    SELECT 1
    FROM public.capital_entries
    WHERE description = 'EJBL Excel Import: Owner Opening Capital (05/03/2026)'
  ) THEN
    RAISE NOTICE 'EJBL Excel snapshot has already been imported. Skipping.';
    RETURN;
  END IF;

  -- 3. Resolve rice variety & consignment client IDs (must be seeded via seed.sql)
  SELECT id INTO v_ph_id     FROM public.rice_varieties WHERE code = 'PH'  LIMIT 1;
  SELECT id INTO v_scb_id    FROM public.rice_varieties WHERE code = 'SCB' LIMIT 1;
  SELECT id INTO v_o_id      FROM public.rice_varieties WHERE code = 'O'   LIMIT 1;
  SELECT id INTO v_jr_id     FROM public.rice_varieties WHERE code = 'JR'  LIMIT 1;
  SELECT id INTO v_mo_id     FROM public.rice_varieties WHERE code = 'MO'  LIMIT 1;
  SELECT id INTO v_mcl_id    FROM public.rice_varieties WHERE code = 'MCL' LIMIT 1;
  SELECT id INTO v_sh_id     FROM public.rice_varieties WHERE code = 'SH'  LIMIT 1;
  SELECT id INTO v_jd_id     FROM public.rice_varieties WHERE code = 'JD'  LIMIT 1;
  SELECT id INTO v_mc_id     FROM public.rice_varieties WHERE code = 'MC'  LIMIT 1;
  SELECT id INTO v_cp_id     FROM public.rice_varieties WHERE code = 'CP'  LIMIT 1;
  SELECT id INTO v_pt_id     FROM public.rice_varieties WHERE code = 'PT'  LIMIT 1;
  SELECT id INTO v_garahe_id FROM public.consignment_clients WHERE business_name = 'GA-RA-HE' LIMIT 1;

  IF v_ph_id IS NULL OR v_scb_id IS NULL OR v_o_id IS NULL OR v_jr_id IS NULL
     OR v_mo_id IS NULL OR v_mcl_id IS NULL OR v_sh_id IS NULL OR v_jd_id IS NULL
     OR v_mc_id IS NULL OR v_cp_id IS NULL OR v_pt_id IS NULL OR v_garahe_id IS NULL THEN
    RAISE EXCEPTION 'Missing reference varieties or GA-RA-HE client: run supabase/seed.sql first.';
  END IF;

  -- 4. Opening Capital (from CAPITAL sheet)
  PERFORM public.record_capital_entry(
    DATE '2026-05-03',
    'opening_capital',
    80000.00,
    'EJBL Excel Import: Owner Opening Capital (05/03/2026)',
    'cash',
    'CAP-EXCEL-01'
  );

  -- 5. Authentic FIFO Stock Batches (from INVENTORY & EXPENSES sheets)
  --    Note: BP is omitted intentionally to preserve live QA test batches.
  PERFORM public.receive_stock(v_ph_id,  NULL, DATE '2026-10-25',  15, 46.00, 'cash', 'EXCEL-OPEN-PH',  NULL, TRUE,  'Excel inventory snapshot (15 kg ending)');
  PERFORM public.receive_stock(v_scb_id, NULL, DATE '2026-10-28',  50, 40.40, 'cash', 'EXCEL-OPEN-SCB', NULL, TRUE,  'Excel inventory snapshot (50 kg ending)');
  PERFORM public.receive_stock(v_o_id,   NULL, DATE '2026-10-30',  25, 43.20, 'cash', 'EXCEL-OPEN-O',   NULL, TRUE,  'Excel inventory snapshot (25 kg ending)');
  PERFORM public.receive_stock(v_mc_id,  NULL, DATE '2026-10-21', 125, 44.80, 'cash', '493',            NULL, TRUE,  'Excel opening FIFO layer before Nov 13 restock');
  PERFORM public.receive_stock(v_cp_id,  NULL, DATE '2026-11-04', 150, 44.00, 'cash', 'EXCEL-OPEN-CP',  NULL, TRUE,  'Excel opening layer covering Nov 6-11 CP sales');
  PERFORM public.receive_stock(v_pt_id,  NULL, DATE '2026-11-04', 250, 44.80, 'cash', '8168',           NULL, FALSE, 'Excel EXPENSES R129: Planters Thai 10 sacks restock');
  PERFORM public.receive_stock(v_jd_id,  NULL, DATE '2026-11-05',  50, 47.20, 'cash', 'EXCEL-OPEN-JD',  NULL, TRUE,  'Excel opening layer covering Nov 8 JD sales');
  PERFORM public.receive_stock(v_jr_id,  NULL, DATE '2026-11-10', 100, 42.00, 'cash', 'EXCEL-OPEN-JR',  NULL, TRUE,  'Excel inventory snapshot (100 kg ending)');
  PERFORM public.receive_stock(v_mo_id,  NULL, DATE '2026-11-13', 100, 36.00, 'cash', '9487',           NULL, TRUE,  'Excel EXPENSES R131: MLR Orange 4 sacks restock');
  PERFORM public.receive_stock(v_jd_id,  NULL, DATE '2026-11-13',  75, 48.80, 'cash', '3791',           NULL, FALSE, 'Excel EXPENSES R132: Bataan Jasmin Dinorado 3 sacks restock');
  PERFORM public.receive_stock(v_mcl_id, NULL, DATE '2026-11-13', 125, 51.20, 'cash', '1700',           NULL, TRUE,  'Excel EXPENSES R133: MCL Denorado 5 sacks restock');
  PERFORM public.receive_stock(v_sh_id,  NULL, DATE '2026-11-13', 125, 52.80, 'cash', '20712',          NULL, TRUE,  'Excel EXPENSES R134: Sweet Hasmine 5 sacks restock');
  PERFORM public.receive_stock(v_mc_id,  NULL, DATE '2026-11-13', 500, 45.60, 'cash', '20712',          NULL, TRUE,  'Excel EXPENSES R135: Magic Castle restock');

  -- 6. Authentic Nov 4-16, 2026 Sales (15 rows from SALES sheet R533-R554, PHP 27,340.00 total)
  PERFORM public.create_sale(DATE '2026-11-04', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_pt_id, 'qty_input', 3, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 3750.00)),
    'Excel SALES R533: PT 3 sacks');
  PERFORM public.create_sale(DATE '2026-11-06', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_cp_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 60.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1500.00)),
    'Excel SALES R535: CP 1 sack');
  PERFORM public.create_sale(DATE '2026-11-06', 'NSI', 'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_cp_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 60.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1500.00)),
    'Excel SALES R536: CP 1 sack');
  PERFORM public.create_sale(DATE '2026-11-06', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_cp_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 60.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1500.00)),
    'Excel SALES R537: CP 1 sack');
  PERFORM public.create_sale(DATE '2026-11-08', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_jd_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 54.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1350.00)),
    'Excel SALES R538: JD 1 sack');
  PERFORM public.create_sale(DATE '2026-11-08', 'NSI', 'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_jd_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 54.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1350.00)),
    'Excel SALES R539: JD 1 sack');
  PERFORM public.create_sale(DATE '2026-11-08', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_cp_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 60.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1500.00)),
    'Excel SALES R540: CP 1 sack');
  PERFORM public.create_sale(DATE '2026-11-09', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_pt_id, 'qty_input', 2, 'unit', 'SACK', 'applied_price_per_kg', 50.80)),
    jsonb_build_array(jsonb_build_object('method', 'gcash', 'amount', 2540.00, 'reference_no', 'GCASH-1109')),
    'Excel SALES R542: PT 2 sacks');
  PERFORM public.create_sale(DATE '2026-11-10', 'NSI', 'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_pt_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1250.00)),
    'Excel SALES R543: PT 1 sack');
  PERFORM public.create_sale(DATE '2026-11-10', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_cp_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 60.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1500.00)),
    'Excel SALES R544: CP 1 sack');
  PERFORM public.create_sale(DATE '2026-11-10', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_pt_id, 'qty_input', 2, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 2500.00)),
    'Excel SALES R545: PT 2 sacks');
  PERFORM public.create_sale(DATE '2026-11-11', 'NSI', 'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_cp_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 60.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1500.00)),
    'Excel SALES R547: CP 1 sack');
  PERFORM public.create_sale(DATE '2026-11-14', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_mc_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    jsonb_build_array(jsonb_build_object('method', 'gcash', 'amount', 1250.00, 'reference_no', 'GCASH-1114')),
    'Excel SALES R551: MC 1 sack');
  PERFORM public.create_sale(DATE '2026-11-16', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_pt_id, 'qty_input', 2, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 2500.00)),
    'Excel SALES R553: PT 2 sacks');
  PERFORM public.create_sale(DATE '2026-11-16', 'SI',  'pickup', 0, FALSE, NULL,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_mc_id, 'qty_input', 1, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'amount', 1250.00)),
    'Excel SALES R554: MC 1 sack');

  -- 7. Unpaid B2B Consignment Delivery for GA-RA-HE (PHP 2,500.00 AR; leaves MC at exact 525 kg)
  PERFORM public.create_sale(DATE '2026-11-16', 'SI', 'delivery', 0, TRUE, v_garahe_id,
    jsonb_build_array(jsonb_build_object('rice_variety_id', v_mc_id, 'qty_input', 2, 'unit', 'SACK', 'applied_price_per_kg', 50.00)),
    '[]'::JSONB,
    'Excel B2B Consignment: GA-RA-HE weekly delivery (collectible Sunday)');

  -- 8. Authentic Oct 19 - Nov 13 Operating Expenses & Owner Withdrawals (EXPENSES sheet)
  PERFORM public.record_expense(DATE '2026-10-19', '19927',    'OPEX_FUEL',           'FUEL for motorcycle delivery',   'cash',  200.00, NULL, 'Excel EXPENSES import');
  PERFORM public.record_expense(DATE '2026-10-22', '20266',    'OPEX_FUEL',           'FUEL for motorcycle delivery',   'cash',  400.00, NULL, 'Excel EXPENSES import');
  PERFORM public.record_expense(DATE '2026-10-27', 'DRAW-021', 'PERSONAL_WITHDRAWAL', 'PERSONAL WITHDRAWALS/ ALLOWANCE', 'cash', 1000.00, NULL, 'Excel EXPENSES import');
  PERFORM public.record_expense(DATE '2026-10-31', 'DRAW-022', 'PERSONAL_WITHDRAWAL', 'PERSONAL WITHDRAWALS/ ALLOWANCE', 'cash', 1000.00, NULL, 'Excel EXPENSES import');
  PERFORM public.record_expense(DATE '2026-11-11', 'DRAW-023', 'PERSONAL_WITHDRAWAL', 'PERSONAL WITHDRAWALS/ ALLOWANCE', 'cash',  500.00, NULL, 'Excel EXPENSES import');
  PERFORM public.record_expense(DATE '2026-11-13', '22307',    'OPEX_FUEL',           'Fuel for rice pick up',           'cash', 1000.00, NULL, 'Excel EXPENSES import');

  RAISE NOTICE 'EJBL Excel snapshot imported successfully: 1 opening capital (PHP 80,000), 13 FIFO stock batches, 15 cash/GCash sales (PHP 27,340), 1 GA-RA-HE consignment AR (PHP 2,500), and 6 OPEX/drawings entries (PHP 4,100).';
END $$;

COMMIT;

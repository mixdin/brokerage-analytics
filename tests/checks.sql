-- Проверки для свежего набора 2025 года. Ошибка останавливает запуск с ON_ERROR_STOP.
BEGIN;
SET LOCAL search_path = public;
SET LOCAL TIME ZONE 'Europe/Moscow';
DO $$
DECLARE
    tbl record;
    n int;
BEGIN
    SELECT count(*) INTO n FROM information_schema.tables
    WHERE table_schema='public' AND table_type='BASE TABLE';
    IF n <> 30 THEN RAISE EXCEPTION 'Ожидалось 30 таблиц, найдено %', n; END IF;
    FOR tbl IN SELECT tablename FROM pg_tables WHERE schemaname='public' LOOP
        EXECUTE format('SELECT count(*) FROM public.%I',tbl.tablename) INTO n;
        IF n=0 THEN RAISE EXCEPTION 'Нет данных в %',tbl.tablename; END IF;
    END LOOP;
    IF (SELECT count(*) FROM pg_trigger g JOIN pg_class c ON c.oid=g.tgrelid
        WHERE c.relnamespace='public'::regnamespace AND NOT g.tgisinternal AND g.tgenabled='O')<>11
    THEN RAISE EXCEPTION 'Проверьте 11 триггеров'; END IF;
    IF (SELECT count(*) FROM clients)<>100 OR (SELECT count(*) FROM accounts)<>120
    OR (SELECT count(*) FROM trades)<>1634 OR (SELECT count(*) FROM orders)<>1035
    THEN RAISE EXCEPTION 'Размер выборки изменился'; END IF;
    IF EXISTS (
        SELECT t.id FROM trades t JOIN orders o ON t.order_id=o.id
        LEFT JOIN account_tariffs a ON a.account_id=o.account_id
         AND t.trade_time>=a.valid_from AND (a.valid_until IS NULL OR t.trade_time<a.valid_until)
        LEFT JOIN tariffs f ON f.id=a.tariff_id
        GROUP BY t.id HAVING count(f.id)<>1 OR bool_or(t.fee<>round(t.price*t.quantity*f.fee_percent/100,4))
    ) THEN RAISE EXCEPTION 'Ошибка назначения тарифа или комиссии'; END IF;
    IF EXISTS (
        SELECT FROM orders o
        LEFT JOIN (SELECT order_id,sum(quantity) AS qty FROM trades GROUP BY order_id) x ON x.order_id=o.id
        LEFT JOIN (SELECT DISTINCT ON (order_id) order_id, status_id FROM order_events ORDER BY order_id,seq DESC) e ON e.order_id=o.id
        LEFT JOIN order_statuses s ON s.id=e.status_id
        WHERE s.id IS NULL OR x.qty>o.quantity OR ((s.code='filled')<>(coalesce(x.qty,0)=o.quantity))
    ) THEN RAISE EXCEPTION 'Статус не согласован с исполнениями'; END IF;
    IF EXISTS (SELECT FROM payouts p JOIN income_events e ON e.id=p.event_id
               WHERE p.gross_amount<>p.units*e.amount_per_unit)
    THEN RAISE EXCEPTION 'Неверная сумма выплаты'; END IF;
    IF (SELECT count(report_content) FROM report_requests)<>100
    OR (SELECT count(rejection_reason) FROM report_requests)<>5
    THEN RAISE EXCEPTION 'Проверьте формирование отчётов'; END IF;
    IF NOT EXISTS (SELECT FROM tax_lines WHERE version=2)
    THEN RAISE EXCEPTION 'Нет налоговых перерасчётов'; END IF;
    RAISE NOTICE 'Проверки пройдены';
END $$;
ROLLBACK;

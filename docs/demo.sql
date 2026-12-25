-- Выполнять в учебной базе после установки. Текст отчёта вернётся в результате INSERT.
BEGIN;
SET LOCAL search_path = public;
SET LOCAL TIME ZONE 'Europe/Moscow';

SELECT o.order_ref, e.seq, s.name, e.event_time
FROM orders o
JOIN order_events e ON e.order_id=o.id
JOIN order_statuses s ON s.id=e.status_id
WHERE o.order_ref='BUY-1-1'
ORDER BY e.seq;

INSERT INTO report_requests(account_id,type_id,from_date,to_date,request_time)
SELECT a.id,d.id,'2025-01-01','2025-12-31',CURRENT_TIMESTAMP
FROM accounts a CROSS JOIN document_types d
WHERE a.account_no='BR-000001' AND d.name='Брокерский отчёт'
RETURNING report_content;
ROLLBACK;

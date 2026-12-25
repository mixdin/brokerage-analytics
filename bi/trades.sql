-- Одна строка на исполнение. Для BI время переведено в московское.
SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

SELECT t.id AS trade_id, t.trade_time::date AS trade_date,
       t.trade_time::timestamp AS trade_time_msk,
       a.client_id, a.id AS account_id, o.id AS order_id,
       CASE WHEN o.is_buy THEN 'Покупка' ELSE 'Продажа' END AS side,
       CASE WHEN o.limit_price IS NULL THEN 'Рыночная' ELSE 'Лимитная' END AS order_type,
       l.ticker, e.code AS exchange, i.isin, i.name AS instrument,
       d.name AS industry, f.name AS tariff, f.version AS tariff_version,
       f.fee_percent, t.quantity, t.price, t.quantity * t.price AS turnover,
       t.fee AS commission
FROM trades t
JOIN orders o ON o.id = t.order_id
JOIN accounts a ON a.id = o.account_id
JOIN listings l ON l.id = o.listing_id
JOIN exchanges e ON e.id = l.exchange_id
JOIN instruments i ON i.id = l.instrument_id
JOIN issuers s ON s.id = i.issuer_id
JOIN industries d ON d.id = s.industry_id
JOIN account_tariffs h ON h.account_id = a.id
 AND t.trade_time >= h.valid_from
 AND (h.valid_until IS NULL OR t.trade_time < h.valid_until)
JOIN tariffs f ON f.id = h.tariff_id
WHERE t.trade_time >= '2025-01-01' AND t.trade_time < '2026-01-01'
ORDER BY t.id;

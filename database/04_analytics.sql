-- Однократная установка поверх заполненной public. Все объекты создаются атомарно.
BEGIN ISOLATION LEVEL REPEATABLE READ;
CREATE SCHEMA core;
CREATE SCHEMA mart;

-- Текущий срез справочников. Счета считаем отдельно от сделок.
CREATE VIEW core.dim_clients AS
SELECT c.id AS client_id, concat_ws(' ', c.surname, c.given_name, c.patronymic) AS client_name,
       c.city_id, count(a.id) AS accounts_count
FROM public.clients c LEFT JOIN public.accounts a ON a.client_id = c.id
GROUP BY c.id;

CREATE VIEW core.dim_instruments AS
SELECT i.id AS instrument_id, i.isin, i.name AS instrument,
       s.legal_name AS issuer, d.name AS industry
FROM public.instruments i
JOIN public.issuers s ON s.id = i.issuer_id
JOIN public.industries d ON d.id = s.industry_id;

-- Период действия тарифа включает начало и исключает конец.
CREATE VIEW core.fact_trades AS
SELECT t.id AS trade_id, t.trade_time AT TIME ZONE 'Europe/Moscow' AS trade_time_msk,
       (t.trade_time AT TIME ZONE 'Europe/Moscow')::date AS trade_date,
       a.client_id, a.id AS account_id, o.id AS order_id, o.is_buy,
       CASE WHEN o.is_buy THEN 'Покупка' ELSE 'Продажа' END AS side,
       CASE WHEN o.limit_price IS NULL THEN 'Рыночная' ELSE 'Лимитная' END AS order_type,
       l.ticker, e.code AS exchange, i.instrument_id, i.isin, i.instrument, i.issuer, i.industry,
       f.id AS tariff_id, f.name AS tariff, f.version AS tariff_version, f.fee_percent,
       t.quantity, t.price, t.quantity * t.price AS turnover, t.fee AS commission
FROM public.trades t
JOIN public.orders o ON o.id = t.order_id
JOIN public.accounts a ON a.id = o.account_id
JOIN public.listings l ON l.id = o.listing_id
JOIN public.exchanges e ON e.id = l.exchange_id
JOIN core.dim_instruments i ON i.instrument_id = l.instrument_id
LEFT JOIN public.account_tariffs h ON h.account_id = a.id
 AND t.trade_time >= h.valid_from AND (h.valid_until IS NULL OR t.trade_time < h.valid_until)
LEFT JOIN public.tariffs f ON f.id = h.tariff_id;

-- Статус и исполнения собираем независимо, избегая перемножения строк.
CREATE VIEW core.fact_orders AS
WITH latest AS (
    SELECT DISTINCT ON (order_id) order_id, status_id, event_time
    FROM public.order_events ORDER BY order_id, seq DESC
), fills AS (
    SELECT order_id, sum(quantity) AS executed_quantity FROM public.trades GROUP BY order_id
)
SELECT o.id AS order_id, a.client_id, o.account_id, l.instrument_id,
       (o.order_time AT TIME ZONE 'Europe/Moscow')::date AS order_date,
       CASE WHEN o.limit_price IS NULL THEN 'Рыночная' ELSE 'Лимитная' END AS order_type,
       o.quantity, coalesce(f.executed_quantity, 0) AS executed_quantity,
       s.code, s.is_final, extract(epoch FROM (e.event_time - o.order_time))/60 AS minutes_to_last_event
FROM public.orders o
JOIN public.accounts a ON a.id = o.account_id
JOIN public.listings l ON l.id = o.listing_id
LEFT JOIN latest e ON e.order_id = o.id
LEFT JOIN public.order_statuses s ON s.id = e.status_id
LEFT JOIN fills f ON f.order_id = o.id;

-- Единый годовой срез для сегментации и Парето. Включает клиентов без сделок.
CREATE VIEW core.client_activity AS
SELECT c.client_id, c.client_name, count(t.trade_id) AS trades_count,
       coalesce(sum(t.turnover), 0) AS turnover, coalesce(sum(t.commission), 0) AS commission
FROM core.dim_clients c
LEFT JOIN core.fact_trades t ON t.client_id = c.client_id
 AND t.trade_date >= DATE '2025-01-01' AND t.trade_date < DATE '2026-01-01'
GROUP BY c.client_id, c.client_name;

-- 1. Все города, включая города без клиентов.
CREATE MATERIALIZED VIEW mart.client_geography AS
SELECT ci.id AS city_id, co.name AS country, r.name AS region, ci.name AS city,
       count(c.client_id) AS clients_count, coalesce(sum(c.accounts_count), 0)::bigint AS accounts_count
FROM public.cities ci
JOIN public.regions r ON r.id = ci.region_id
JOIN public.countries co ON co.id = r.country_id
LEFT JOIN core.dim_clients c ON c.city_id = ci.id
GROUP BY ci.id, co.name, r.name;
CREATE UNIQUE INDEX geography_city ON mart.client_geography(city_id);

-- 2. Покупки по всем площадкам одной бумаги за год.
CREATE MATERIALIZED VIEW mart.instrument_performance AS
SELECT extract(year FROM trade_date)::int AS trade_year, instrument_id, instrument,
       string_agg(DISTINCT ticker, ', ' ORDER BY ticker) AS tickers, issuer, industry,
       count(*) AS trades_count, sum(quantity) AS units, sum(turnover) AS purchases,
       avg(turnover) AS avg_trade, count(DISTINCT client_id) AS buyers
FROM core.fact_trades WHERE is_buy
GROUP BY 1, instrument_id, instrument, issuer, industry;
CREATE UNIQUE INDEX instrument_year ON mart.instrument_performance(trade_year, instrument_id);

-- 3. Уникальные клиенты и счета считаются внутри версии за год.
CREATE MATERIALIZED VIEW mart.tariff_performance AS
SELECT extract(year FROM trade_date)::int AS trade_year, tariff_id, tariff, tariff_version, fee_percent,
       count(DISTINCT client_id) AS clients_count, count(DISTINCT account_id) AS accounts_count,
       count(*) AS trades_count, sum(turnover) AS turnover, sum(commission) AS revenue,
       avg(commission) AS avg_fee, sum(commission)/count(DISTINCT client_id) AS revenue_per_client
FROM core.fact_trades
GROUP BY 1, tariff_id, tariff, tariff_version, fee_percent;
CREATE UNIQUE INDEX tariff_year ON mart.tariff_performance(trade_year, tariff_id);

-- 4. Порог относится к обороту за весь 2025 год.
CREATE MATERIALIZED VIEW mart.client_segmentation AS
SELECT 2025 AS trade_year, client_id, trades_count, turnover, commission,
       CASE WHEN turnover >= 150000 THEN 'VIP'
            WHEN turnover >= 75000 THEN 'Активный'
            WHEN turnover >= 30000 THEN 'Средний'
            WHEN turnover > 0 THEN 'Начинающий'
            ELSE 'Неактивный' END AS segment
FROM core.client_activity;
CREATE UNIQUE INDEX segment_client ON mart.client_segmentation(trade_year, client_id);

-- 5. Календарь сохраняет пропущенные месяцы. MoM считается до округления.
CREATE MATERIALIZED VIEW mart.monthly_performance AS
WITH months AS (
    SELECT d::date AS month_date FROM generate_series(
        TIMESTAMP '2025-01-01', TIMESTAMP '2025-12-01', INTERVAL '1 month') d
), totals AS (
    SELECT m.month_date, count(DISTINCT t.client_id) AS active_clients, count(t.trade_id) AS trades_count,
           coalesce(sum(t.turnover) FILTER (WHERE is_buy), 0) AS purchases,
           coalesce(sum(t.turnover) FILTER (WHERE NOT is_buy), 0) AS sales,
           coalesce(sum(t.turnover), 0) AS turnover, coalesce(sum(t.commission), 0) AS revenue,
           avg(t.turnover) AS average_trade
    FROM months m LEFT JOIN core.fact_trades t
      ON t.trade_date >= m.month_date AND t.trade_date < m.month_date + INTERVAL '1 month'
    GROUP BY m.month_date
), previous AS (
    SELECT *, lag(turnover) OVER w AS prev_turnover, lag(revenue) OVER w AS prev_revenue
    FROM totals WINDOW w AS (ORDER BY month_date)
)
SELECT *, (turnover-prev_turnover)/nullif(prev_turnover,0)*100 AS turnover_mom_pct,
          (revenue-prev_revenue)/nullif(prev_revenue,0)*100 AS revenue_mom_pct
FROM previous;
CREATE UNIQUE INDEX monthly_date ON mart.monthly_performance(month_date);

-- 6. Одна заявка, последняя известная стадия и время до полного исполнения.
CREATE MATERIALIZED VIEW mart.order_execution AS
SELECT *, executed_quantity > 0 AS has_fills,
       code = 'cancelled' AND executed_quantity > 0 AS cancelled_after_fill,
       CASE WHEN code = 'filled' THEN minutes_to_last_event END AS execution_minutes
FROM core.fact_orders;
CREATE UNIQUE INDEX execution_order ON mart.order_execution(order_id);

-- 7. Включаем первого клиента, на котором достигнут порог 80%.
CREATE MATERIALIZED VIEW mart.revenue_concentration AS
WITH ranked AS (
    SELECT *, row_number() OVER w AS client_rank, count(*) OVER () AS total_clients,
           sum(commission) OVER () AS total_revenue,
           sum(commission) OVER (w ROWS UNBOUNDED PRECEDING) AS cumulative_revenue
    FROM core.client_activity WINDOW w AS (ORDER BY commission DESC, client_id)
)
SELECT 2025 AS trade_year, *,
       commission*100/nullif(total_revenue,0) AS revenue_share,
       cumulative_revenue*100/nullif(total_revenue,0) AS cumulative_share,
       client_rank*100.0/total_clients AS clients_share,
       CASE WHEN total_revenue=0 THEN 'Нет выручки'
            WHEN cumulative_revenue-commission < total_revenue*0.8 THEN 'Основные 80% выручки'
            ELSE 'Оставшиеся 20% выручки' END AS pareto_group,
       min(client_rank) FILTER (WHERE total_revenue>0 AND cumulative_revenue>=total_revenue*0.8)
           OVER () AS clients_to_80,
       sum(commission) FILTER (WHERE client_rank<=10) OVER ()*100/nullif(total_revenue,0) AS top10_pct
FROM ranked;
CREATE UNIQUE INDEX pareto_client ON mart.revenue_concentration(trade_year, client_id);
COMMIT;

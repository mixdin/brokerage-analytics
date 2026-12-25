SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №5
-- ЕЖЕМЕСЯЧНАЯ ДИНАМИКА ТОРГОВОЙ АКТИВНОСТИ
-- =========================================================

-- Цель: проанализировать изменение основных
-- бизнес-показателей брокера по месяцам.

-- Первый CTE рассчитывает показатели каждого месяца

WITH monthly_stats AS (

    SELECT

        -- Приводим дату каждой сделки к началу месяца
        DATE_TRUNC('month', t.trade_time)::DATE AS month_date,

        -- Количество уникальных активных клиентов
        COUNT(DISTINCT a.client_id) AS active_clients,

        COUNT(t.id) AS trades_count,

        -- Сумма покупок
        SUM(
            CASE
                WHEN o.is_buy = TRUE
                THEN t.quantity * t.price
                ELSE 0
            END
        ) AS purchases,

        -- Сумма продаж
        SUM(
            CASE
                WHEN o.is_buy = FALSE
                THEN t.quantity * t.price
                ELSE 0
            END
        ) AS sales,

        -- Общий торговый оборот
        SUM(t.quantity * t.price) AS turnover,

        -- Комиссионная выручка брокера
        SUM(t.fee) AS revenue,

        -- Средний размер сделки
        AVG(t.quantity * t.price) AS average_trade

    FROM trades t

    JOIN orders o
        ON t.order_id = o.id

    JOIN accounts a
        ON o.account_id = a.id

    WHERE t.trade_time >= '2025-01-01'
      AND t.trade_time < '2026-01-01'

    GROUP BY DATE_TRUNC('month', t.trade_time)::DATE

),

-- Создаём календарь, чтобы не потерять месяцы без сделок

calendar AS (

    SELECT
        d::DATE AS month_date

    FROM generate_series(
        DATE '2025-01-01',
        DATE '2025-12-01',
        INTERVAL '1 month'
    ) AS d

),

-- Получаем показатели предыдущего календарного месяца

monthly_dynamics AS (

    SELECT
        c.month_date,

        COALESCE(m.active_clients, 0) AS active_clients,
        COALESCE(m.trades_count, 0) AS trades_count,
        COALESCE(m.purchases, 0) AS purchases,
        COALESCE(m.sales, 0) AS sales,
        COALESCE(m.turnover, 0) AS turnover,
        COALESCE(m.revenue, 0) AS revenue,

        m.average_trade,

        -- Оборот предыдущего месяца
        LAG(COALESCE(m.turnover, 0)) OVER (
            ORDER BY c.month_date
        ) AS previous_turnover,

        -- Выручка предыдущего месяца
        LAG(COALESCE(m.revenue, 0)) OVER (
            ORDER BY c.month_date
        ) AS previous_revenue

    FROM calendar c

    LEFT JOIN monthly_stats m
        ON c.month_date = m.month_date

)

SELECT

    month_date AS "Месяц",

    active_clients AS "Активные клиенты",

    trades_count AS "Количество сделок",

    ROUND(purchases, 2) AS "Сумма покупок",

    ROUND(sales, 2) AS "Сумма продаж",

    ROUND(turnover, 2) AS "Торговый оборот",

    ROUND(revenue, 2) AS "Выручка брокера",

    ROUND(average_trade, 2) AS "Средняя сумма сделки",

    -- Изменение оборота относительно предыдущего месяца
    ROUND(
        (turnover - previous_turnover)
        / NULLIF(previous_turnover, 0) * 100,
        2
    ) AS "Изменение оборота MoM (%)",

    -- Изменение выручки относительно предыдущего месяца
    ROUND(
        (revenue - previous_revenue)
        / NULLIF(previous_revenue, 0) * 100,
        2
    ) AS "Изменение выручки MoM (%)"

FROM monthly_dynamics

ORDER BY month_date;

SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №7
-- АНАЛИЗ ПАРЕТО 80/20
-- =========================================================

-- Цель: определить, какая часть клиентской базы
-- формирует основную комиссионную выручку брокера.

-- Первый CTE рассчитывает комиссии каждого клиента

WITH client_revenue AS (

    SELECT
        c.id AS client_id,

        CONCAT_WS(
            ' ',
            c.surname,
            c.given_name,
            c.patronymic
        ) AS client_name,

        COUNT(t.id) AS trades_count,

        COALESCE(
            SUM(t.quantity * t.price),
            0
        ) AS turnover,

        COALESCE(
            SUM(t.fee),
            0
        ) AS commission

    FROM clients c

    -- Сохраняем всех клиентов, включая неактивных
    LEFT JOIN accounts a
        ON c.id = a.client_id

    LEFT JOIN orders o
        ON a.id = o.account_id

    LEFT JOIN trades t
        ON o.id = t.order_id
        AND t.trade_time >= '2025-01-01'
        AND t.trade_time < '2026-01-01'

    GROUP BY
        c.id,
        c.surname,
        c.given_name,
        c.patronymic

),

-- Второй CTE рассчитывает рейтинг клиентов
-- и накопительную комиссионную выручку

ranked_clients AS (

    SELECT
        client_id,
        client_name,
        trades_count,
        turnover,
        commission,

        -- Место клиента в рейтинге
        ROW_NUMBER() OVER (
            ORDER BY commission DESC, client_id
        ) AS client_rank,

        -- Общее количество клиентов
        COUNT(*) OVER () AS total_clients,

        -- Общая комиссионная выручка брокера
        SUM(commission) OVER () AS total_revenue,

        -- Накопительная сумма комиссий
        SUM(commission) OVER (
            ORDER BY commission DESC, client_id
            ROWS BETWEEN UNBOUNDED PRECEDING
            AND CURRENT ROW
        ) AS cumulative_revenue

    FROM client_revenue

),

-- Третий CTE рассчитывает процентные показатели

pareto AS (

    SELECT
        *,

        -- Индивидуальная доля клиента в выручке
        commission * 100.0
            / NULLIF(total_revenue, 0)
            AS revenue_share,

        -- Накопительная доля выручки
        cumulative_revenue * 100.0
            / NULLIF(total_revenue, 0)
            AS cumulative_share,

        -- Накопительная доля клиентской базы
        client_rank * 100.0
            / NULLIF(total_clients, 0)
            AS clients_share

    FROM ranked_clients

)

SELECT
    client_rank AS "Место",

    client_id AS "ID клиента",

    client_name AS "ФИО",

    trades_count AS "Количество сделок",

    ROUND(turnover, 2) AS "Торговый оборот",

    ROUND(commission, 2) AS "Комиссия клиента",

    ROUND(revenue_share, 2) AS "Доля выручки (%)",

    ROUND(cumulative_revenue, 2)
        AS "Накопительная выручка",

    ROUND(cumulative_share, 2)
        AS "Накопительная доля выручки (%)",

    ROUND(clients_share, 2)
        AS "Доля клиентской базы (%)",

    -- Включаем клиента, на котором накопительная
    -- выручка впервые достигает порога 80 процентов
    CASE
        WHEN total_revenue = 0
            THEN 'Нет выручки'

        WHEN cumulative_revenue - commission
             < total_revenue * 0.8
            THEN 'Основные 80% выручки'

        ELSE 'Оставшиеся 20% выручки'

    END AS "Группа Парето",

    -- Минимальное количество клиентов,
    -- обеспечивающих 80 процентов выручки
    MIN(client_rank) FILTER (
        WHERE cumulative_share >= 80
    ) OVER () AS "Клиентов для достижения 80%",

    -- Доля комиссионной выручки десяти лидеров
    ROUND(
        SUM(commission) FILTER (
            WHERE client_rank <= 10
        ) OVER () * 100.0
        / NULLIF(total_revenue, 0),
        2
    ) AS "Доля топ-10 в выручке (%)"

FROM pareto

ORDER BY client_rank;

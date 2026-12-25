SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №4
-- СЕГМЕНТАЦИЯ КЛИЕНТОВ ПО ТОРГОВОМУ ОБОРОТУ
-- =========================================================

-- Цель: распределить клиентов по категориям активности
-- для разработки персонализированных предложений.

-- Первый CTE рассчитывает оборот каждого клиента

WITH client_turnover AS (

    SELECT
        c.id AS client_id,

        -- Если клиент не совершал сделок,
        -- заменяем NULL на 0
        COALESCE(
            SUM(t.quantity * t.price),
            0
        ) AS turnover

    FROM clients c

    LEFT JOIN accounts a
        ON c.id = a.client_id

    LEFT JOIN orders o
        ON a.id = o.account_id

    LEFT JOIN trades t
        ON o.id = t.order_id
        AND t.trade_time >= '2025-01-01'
        AND t.trade_time < '2026-01-01'

    GROUP BY c.id

),

-- Второй CTE присваивает клиентам категории

client_segments AS (

    SELECT
        client_id,
        turnover,

        CASE
            WHEN turnover >= 150000
                THEN 'VIP'

            WHEN turnover >= 75000
                THEN 'Активный'

            WHEN turnover >= 30000
                THEN 'Средний'

            WHEN turnover > 0
                THEN 'Начинающий'

            ELSE 'Неактивный'

        END AS segment

    FROM client_turnover

)

-- Формируем итоговую статистику по категориям

SELECT
    segment AS "Категория клиента",

    COUNT(*) AS "Количество клиентов",

    ROUND(
        SUM(turnover),
        2
    ) AS "Общий торговый оборот",

    ROUND(
        AVG(turnover),
        2
    ) AS "Средний торговый оборот",

    -- Доля клиентов категории от всей клиентской базы
    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (),
        2
    ) AS "Доля клиентов (%)",

    -- Доля категории в общем торговом обороте
    ROUND(
        SUM(turnover) * 100.0
        / NULLIF(SUM(SUM(turnover)) OVER (), 0),
        2
    ) AS "Доля оборота (%)"

FROM client_segments

GROUP BY segment

ORDER BY
    AVG(turnover) DESC;

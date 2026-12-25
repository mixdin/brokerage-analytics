SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №6
-- АНАЛИЗ ЭФФЕКТИВНОСТИ ИСПОЛНЕНИЯ ЗАЯВОК
-- =========================================================

-- Цель: сравнить эффективность исполнения
-- рыночных и лимитных заявок.

-- Первый CTE нумерует события каждой заявки
-- от самого нового события к самому старому

WITH ranked_events AS (

    SELECT
        oe.order_id,
        oe.event_time,
        os.code,
        os.is_final,

        ROW_NUMBER() OVER (
            PARTITION BY oe.order_id
            ORDER BY oe.seq DESC
        ) AS rn

    FROM order_events oe

    JOIN order_statuses os
        ON oe.status_id = os.id

),

-- Второй CTE определяет количество исполненных бумаг
-- по каждой заявке

executed_orders AS (

    SELECT
        order_id,
        SUM(quantity) AS executed_quantity

    FROM trades

    GROUP BY order_id

),

-- Третий CTE оставляет последнее событие каждой заявки

order_analysis AS (

    SELECT
        o.id AS order_id,

        -- Определяем тип заявки
        CASE
            WHEN o.limit_price IS NULL
                THEN 'Рыночная'
            ELSE 'Лимитная'
        END AS order_type,

        o.order_time,

        re.event_time,

        re.code,

        re.is_final,

        COALESCE(
            eo.executed_quantity,
            0
        ) AS executed_quantity,

        -- Продолжительность исполнения в минутах
        EXTRACT(
            EPOCH FROM (re.event_time - o.order_time)
        ) / 60 AS execution_minutes

    FROM orders o

    JOIN ranked_events re
        ON o.id = re.order_id
        AND re.rn = 1

    LEFT JOIN executed_orders eo
        ON o.id = eo.order_id

    WHERE o.order_time >= '2025-01-01'
      AND o.order_time < '2026-01-01'

)

SELECT
    order_type AS "Тип заявки",

    COUNT(*) AS "Всего заявок",

    -- Полностью исполненные заявки
    COUNT(*) FILTER (
        WHERE code = 'filled'
    ) AS "Исполнено полностью",

    -- Все отменённые заявки
    COUNT(*) FILTER (
        WHERE code = 'cancelled'
    ) AS "Отменено",

    -- Отмена после части сделки
    COUNT(*) FILTER (
        WHERE code = 'cancelled'
          AND executed_quantity > 0
    ) AS "Отмена после части сделки",

    -- Заявки с истёкшим сроком
    COUNT(*) FILTER (
        WHERE code = 'expired'
    ) AS "Истёк срок",

    -- Отклонённые заявки
    COUNT(*) FILTER (
        WHERE code = 'rejected'
    ) AS "Отклонено",

    -- Незавершённые заявки
    COUNT(*) FILTER (
        WHERE is_final = FALSE
    ) AS "Незавершённые",

    -- Доля полностью исполненных заявок
    ROUND(
        COUNT(*) FILTER (
            WHERE code = 'filled'
        ) * 100.0 / COUNT(*),
        2
    ) AS "Процент исполнения",

    -- Доля заявок, по которым состоялась хотя бы одна сделка
    ROUND(
        COUNT(*) FILTER (
            WHERE executed_quantity > 0
        ) * 100.0 / COUNT(*),
        2
    ) AS "Хотя бы одно исполнение (%)",

    -- Среднее время только полностью исполненных заявок
    ROUND(
        AVG(execution_minutes) FILTER (
            WHERE code = 'filled'
        ),
        2
    ) AS "Среднее время исполнения (мин)"

FROM order_analysis

GROUP BY order_type

ORDER BY
    COUNT(*) DESC;

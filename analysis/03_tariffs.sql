SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №3
-- АНАЛИЗ ПРИБЫЛЬНОСТИ ТАРИФОВ БРОКЕРА
-- =========================================================

-- Цель: определить, какой тариф приносит брокеру
-- наибольшую комиссионную выручку.

SELECT
    tf.name AS "Тариф",
    tf.version AS "Версия тарифа",
    tf.fee_percent AS "Комиссия (%)",

    COUNT(DISTINCT a.client_id) AS "Количество клиентов",

    COUNT(DISTINCT a.id) AS "Количество счетов",

    COUNT(t.id) AS "Количество сделок",

    -- Торговый оборот включает покупки и продажи
    ROUND(
        SUM(t.quantity * t.price),
        2
    ) AS "Торговый оборот",

    -- Фактическая выручка брокера от комиссий
    ROUND(
        SUM(t.fee),
        2
    ) AS "Комиссионная выручка",

    -- Средняя комиссия за одну сделку
    ROUND(
        AVG(t.fee),
        2
    ) AS "Средняя комиссия",

    -- Средняя комиссионная выручка на одного клиента
    ROUND(
        SUM(t.fee) / COUNT(DISTINCT a.client_id),
        2
    ) AS "Выручка на клиента"

FROM trades t

JOIN orders o
    ON t.order_id = o.id

JOIN accounts a
    ON o.account_id = a.id

-- Определяем тариф, действовавший на момент сделки
JOIN account_tariffs atf
    ON a.id = atf.account_id

    -- Сделка произошла после начала действия тарифа
    AND t.trade_time >= atf.valid_from

    -- И до окончания действия тарифа
    AND (
        t.trade_time < atf.valid_until
        OR atf.valid_until IS NULL
    )

JOIN tariffs tf
    ON atf.tariff_id = tf.id

WHERE t.trade_time >= '2025-01-01'
  AND t.trade_time < '2026-01-01'

GROUP BY
    tf.id,
    tf.name,
    tf.version,
    tf.fee_percent

ORDER BY
    SUM(t.fee) DESC;

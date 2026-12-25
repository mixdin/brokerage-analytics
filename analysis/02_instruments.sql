SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №2
-- ТОП-10 САМЫХ ПОПУЛЯРНЫХ ЦЕННЫХ БУМАГ
-- =========================================================

-- Цель: определить наиболее востребованные финансовые
-- инструменты по общей сумме покупок за 2025 год.

SELECT
    i.name AS "Ценная бумага",

    -- Объединяем тикеры, если бумага торгуется
    -- на нескольких торговых площадках
    STRING_AGG(DISTINCT l.ticker, ', ') AS "Тикер",

    iss.legal_name AS "Эмитент",
    ind.name AS "Отрасль",

    -- Количество фактических исполнений
    COUNT(t.id) AS "Количество сделок",

    -- Общее количество приобретённых бумаг
    SUM(t.quantity) AS "Куплено бумаг",

    -- Общая стоимость покупок без комиссии
    ROUND(
        SUM(t.quantity * t.price),
        2
    ) AS "Сумма покупок",

    -- Средняя сумма одной сделки
    ROUND(
        AVG(t.quantity * t.price),
        2
    ) AS "Средняя сумма сделки",

    -- Один клиент может совершить несколько покупок
    COUNT(DISTINCT a.client_id) AS "Уникальных покупателей"

FROM trades t

JOIN orders o
    ON t.order_id = o.id

JOIN accounts a
    ON o.account_id = a.id

JOIN listings l
    ON o.listing_id = l.id

JOIN instruments i
    ON l.instrument_id = i.id

JOIN issuers iss
    ON i.issuer_id = iss.id

JOIN industries ind
    ON iss.industry_id = ind.id

-- Учитываем только покупки за 2025 год
WHERE o.is_buy = TRUE
  AND t.trade_time >= '2025-01-01'
  AND t.trade_time < '2026-01-01'

GROUP BY
    i.id,
    i.name,
    iss.legal_name,
    ind.name

-- Сортируем по общей стоимости покупок
ORDER BY
    SUM(t.quantity * t.price) DESC,
    i.id

-- Выводим десять лидеров
LIMIT 10;

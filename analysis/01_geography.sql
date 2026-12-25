SET search_path = public;
SET TIME ZONE 'Europe/Moscow';

-- ЗАПРОС №1
-- ГЕОГРАФИЯ КЛИЕНТОВ
-- =========================================================

-- Цель: определить города с наибольшим количеством клиентов
-- и открытых брокерских счетов.

SELECT
    co.name AS "Страна",
    r.name AS "Регион",
    ci.name AS "Город",

    -- Считаем уникальных клиентов, поскольку
    -- у одного клиента может быть несколько счетов
    COUNT(DISTINCT cl.id) AS "Количество клиентов",

    -- Считаем все открытые клиентами счета
    COUNT(a.id) AS "Количество счетов"

FROM countries co

JOIN regions r
    ON co.id = r.country_id

JOIN cities ci
    ON r.id = ci.region_id

JOIN clients cl
    ON ci.id = cl.city_id

-- Сохраняем клиентов даже при отсутствии счетов
LEFT JOIN accounts a
    ON cl.id = a.client_id

-- Группируем по населённым пунктам
GROUP BY
    co.id,
    co.name,
    r.id,
    r.name,
    ci.id,
    ci.name

-- Оставляем города, в которых более трёх клиентов
HAVING COUNT(DISTINCT cl.id) > 3

-- Сначала выводим города с наибольшим количеством клиентов
ORDER BY
    COUNT(DISTINCT cl.id) DESC,
    COUNT(a.id) DESC,
    ci.name;

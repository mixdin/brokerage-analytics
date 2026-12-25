SELECT client_rank AS "Место",
       client_id AS "ID клиента",
       client_name AS "ФИО",
       trades_count AS "Количество сделок",
       round(turnover,2) AS "Торговый оборот",
       round(commission,2) AS "Комиссия клиента",
       round(revenue_share,2) AS "Доля выручки (%)",
       round(cumulative_revenue,2) AS "Накопительная выручка",
       round(cumulative_share,2) AS "Накопительная доля выручки (%)",
       round(clients_share,2) AS "Доля клиентской базы (%)",
       pareto_group AS "Группа Парето",
       clients_to_80 AS "Клиентов для достижения 80%",
       round(top10_pct,2) AS "Доля топ-10 в выручке (%)"
FROM mart.revenue_concentration
WHERE trade_year = 2025 ORDER BY client_rank;

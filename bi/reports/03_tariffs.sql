SELECT tariff AS "Тариф",
       tariff_version AS "Версия тарифа",
       fee_percent AS "Комиссия (%)",
       clients_count AS "Количество клиентов",
       accounts_count AS "Количество счетов",
       trades_count AS "Количество сделок",
       round(turnover,2) AS "Торговый оборот",
       round(revenue,2) AS "Комиссионная выручка",
       round(avg_fee,2) AS "Средняя комиссия",
       round(revenue_per_client,2) AS "Выручка на клиента"
FROM mart.tariff_performance
WHERE trade_year = 2025 ORDER BY revenue DESC;

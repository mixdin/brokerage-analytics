SELECT month_date AS "Месяц",
       active_clients AS "Активные клиенты",
       trades_count AS "Количество сделок",
       round(purchases,2) AS "Сумма покупок",
       round(sales,2) AS "Сумма продаж",
       round(turnover,2) AS "Торговый оборот",
       round(revenue,2) AS "Выручка брокера",
       round(average_trade,2) AS "Средняя сумма сделки",
       round(turnover_mom_pct,2) AS "Изменение оборота MoM (%)",
       round(revenue_mom_pct,2) AS "Изменение выручки MoM (%)"
FROM mart.monthly_performance
ORDER BY month_date;

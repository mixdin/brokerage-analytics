SELECT segment AS "Категория клиента",
       count(*) AS "Количество клиентов",
       round(sum(turnover),2) AS "Общий торговый оборот",
       round(avg(turnover),2) AS "Средний торговый оборот",
       round(count(*)*100.0/sum(count(*)) OVER (),2) AS "Доля клиентов (%)",
       round(sum(turnover)*100.0/nullif(sum(sum(turnover)) OVER (),0),2) AS "Доля оборота (%)"
FROM mart.client_segmentation
WHERE trade_year = 2025 GROUP BY segment ORDER BY avg(turnover) DESC;

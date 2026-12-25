SELECT instrument AS "Ценная бумага",
       tickers AS "Тикер",
       issuer AS "Эмитент",
       industry AS "Отрасль",
       trades_count AS "Количество сделок",
       units AS "Куплено бумаг",
       round(purchases,2) AS "Сумма покупок",
       round(avg_trade,2) AS "Средняя сумма сделки",
       buyers AS "Уникальных покупателей"
FROM mart.instrument_performance
WHERE trade_year = 2025 ORDER BY purchases DESC, instrument_id LIMIT 10;

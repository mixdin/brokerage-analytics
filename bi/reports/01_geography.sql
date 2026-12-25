SELECT country AS "Страна",
       region AS "Регион",
       city AS "Город",
       clients_count AS "Количество клиентов",
       accounts_count AS "Количество счетов"
FROM mart.client_geography
WHERE clients_count > 3 ORDER BY clients_count DESC, accounts_count DESC, city;

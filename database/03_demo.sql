BEGIN;

SET LOCAL search_path = public;
SET LOCAL TIME ZONE 'Europe/Moscow';

-- ==============================================
-- ПРОВЕРКА ПЕРЕД ЗАПОЛНЕНИЕМ
-- ==============================================

DO $$
BEGIN

    IF EXISTS (SELECT 1 FROM clients)
       OR EXISTS (SELECT 1 FROM accounts)
       OR EXISTS (SELECT 1 FROM countries)
       OR EXISTS (SELECT 1 FROM instruments)
       OR EXISTS (SELECT 1 FROM tariffs)
       OR EXISTS (SELECT 1 FROM industries)
       OR EXISTS (SELECT 1 FROM exchanges)
       OR EXISTS (SELECT 1 FROM account_types)
       OR EXISTS (SELECT 1 FROM tax_categories)
    THEN
        RAISE EXCEPTION
        'База уже содержит данные. Повторное заполнение остановлено';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM order_statuses
        WHERE code IN (
            'accepted',
            'partial',
            'filled',
            'cancelled',
            'expired',
            'rejected'
        )
    ) <> 6 THEN
        RAISE EXCEPTION
        'Не заполнен справочник статусов заявок';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM income_types
        WHERE code IN ('dividend', 'coupon', 'redemption')
    ) <> 3 THEN
        RAISE EXCEPTION
        'Не заполнен справочник видов выплат';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM instrument_types
        WHERE name IN (
            'Обыкновенная акция',
            'Привилегированная акция',
            'Облигация',
            'Пай инвестиционного фонда'
        )
    ) <> 4 THEN
        RAISE EXCEPTION
        'Не заполнен справочник финансовых инструментов';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM document_types
        WHERE name IN (
            'Брокерский отчёт',
            'Отчёт о сделках',
            'Налоговый отчёт',
            'Отчёт о доходах',
            'Отчёт о составе портфеля'
        )
    ) <> 5 THEN
        RAISE EXCEPTION
        'Не заполнен справочник документов';
    END IF;

END;
$$;

-- ==============================================
-- 1. COUNTRIES
-- СТРАНЫ
-- ==============================================

INSERT INTO countries (iso, name)
VALUES
    ('RU', 'Россия'),
    ('KZ', 'Казахстан'),
    ('BY', 'Беларусь'),
    ('AM', 'Армения'),
    ('UZ', 'Узбекистан');

-- ==============================================
-- 2. REGIONS
-- РЕГИОНЫ
-- ==============================================

INSERT INTO regions (country_id, name)

SELECT
    c.id,
    r.region_name

FROM (
    VALUES
        ('RU', 'Москва'),
        ('RU', 'Санкт-Петербург'),
        ('RU', 'Московская область'),
        ('RU', 'Краснодарский край'),
        ('RU', 'Республика Татарстан'),
        ('RU', 'Новосибирская область'),
        ('RU', 'Свердловская область'),
        ('RU', 'Нижегородская область'),
        ('RU', 'Самарская область'),
        ('RU', 'Ростовская область'),
        ('RU', 'Воронежская область'),
        ('RU', 'Челябинская область'),
        ('RU', 'Пермский край'),
        ('KZ', 'Алматы'),
        ('KZ', 'Астана'),
        ('BY', 'Минск'),
        ('AM', 'Ереван'),
        ('UZ', 'Ташкент')

) AS r(iso, region_name)

JOIN countries c ON c.iso = r.iso;

-- ==============================================
-- 3. CITIES
-- НАСЕЛЁННЫЕ ПУНКТЫ
-- ==============================================

INSERT INTO cities (
    region_id,
    name,
    locality_type
)

SELECT
    r.id,
    c.city_name,
    'Город'

FROM (
    VALUES
        ('Москва', 'Москва'),
        ('Санкт-Петербург', 'Санкт-Петербург'),
        ('Московская область', 'Химки'),
        ('Московская область', 'Подольск'),
        ('Московская область', 'Балашиха'),
        ('Краснодарский край', 'Краснодар'),
        ('Краснодарский край', 'Сочи'),
        ('Республика Татарстан', 'Казань'),
        ('Республика Татарстан', 'Набережные Челны'),
        ('Новосибирская область', 'Новосибирск'),
        ('Свердловская область', 'Екатеринбург'),
        ('Нижегородская область', 'Нижний Новгород'),
        ('Самарская область', 'Самара'),
        ('Самарская область', 'Тольятти'),
        ('Ростовская область', 'Ростов-на-Дону'),
        ('Воронежская область', 'Воронеж'),
        ('Челябинская область', 'Челябинск'),
        ('Пермский край', 'Пермь'),
        ('Алматы', 'Алматы'),
        ('Астана', 'Астана'),
        ('Минск', 'Минск'),
        ('Ереван', 'Ереван'),
        ('Ташкент', 'Ташкент')

) AS c(region_name, city_name)

JOIN regions r ON r.name = c.region_name ORDER BY c.city_name COLLATE "C";

-- ==============================================
-- 4. CLIENTS
-- ГЕНЕРАЦИЯ 100 КЛИЕНТОВ
-- ==============================================

WITH surnames AS (

    SELECT *
    FROM (
        VALUES
            (1, 'Иванов', 'Иванова'),
            (2, 'Петров', 'Петрова'),
            (3, 'Смирнов', 'Смирнова'),
            (4, 'Кузнецов', 'Кузнецова'),
            (5, 'Соколов', 'Соколова'),
            (6, 'Попов', 'Попова'),
            (7, 'Лебедев', 'Лебедева'),
            (8, 'Козлов', 'Козлова'),
            (9, 'Новиков', 'Новикова'),
            (10, 'Морозов', 'Морозова'),
            (11, 'Волков', 'Волкова'),
            (12, 'Алексеев', 'Алексеева'),
            (13, 'Орлов', 'Орлова'),
            (14, 'Макаров', 'Макарова'),
            (15, 'Зайцев', 'Зайцева'),
            (16, 'Павлов', 'Павлова'),
            (17, 'Семёнов', 'Семёнова'),
            (18, 'Егоров', 'Егорова'),
            (19, 'Фёдоров', 'Фёдорова'),
            (20, 'Васильев', 'Васильева')

    ) AS s(num, male, female)

),

names AS (

    SELECT *
    FROM (
        VALUES
            (1, 'Александр', 'Анна'),
            (2, 'Дмитрий', 'Мария'),
            (3, 'Иван', 'Екатерина'),
            (4, 'Максим', 'Анастасия'),
            (5, 'Никита', 'София'),
            (6, 'Андрей', 'Дарья'),
            (7, 'Артём', 'Виктория'),
            (8, 'Михаил', 'Полина'),
            (9, 'Сергей', 'Елизавета'),
            (10, 'Павел', 'Алиса')

    ) AS n(num, male, female)

),

city_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM cities

)

INSERT INTO clients (
    city_id,
    surname,
    given_name,
    patronymic,
    birth_date,
    email,
    phone,
    tax_number
)

SELECT

    c.id,

    CASE
        WHEN g.num % 2 = 0 THEN s.female
        ELSE s.male
    END,

    CASE
        WHEN g.num % 2 = 0 THEN n.female
        ELSE n.male
    END,

    CASE
        WHEN g.num % 11 = 0 THEN NULL
        WHEN g.num % 2 = 0 THEN 'Александровна'
        ELSE 'Сергеевич'
    END,

    DATE '1965-01-01' + ((g.num * 1379) % 14500),

    'client' || g.num || '@example.com',

    '+7000' || LPAD(g.num::TEXT, 7, '0'),

    '9900' || LPAD(g.num::TEXT, 8, '0')

FROM generate_series(1, 100) AS g(num)

JOIN surnames s
    ON s.num = ((g.num - 1) % 20) + 1

JOIN names n
    ON n.num = ((g.num * 7 + g.num / 10) % 10) + 1

JOIN city_list c
    ON c.num = ((g.num * 7) % 23) + 1

ORDER BY g.num;

-- ==============================================
-- 5. TAX_RESIDENCIES
-- НАЛОГОВОЕ РЕЗИДЕНТСТВО
-- ==============================================

INSERT INTO tax_residencies (
    client_id,
    country_id,
    starts_on,
    ends_on
)

SELECT
    cl.id,
    r.country_id,
    '2024-01-01',
    NULL

FROM clients cl
JOIN cities c ON cl.city_id = c.id
JOIN regions r ON c.region_id = r.id;

-- История смены резидентства у части клиентов

UPDATE tax_residencies

SET ends_on = '2025-06-30'

WHERE client_id IN (
    SELECT id
    FROM clients
    ORDER BY id
    LIMIT 5
);

INSERT INTO tax_residencies (
    client_id,
    country_id,
    starts_on
)

SELECT
    tr.client_id,

    CASE
        WHEN c.iso = 'RU'
        THEN (SELECT id FROM countries WHERE iso = 'KZ')
        ELSE (SELECT id FROM countries WHERE iso = 'RU')
    END,

    '2025-07-01'

FROM tax_residencies tr
JOIN countries c ON tr.country_id = c.id

WHERE tr.ends_on = '2025-06-30';

-- ==============================================
-- 6. ACCOUNT_TYPES
-- ВИДЫ БРОКЕРСКИХ СЧЕТОВ
-- ==============================================

INSERT INTO account_types (name)
VALUES
    ('Обычный брокерский счёт'),
    ('Индивидуальный инвестиционный счёт');

-- ==============================================
-- 7. ACCOUNTS
-- 100 ОСНОВНЫХ БРОКЕРСКИХ СЧЕТОВ
-- ==============================================

WITH client_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM clients

)

INSERT INTO accounts (
    client_id,
    contract_no,
    signed_on,
    type_id,
    account_no,
    opening_time
)

SELECT
    id,

    'D-' || LPAD(num::TEXT, 6, '0'),

    DATE '2024-12-01' + (num % 25)::INT,

    (
        SELECT id
        FROM account_types
        WHERE name = 'Обычный брокерский счёт'
    ),

    'BR-' || LPAD(num::TEXT, 6, '0'),

    TIMESTAMPTZ '2024-12-01 10:00:00+03'
        + (num % 25) * INTERVAL '1 day'

FROM client_list

ORDER BY num;

-- Дополнительные ИИС для 20 клиентов

WITH client_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM clients

)

INSERT INTO accounts (
    client_id,
    contract_no,
    signed_on,
    type_id,
    account_no,
    opening_time
)

SELECT
    id,

    'D-IIS-' || LPAD(num::TEXT, 6, '0'),

    '2025-01-02',

    (
        SELECT id
        FROM account_types
        WHERE name = 'Индивидуальный инвестиционный счёт'
    ),

    'IIS-' || LPAD(num::TEXT, 6, '0'),

    '2025-01-02 10:00:00+03'

FROM client_list

WHERE num % 5 = 0

ORDER BY num;

-- ==============================================
-- 8. TARIFFS
-- ТАРИФЫ БРОКЕРА
-- ==============================================

INSERT INTO tariffs (
    name,
    version,
    fee_percent
)
VALUES
    ('Инвестор', 1, 0.30),
    ('Трейдер', 1, 0.05),
    ('Премиум', 1, 0.04),
    ('Инвестор', 2, 0.25),
    ('Трейдер', 2, 0.03);

-- ==============================================
-- 9. ACCOUNT_TARIFFS
-- НАЗНАЧЕНИЕ ТАРИФОВ
-- ==============================================

WITH account_list AS (

    SELECT
        id,
        opening_time,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM accounts

)

INSERT INTO account_tariffs (
    account_id,
    tariff_id,
    valid_from,
    valid_until
)

SELECT
    a.id,

    CASE
        WHEN a.num % 10 = 0 THEN
            (
                SELECT id FROM tariffs
                WHERE name = 'Премиум' AND version = 1
            )

        WHEN a.num % 3 = 0 THEN
            (
                SELECT id FROM tariffs
                WHERE name = 'Трейдер' AND version = 1
            )

        ELSE
            (
                SELECT id FROM tariffs
                WHERE name = 'Инвестор' AND version = 1
            )
    END,

    a.opening_time,

    CASE
        WHEN a.num % 10 = 0 THEN NULL
        ELSE TIMESTAMPTZ '2025-07-01 00:00:00+03'
    END

FROM account_list a;

-- Изменение тарифов с июля 2025 года

INSERT INTO account_tariffs (
    account_id,
    tariff_id,
    valid_from
)

SELECT
    a.account_id,
    new_tariff.id,
    a.valid_until

FROM account_tariffs a

JOIN tariffs old_tariff
    ON a.tariff_id = old_tariff.id

JOIN tariffs new_tariff
    ON old_tariff.name = new_tariff.name
    AND new_tariff.version = 2

WHERE a.valid_until IS NOT NULL;

-- ==============================================
-- 10. INDUSTRIES
-- ОТРАСЛИ ЭКОНОМИКИ
-- ==============================================

INSERT INTO industries (name)
VALUES
    ('Финансы'),
    ('Нефть и газ'),
    ('Информационные технологии'),
    ('Металлургия'),
    ('Телекоммуникации'),
    ('Энергетика'),
    ('Розничная торговля'),
    ('Транспорт'),
    ('Химическая промышленность'),
    ('Недвижимость');

-- ==============================================
-- 11. ISSUERS
-- ЭМИТЕНТЫ
-- ==============================================

INSERT INTO issuers (
    industry_id,
    country_id,
    legal_name
)

SELECT
    i.id,
    c.id,
    e.company_name

FROM (
    VALUES
        ('Финансы', 'ПАО Сбербанк'),
        ('Финансы', 'ПАО ВТБ'),
        ('Финансы', 'ПАО Т-Технологии'),
        ('Нефть и газ', 'ПАО Газпром'),
        ('Нефть и газ', 'ПАО Лукойл'),
        ('Нефть и газ', 'ПАО Роснефть'),
        ('Информационные технологии', 'МКПАО Яндекс'),
        ('Металлургия', 'ПАО Северсталь'),
        ('Металлургия', 'ПАО Норникель'),
        ('Телекоммуникации', 'ПАО МТС'),
        ('Энергетика', 'ПАО Интер РАО'),
        ('Розничная торговля', 'ПАО Магнит'),
        ('Транспорт', 'ПАО Аэрофлот'),
        ('Химическая промышленность', 'ПАО ФосАгро'),
        ('Недвижимость', 'ПАО ПИК')

) AS e(industry_name, company_name)

JOIN industries i ON i.name = e.industry_name
JOIN countries c ON c.iso = 'RU';

-- ==============================================
-- 12. INSTRUMENT_TYPES
-- УЖЕ ЗАПОЛНЕН ПРЕДЫДУЩИМ СКРИПТОМ
-- ==============================================

-- ==============================================
-- 13. EXCHANGES
-- БИРЖИ
-- ==============================================

INSERT INTO exchanges (
    code,
    name
)
VALUES
    ('MOEX', 'Московская биржа'),
    ('SPBX', 'СПБ Биржа');

-- ==============================================
-- 14. INSTRUMENTS
-- ФИНАНСОВЫЕ ИНСТРУМЕНТЫ
-- ISIN УСЛОВНЫЕ
-- ==============================================

INSERT INTO instruments (
    issuer_id,
    type_id,
    name,
    isin
)

SELECT
    i.id,
    it.id,
    f.instrument_name,
    f.isin

FROM (
    VALUES

    ('ПАО Сбербанк',
     'Обыкновенная акция',
     'Сбербанк', 'TEST00000001'),

    ('ПАО Сбербанк',
     'Привилегированная акция',
     'Сбербанк привилегированная', 'TEST00000002'),

    ('ПАО ВТБ',
     'Обыкновенная акция',
     'ВТБ', 'TEST00000003'),

    ('ПАО Т-Технологии',
     'Обыкновенная акция',
     'Т-Технологии', 'TEST00000004'),

    ('ПАО Газпром',
     'Обыкновенная акция',
     'Газпром', 'TEST00000005'),

    ('ПАО Лукойл',
     'Обыкновенная акция',
     'Лукойл', 'TEST00000006'),

    ('ПАО Роснефть',
     'Обыкновенная акция',
     'Роснефть', 'TEST00000007'),

    ('МКПАО Яндекс',
     'Обыкновенная акция',
     'Яндекс', 'TEST00000008'),

    ('ПАО Северсталь',
     'Обыкновенная акция',
     'Северсталь', 'TEST00000009'),

    ('ПАО Норникель',
     'Обыкновенная акция',
     'Норникель', 'TEST00000010'),

    ('ПАО МТС',
     'Обыкновенная акция',
     'МТС', 'TEST00000011'),

    ('ПАО Интер РАО',
     'Обыкновенная акция',
     'Интер РАО', 'TEST00000012'),

    ('ПАО Магнит',
     'Обыкновенная акция',
     'Магнит', 'TEST00000013'),

    ('ПАО Аэрофлот',
     'Обыкновенная акция',
     'Аэрофлот', 'TEST00000014'),

    ('ПАО ФосАгро',
     'Обыкновенная акция',
     'ФосАгро', 'TEST00000015'),

    ('ПАО ПИК',
     'Обыкновенная акция',
     'ПИК', 'TEST00000016'),

    ('ПАО Сбербанк',
     'Облигация',
     'Сбербанк БО-01', 'TEST00000017'),

    ('ПАО Газпром',
     'Облигация',
     'Газпром БО-02', 'TEST00000018'),

    ('ПАО Роснефть',
     'Облигация',
     'Роснефть БО-03', 'TEST00000019'),

    ('ПАО ВТБ',
     'Облигация',
     'ВТБ БО-04', 'TEST00000020')

) AS f(company_name, type_name, instrument_name, isin)

JOIN issuers i
    ON i.legal_name = f.company_name

JOIN instrument_types it
    ON it.name = f.type_name;

-- ==============================================
-- 15. BOND_TERMS
-- УСЛОВИЯ ОБЛИГАЦИЙ
-- СРАБАТЫВАЕТ ТРИГГЕР №3
-- ==============================================

INSERT INTO bond_terms (
    instrument_id,
    face_value,
    maturity_on,
    coupon_description
)

SELECT
    i.id,
    b.face_value,
    b.maturity_date,
    b.description

FROM (
    VALUES

    ('TEST00000017', 1000, DATE '2027-06-15',
     'Фиксированный купон 40 рублей раз в полгода'),

    ('TEST00000018', 1000, DATE '2028-09-10',
     'Фиксированный купон 45 рублей раз в полгода'),

    ('TEST00000019', 1000, DATE '2026-12-20',
     'Фиксированный купон 50 рублей раз в полгода'),

    ('TEST00000020', 1000, DATE '2025-12-20',
     'Фиксированный купон 35 рублей раз в полгода')

) AS b(isin, face_value, maturity_date, description)

JOIN instruments i ON i.isin = b.isin;

-- ==============================================
-- 16. LISTINGS
-- ЛИСТИНГИ ЦЕННЫХ БУМАГ
-- ==============================================

INSERT INTO listings (
    instrument_id,
    exchange_id,
    ticker,
    lot_size
)

SELECT
    i.id,
    e.id,
    l.ticker,
    l.lot

FROM (
    VALUES

        ('TEST00000001', 'MOEX', 'SBER', 10),
        ('TEST00000002', 'MOEX', 'SBERP', 10),
        ('TEST00000003', 'MOEX', 'VTBR', 10),
        ('TEST00000004', 'MOEX', 'T', 1),
        ('TEST00000005', 'MOEX', 'GAZP', 10),
        ('TEST00000006', 'MOEX', 'LKOH', 1),
        ('TEST00000007', 'MOEX', 'ROSN', 10),
        ('TEST00000008', 'MOEX', 'YDEX', 1),
        ('TEST00000009', 'MOEX', 'CHMF', 1),
        ('TEST00000010', 'MOEX', 'GMKN', 10),
        ('TEST00000011', 'MOEX', 'MTSS', 10),
        ('TEST00000012', 'MOEX', 'IRAO', 100),
        ('TEST00000013', 'MOEX', 'MGNT', 1),
        ('TEST00000014', 'MOEX', 'AFLT', 10),
        ('TEST00000015', 'MOEX', 'PHOR', 1),
        ('TEST00000016', 'MOEX', 'PIKK', 1),
        ('TEST00000017', 'MOEX', 'SBERB01', 1),
        ('TEST00000018', 'MOEX', 'GAZPB02', 1),
        ('TEST00000019', 'MOEX', 'ROSNB03', 1),
        ('TEST00000020', 'MOEX', 'VTBRB04', 1),

        ('TEST00000001', 'SPBX', 'SBER', 1),
        ('TEST00000005', 'SPBX', 'GAZP', 1),
        ('TEST00000008', 'SPBX', 'YDEX', 1)

) AS l(isin, exchange_code, ticker, lot)

JOIN instruments i ON i.isin = l.isin
JOIN exchanges e ON e.code = l.exchange_code
ORDER BY e.code, i.isin;

-- ==============================================
-- 17. QUOTES
-- ГЕНЕРАЦИЯ ИСТОРИИ КОТИРОВОК
-- ==============================================

WITH base_prices AS (

    SELECT *
    FROM (
        VALUES
            ('SBER', 300.00),
            ('SBERP', 295.00),
            ('VTBR', 85.00),
            ('T', 3200.00),
            ('GAZP', 145.00),
            ('LKOH', 6950.00),
            ('ROSN', 510.00),
            ('YDEX', 4100.00),
            ('CHMF', 1250.00),
            ('GMKN', 125.00),
            ('MTSS', 240.00),
            ('IRAO', 4.20),
            ('MGNT', 4800.00),
            ('AFLT', 65.00),
            ('PHOR', 6400.00),
            ('PIKK', 650.00),
            ('SBERB01', 985.00),
            ('GAZPB02', 995.00),
            ('ROSNB03', 1010.00),
            ('VTBRB04', 990.00)

    ) AS p(ticker, base_price)

)

INSERT INTO quotes (
    listing_id,
    quote_date,
    close_price
)

SELECT

    l.id,

    d.trade_date::DATE,

    ROUND(
        p.base_price *
        (
            1
            + 0.08 * SIN(
                EXTRACT(DOY FROM d.trade_date)::DOUBLE PRECISION
                / 35 + l.id
            )::NUMERIC
            + (l.id % 5 - 2)
              * EXTRACT(DOY FROM d.trade_date)
              / 6000
            + (((mod(l.id * 7919 + extract(doy FROM d.trade_date)::int * 293, 997) / 997.0) - 0.5) * 0.025)::NUMERIC
        ),
        2
    )

FROM listings l

JOIN base_prices p
    ON l.ticker = p.ticker

CROSS JOIN generate_series(
    DATE '2025-01-01',
    DATE '2025-12-31',
    INTERVAL '1 day'
) AS d(trade_date)

LEFT JOIN bond_terms bt
    ON l.instrument_id = bt.instrument_id

WHERE EXTRACT(ISODOW FROM d.trade_date) <= 5

  AND (
      bt.maturity_on IS NULL
      OR d.trade_date::DATE < bt.maturity_on
  );

-- ==============================================
-- 18. CASH_OPERATIONS
-- ПОПОЛНЕНИЯ И ВЫВОДЫ
-- ==============================================

-- Первоначальные пополнения
-- Часть счетов оставляем без операций

WITH account_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM accounts

)

INSERT INTO cash_operations (
    account_id,
    amount,
    operation_time
)

SELECT
    id,

    CASE
        WHEN num % 10 = 0 THEN 1500000
        WHEN num % 5 = 0 THEN 800000
        WHEN num % 3 = 0 THEN 500000
        ELSE 300000
    END,

    '2025-01-03 12:00:00+03'

FROM account_list

WHERE num % 13 <> 0;

-- Регулярные пополнения

WITH account_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM accounts

)

INSERT INTO cash_operations (
    account_id,
    amount,
    operation_time
)

SELECT
    a.id,

    (10000 + (a.num * 1300) % 50000),

    d.operation_date

FROM account_list a

CROSS JOIN generate_series(
    TIMESTAMPTZ '2025-02-01 12:00:00+03',
    TIMESTAMPTZ '2025-12-01 12:00:00+03',
    INTERVAL '1 month'
) AS d(operation_date)

WHERE a.num % 13 <> 0
  AND a.num % 3 = 0;

-- Частичные выводы денежных средств

WITH account_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM accounts

)

INSERT INTO cash_operations (
    account_id,
    amount,
    operation_time
)

SELECT
    a.id,

    -(5000 + (a.num * 750) % 15000),

    d.operation_date

FROM account_list a

CROSS JOIN generate_series(
    TIMESTAMPTZ '2025-03-20 13:00:00+03',
    TIMESTAMPTZ '2025-12-20 13:00:00+03',
    INTERVAL '3 months'
) AS d(operation_date)

WHERE a.num % 13 <> 0
  AND a.num % 4 = 0;

-- ==============================================
-- 19. ORDERS
-- 20. ORDER_STATUSES
-- 21. ORDER_EVENTS
-- 22. TRADES
--
-- ГЕНЕРАЦИЯ ЗАЯВОК И СДЕЛОК
-- ТРИГГЕРЫ №4, 5, 6, 7, 8
-- ==============================================

DO $$
DECLARE

    acc RECORD;
    paper RECORD;

    month_num INT;
    order_number BIGINT;

    operation_date DATE;
    deal_time TIMESTAMPTZ;

    paper_price NUMERIC;
    paper_quantity INT;
    first_part INT;
    second_part INT;

    order_reference TEXT;

    cancelled_status BIGINT;
    expired_status BIGINT;

BEGIN

    SELECT id
    INTO cancelled_status
    FROM order_statuses
    WHERE code = 'cancelled';

    SELECT id
    INTO expired_status
    FROM order_statuses
    WHERE code = 'expired';

    FOR acc IN

        SELECT
            id,
            ROW_NUMBER() OVER (ORDER BY id) AS num
        FROM accounts
        ORDER BY id

    LOOP

        -- Пропускаем счета без денег
        -- и часть клиентов без сделок

        IF acc.num % 13 = 0 OR acc.num % 11 = 0 THEN
            CONTINUE;
        END IF;

        FOR month_num IN 1..12 LOOP

            -- Разная активность клиентов

            IF (acc.num + month_num) % 6 = 0 THEN
                CONTINUE;
            END IF;

            IF acc.num % 7 = 0 AND month_num > 6 THEN
                CONTINUE;
            END IF;

            -- Получаем рабочую дату месяца

            operation_date :=
                MAKE_DATE(2025, month_num, 8);

            WHILE EXTRACT(ISODOW FROM operation_date) > 5
            LOOP
                operation_date := operation_date + 1;
            END LOOP;

            deal_time :=
                operation_date + TIME '11:00:00';

            -- Выбираем финансовый инструмент

            SELECT
                l.id,
                l.instrument_id,
                l.ticker,
                l.lot_size

            INTO paper

            FROM listings l
            JOIN exchanges e
                ON l.exchange_id = e.id
            JOIN instruments i
                ON l.instrument_id = i.id

            WHERE e.code = 'MOEX'

            ORDER BY i.isin

            OFFSET ((acc.num * 7 + month_num * 3) % 20)

            LIMIT 1;

            -- Получаем цену бумаги на дату сделки

            SELECT close_price
            INTO paper_price

            FROM quotes

            WHERE listing_id = paper.id
              AND quote_date = operation_date;

            IF paper_price IS NULL THEN
                CONTINUE;
            END IF;

            -- Рассчитываем количество бумаг

            paper_quantity :=
                paper.lot_size *
                (2 + ((acc.num + month_num) % 3));

            first_part := paper.lot_size;

            second_part :=
                paper_quantity - first_part;

            order_reference :=
                'BUY-' || acc.num || '-' || month_num;

            -- Создаём заявку на покупку

            INSERT INTO orders (
                account_id,
                listing_id,
                is_buy,
                quantity,
                limit_price,
                cash_cap,
                order_time,
                expiry_time,
                order_ref
            )
            VALUES (
                acc.id,
                paper.id,
                TRUE,
                paper_quantity,

                CASE
                    WHEN acc.num % 2 = 0
                    THEN ROUND(paper_price * 1.03, 4)
                    ELSE NULL
                END,

                ROUND(
                    paper_quantity * paper_price * 1.10,
                    4
                ),

                deal_time,

                deal_time + INTERVAL '1 day',

                order_reference
            )

            RETURNING id INTO order_number;

            -- Часть заявок отменяется без исполнения

            IF (acc.num + month_num) % 9 = 0 THEN

                INSERT INTO order_events (
                    order_id,
                    seq,
                    status_id,
                    event_time,
                    reason
                )
                VALUES (
                    order_number,
                    2,
                    cancelled_status,
                    deal_time + INTERVAL '5 minutes',
                    'Отмена по инициативе клиента'
                );

                CONTINUE;

            END IF;

            -- Часть заявок истекает

            IF (acc.num + month_num) % 17 = 0 THEN

                INSERT INTO order_events (
                    order_id,
                    seq,
                    status_id,
                    event_time,
                    reason
                )
                VALUES (
                    order_number,
                    2,
                    expired_status,
                    deal_time + INTERVAL '1 day',
                    'Истёк срок действия заявки'
                );

                CONTINUE;

            END IF;

            -- Первое частичное исполнение

            INSERT INTO trades (
                order_id,
                quantity,
                price,
                trade_time,
                execution_ref
            )
            VALUES (
                order_number,
                first_part,
                paper_price,
                deal_time + INTERVAL '1 minute',
                order_reference || '-1'
            );

            -- Некоторые заявки отменяются
            -- после частичного исполнения

            IF (acc.num + month_num) % 8 = 0 THEN

                INSERT INTO order_events (
                    order_id,
                    seq,
                    status_id,
                    event_time,
                    reason
                )
                VALUES (
                    order_number,
                    3,
                    cancelled_status,
                    deal_time + INTERVAL '10 minutes',
                    'Отмена неисполненного остатка'
                );

                CONTINUE;

            END IF;

            -- Второе исполнение заявки

            INSERT INTO trades (
                order_id,
                quantity,
                price,
                trade_time,
                execution_ref
            )
            VALUES (
                order_number,
                second_part,
                ROUND(paper_price * 1.002, 4),
                deal_time + INTERVAL '3 minutes',
                order_reference || '-2'
            );

            -- Часть приобретённых акций продаём
            -- Облигации оставляем для выплат

            IF (acc.num + month_num) % 3 = 0
               AND NOT EXISTS (
                   SELECT 1
                   FROM bond_terms
                   WHERE instrument_id = paper.instrument_id
               )
            THEN

                order_reference :=
                    'SELL-' || acc.num || '-' || month_num;

                INSERT INTO orders (
                    account_id,
                    listing_id,
                    is_buy,
                    quantity,
                    limit_price,
                    cash_cap,
                    order_time,
                    expiry_time,
                    order_ref
                )
                VALUES (
                    acc.id,
                    paper.id,
                    FALSE,
                    paper.lot_size,
                    ROUND(paper_price * 0.90, 4),
                    NULL,
                    deal_time + INTERVAL '7 days',
                    deal_time + INTERVAL '8 days',
                    order_reference
                )

                RETURNING id INTO order_number;

                INSERT INTO trades (
                    order_id,
                    quantity,
                    price,
                    trade_time,
                    execution_ref
                )
                VALUES (
                    order_number,
                    paper.lot_size,

                    ROUND(
                        paper_price *
                        CASE
                            WHEN acc.num % 2 = 0
                            THEN 1.05
                            ELSE 0.97
                        END,
                        4
                    ),

                    deal_time
                        + INTERVAL '7 days'
                        + INTERVAL '2 minutes',

                    order_reference || '-1'
                );

            END IF;

        END LOOP;

    END LOOP;

END;
$$;

-- ==============================================
-- ДОПОЛНИТЕЛЬНЫЕ НЕЗАВЕРШЁННЫЕ ЗАЯВКИ
-- ==============================================

WITH account_list AS (

    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY id) AS num
    FROM accounts

)

INSERT INTO orders (
    account_id,
    listing_id,
    is_buy,
    quantity,
    limit_price,
    cash_cap,
    order_time,
    order_ref
)

SELECT
    a.id,
    l.id,
    TRUE,
    20,
    240,
    5000,
    '2025-12-30 15:00:00+03',
    'ACTIVE-' || a.num

FROM account_list a

CROSS JOIN listings l
JOIN exchanges e ON l.exchange_id = e.id

WHERE l.ticker = 'SBER'
  AND e.code = 'MOEX'
  AND a.num <= 10;

-- Частичное исполнение пяти активных заявок

INSERT INTO trades (
    order_id,
    quantity,
    price,
    trade_time,
    execution_ref
)

SELECT
    id,
    10,
    239,
    '2025-12-30 15:05:00+03',
    'EXEC-' || order_ref

FROM orders

WHERE order_ref IN (
    'ACTIVE-1',
    'ACTIVE-2',
    'ACTIVE-3',
    'ACTIVE-4',
    'ACTIVE-5'
);

-- ==============================================
-- 23. INCOME_TYPES
-- УЖЕ ЗАПОЛНЕН ПРЕДЫДУЩИМ СКРИПТОМ
-- ==============================================

-- ==============================================
-- 24. INCOME_EVENTS
-- ДИВИДЕНДЫ
-- ==============================================

INSERT INTO income_events (
    instrument_id,
    type_id,
    record_on,
    amount_per_unit
)

SELECT
    i.id,
    it.id,
    d.record_date,
    d.dividend

FROM (
    VALUES
        ('TEST00000001', DATE '2025-07-15', 34.00),
        ('TEST00000002', DATE '2025-07-15', 34.00),
        ('TEST00000003', DATE '2025-08-10', 4.50),
        ('TEST00000004', DATE '2025-09-15', 65.00),
        ('TEST00000005', DATE '2025-06-20', 12.00),
        ('TEST00000006', DATE '2025-05-15', 400.00),
        ('TEST00000006', DATE '2025-11-15', 320.00),
        ('TEST00000007', DATE '2025-07-20', 35.00),
        ('TEST00000008', DATE '2025-10-10', 80.00),
        ('TEST00000009', DATE '2025-06-15', 75.00),
        ('TEST00000010', DATE '2025-08-20', 8.50),
        ('TEST00000011', DATE '2025-07-10', 30.00),
        ('TEST00000012', DATE '2025-06-25', 0.35),
        ('TEST00000013', DATE '2025-09-20', 250.00),
        ('TEST00000014', DATE '2025-08-10', 3.50),
        ('TEST00000015', DATE '2025-09-10', 280.00),
        ('TEST00000016', DATE '2025-10-15', 25.00)

) AS d(isin, record_date, dividend)

JOIN instruments i ON i.isin = d.isin
JOIN income_types it ON it.code = 'dividend';

-- Купонные выплаты

INSERT INTO income_events (
    instrument_id,
    type_id,
    record_on,
    amount_per_unit
)

SELECT
    i.id,
    it.id,
    b.record_date,
    b.coupon

FROM (
    VALUES
        ('TEST00000017', DATE '2025-06-15', 40.00),
        ('TEST00000017', DATE '2025-12-15', 40.00),

        ('TEST00000018', DATE '2025-03-10', 45.00),
        ('TEST00000018', DATE '2025-09-10', 45.00),

        ('TEST00000019', DATE '2025-06-20', 50.00),
        ('TEST00000019', DATE '2025-12-20', 50.00),

        ('TEST00000020', DATE '2025-06-20', 35.00),
        ('TEST00000020', DATE '2025-12-20', 35.00)

) AS b(isin, record_date, coupon)

JOIN instruments i ON i.isin = b.isin
JOIN income_types it ON it.code = 'coupon';

-- Погашение облигаций ВТБ

INSERT INTO income_events (
    instrument_id,
    type_id,
    record_on,
    amount_per_unit
)

SELECT
    i.id,
    it.id,
    bt.maturity_on,
    bt.face_value

FROM instruments i

JOIN bond_terms bt
    ON i.id = bt.instrument_id

CROSS JOIN income_types it

WHERE i.isin = 'TEST00000020'
  AND it.code = 'redemption';

-- ==============================================
-- 25. PAYOUTS
-- АВТОМАТИЧЕСКОЕ НАЧИСЛЕНИЕ ВЫПЛАТ
-- ТРИГГЕР №9
-- ==============================================

-- Дивиденды и купоны

INSERT INTO payouts (
    account_id,
    event_id,
    payment_time
)

SELECT
    o.account_id,
    e.id,

    CASE
        WHEN e.record_on = DATE '2025-12-20'
        THEN e.record_on + TIME '12:00:00'

        ELSE e.record_on
             + INTERVAL '3 days'
             + INTERVAL '12 hours'
    END

FROM income_events e

JOIN income_types it
    ON e.type_id = it.id

JOIN listings l
    ON e.instrument_id = l.instrument_id

JOIN orders o
    ON l.id = o.listing_id

JOIN trades t
    ON o.id = t.order_id

WHERE it.code IN ('dividend', 'coupon')
  AND t.trade_time::DATE <= e.record_on

GROUP BY
    o.account_id,
    e.id,
    e.record_on

HAVING SUM(
    CASE
        WHEN o.is_buy THEN t.quantity
        ELSE -t.quantity
    END
) > 0;

-- Погашение облигаций

INSERT INTO payouts (
    account_id,
    event_id,
    payment_time
)

SELECT
    o.account_id,
    e.id,
    e.record_on + TIME '17:00:00'

FROM income_events e

JOIN income_types it
    ON e.type_id = it.id

JOIN listings l
    ON e.instrument_id = l.instrument_id

JOIN orders o
    ON l.id = o.listing_id

JOIN trades t
    ON o.id = t.order_id

WHERE it.code = 'redemption'
  AND t.trade_time::DATE <= e.record_on

GROUP BY
    o.account_id,
    e.id,
    e.record_on

HAVING SUM(
    CASE
        WHEN o.is_buy THEN t.quantity
        ELSE -t.quantity
    END
) > 0;

-- ==============================================
-- 26. TAX_CATEGORIES
-- КАТЕГОРИИ НАЛОГООБЛАГАЕМЫХ ДОХОДОВ
-- ==============================================

INSERT INTO tax_categories (
    code,
    name
)
VALUES
    ('dividend', 'Дивидендный доход'),
    ('coupon', 'Купонный доход'),
    ('trading', 'Доход от продажи ценных бумаг');

-- ==============================================
-- 27. TAX_LINES
-- НАЛОГОВЫЕ РАСЧЁТЫ
-- ТРИГГЕР №10
-- ==============================================

-- Учебная условная ставка 13 процентов.
-- Версия рассчитывается автоматически.

INSERT INTO tax_lines (
    account_id,
    tax_year,
    category_id,
    calculation_time,
    taxable_base,
    assessed_amount
)

SELECT
    p.account_id,
    2025,
    tc.id,
    '2025-12-26 10:00:00+03',

    SUM(p.gross_amount),

    ROUND(SUM(p.gross_amount) * 0.13, 2)

FROM payouts p

JOIN income_events e
    ON p.event_id = e.id

JOIN income_types it
    ON e.type_id = it.id

JOIN tax_categories tc
    ON tc.code = it.code

WHERE it.code IN ('dividend', 'coupon')

GROUP BY
    p.account_id,
    tc.id;

-- Учебный расчёт положительного результата продаж
-- по средней цене покупки

WITH purchase_prices AS (

    SELECT
        o.account_id,
        l.instrument_id,

        SUM(t.quantity * t.price + t.fee)
        / SUM(t.quantity) AS average_price

    FROM trades t

    JOIN orders o
        ON t.order_id = o.id

    JOIN listings l
        ON o.listing_id = l.id

    WHERE o.is_buy = TRUE

    GROUP BY
        o.account_id,
        l.instrument_id

),

sales_result AS (

    SELECT
        o.account_id,

        SUM(
            t.quantity * (t.price - p.average_price)
            - t.fee
        ) AS profit

    FROM trades t

    JOIN orders o
        ON t.order_id = o.id

    JOIN listings l
        ON o.listing_id = l.id

    JOIN purchase_prices p
        ON p.account_id = o.account_id
        AND p.instrument_id = l.instrument_id

    WHERE o.is_buy = FALSE

    GROUP BY o.account_id

)

INSERT INTO tax_lines (
    account_id,
    tax_year,
    category_id,
    calculation_time,
    taxable_base,
    assessed_amount
)

SELECT
    s.account_id,
    2025,
    tc.id,
    '2025-12-26 11:00:00+03',
    ROUND(s.profit, 2),
    ROUND(s.profit * 0.13, 2)

FROM sales_result s

CROSS JOIN tax_categories tc

WHERE s.profit > 0
  AND tc.code = 'trading';

-- ==============================================
-- 28. TAX_OPERATIONS
-- УДЕРЖАНИЕ НАЛОГОВ
-- ==============================================

INSERT INTO tax_operations (
    line_id,
    amount,
    operation_time
)

SELECT
    id,
    -assessed_amount,
    '2025-12-27 12:00:00+03'

FROM tax_lines

WHERE version = 1
  AND assessed_amount > 0;

-- ==============================================
-- ПЕРЕРАСЧЁТ НАЛОГОВ ДЛЯ ЧАСТИ КЛИЕНТОВ
-- ПРОВЕРЯЕМ АВТОМАТИЧЕСКУЮ ВЕРСИОННОСТЬ
-- ==============================================

INSERT INTO tax_lines (
    account_id,
    tax_year,
    category_id,
    calculation_time,
    taxable_base,
    assessed_amount
)

SELECT
    tl.account_id,
    tl.tax_year,
    tl.category_id,

    '2025-12-28 10:00:00+03',

    ROUND(tl.taxable_base * 0.90, 2),

    ROUND(
        ROUND(tl.taxable_base * 0.90, 2) * 0.13,
        2
    )

FROM tax_lines tl

JOIN tax_categories tc
    ON tl.category_id = tc.id

WHERE tl.version = 1
  AND tc.code = 'dividend'
  AND tl.assessed_amount > 1

ORDER BY tl.id

LIMIT 10;

-- Возврат излишне удержанных налогов

INSERT INTO tax_operations (
    line_id,
    amount,
    operation_time
)

SELECT
    new_tax.id,

    old_tax.assessed_amount
        - new_tax.assessed_amount,

    '2025-12-29 12:00:00+03'

FROM tax_lines new_tax

JOIN tax_lines old_tax
    ON new_tax.account_id = old_tax.account_id
    AND new_tax.tax_year = old_tax.tax_year
    AND new_tax.category_id = old_tax.category_id
    AND old_tax.version = 1

WHERE new_tax.version = 2

  AND old_tax.assessed_amount
      > new_tax.assessed_amount;

-- ==============================================
-- 29. DOCUMENT_TYPES
-- УЖЕ ЗАПОЛНЕН ПРЕДЫДУЩИМ СКРИПТОМ
-- ==============================================

-- ==============================================
-- 30. REPORT_REQUESTS
-- АВТОМАТИЧЕСКОЕ ФОРМИРОВАНИЕ ОТЧЁТОВ
-- ТРИГГЕР №11
-- ==============================================

-- Формируем все пять видов отчётов
-- для первых десяти счетов

INSERT INTO report_requests (
    account_id,
    type_id,
    from_date,
    to_date,
    request_time
)

SELECT

    a.id,
    d.id,
    '2025-01-01',
    '2025-12-31',
    CURRENT_TIMESTAMP

FROM (
    SELECT id
    FROM accounts
    ORDER BY id
    LIMIT 10
) a

CROSS JOIN document_types d

WHERE d.name IN (
    'Брокерский отчёт',
    'Отчёт о сделках',
    'Налоговый отчёт',
    'Отчёт о доходах',
    'Отчёт о составе портфеля'
);

-- Дополнительные полугодовые отчёты

INSERT INTO report_requests (
    account_id,
    type_id,
    from_date,
    to_date,
    request_time
)

SELECT
    a.id,
    d.id,
    '2025-01-01',
    '2025-06-30',
    CURRENT_TIMESTAMP

FROM (
    SELECT id
    FROM accounts
    ORDER BY id
    LIMIT 30
) a

CROSS JOIN document_types d

WHERE d.name = 'Брокерский отчёт';

-- Отчёты за третий квартал

INSERT INTO report_requests (
    account_id,
    type_id,
    from_date,
    to_date,
    request_time
)

SELECT
    a.id,
    d.id,
    '2025-07-01',
    '2025-09-30',
    CURRENT_TIMESTAMP

FROM (
    SELECT id
    FROM accounts
    ORDER BY id
    LIMIT 20
) a

CROSS JOIN document_types d

WHERE d.name = 'Отчёт о сделках';

-- Пример отклонённых запросов
-- Счета ещё не существовали в указанный период

INSERT INTO report_requests (
    account_id,
    type_id,
    from_date,
    to_date,
    request_time
)

SELECT
    a.id,
    d.id,
    '2022-01-01',
    '2022-12-31',
    CURRENT_TIMESTAMP

FROM (
    SELECT id
    FROM accounts
    ORDER BY id
    LIMIT 5
) a

CROSS JOIN document_types d

WHERE d.name = 'Брокерский отчёт';

-- ==============================================
-- ЗАВЕРШЕНИЕ ЗАПОЛНЕНИЯ
-- ==============================================

COMMIT;

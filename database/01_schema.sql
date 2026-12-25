BEGIN;
SET search_path = public;
SET TIME ZONE 'Europe/Moscow';
-- ============================================
-- 1. КЛИЕНТЫ И ГЕОГРАФИЯ
-- ============================================

-- Страны
CREATE TABLE countries (
    id BIGSERIAL PRIMARY KEY,
    iso VARCHAR(32) NOT NULL UNIQUE,
    name TEXT NOT NULL
);

-- Регионы
CREATE TABLE regions (
    id BIGSERIAL PRIMARY KEY,
    country_id BIGINT NOT NULL REFERENCES countries(id),
    name TEXT NOT NULL,

    UNIQUE (country_id, name)
);

-- Населённые пункты
CREATE TABLE cities (
    id BIGSERIAL PRIMARY KEY,
    region_id BIGINT NOT NULL REFERENCES regions(id),
    name TEXT NOT NULL,
    locality_type TEXT NOT NULL,
    official_code VARCHAR(32) UNIQUE
);

-- Клиенты
CREATE TABLE clients (
    id BIGSERIAL PRIMARY KEY,
    city_id BIGINT NOT NULL REFERENCES cities(id),
    surname TEXT NOT NULL,
    given_name TEXT NOT NULL,
    patronymic TEXT,
    birth_date DATE NOT NULL,
    email TEXT NOT NULL UNIQUE,
    phone TEXT NOT NULL,
    tax_number VARCHAR(32) UNIQUE
);

-- История налогового резидентства
CREATE TABLE tax_residencies (
    id BIGSERIAL PRIMARY KEY,
    client_id BIGINT NOT NULL REFERENCES clients(id),
    country_id BIGINT NOT NULL REFERENCES countries(id),
    starts_on DATE NOT NULL,
    ends_on DATE,

    UNIQUE (client_id, country_id, starts_on),
    CHECK (ends_on >= starts_on)
);

-- ============================================
-- 2. БРОКЕРСКИЕ СЧЕТА И ТАРИФЫ
-- ============================================

-- Виды брокерских счетов
CREATE TABLE account_types (
    id BIGSERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

-- Брокерские счета
CREATE TABLE accounts (
    id BIGSERIAL PRIMARY KEY,
    client_id BIGINT NOT NULL REFERENCES clients(id),
    contract_no TEXT NOT NULL UNIQUE,
    signed_on DATE NOT NULL,
    type_id BIGINT NOT NULL REFERENCES account_types(id),
    account_no TEXT NOT NULL UNIQUE,
    opening_time TIMESTAMPTZ NOT NULL,
    closing_time TIMESTAMPTZ,

    CHECK (closing_time >= opening_time)
);

-- Тарифы
CREATE TABLE tariffs (
    id BIGSERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    version INT NOT NULL,
    fee_percent NUMERIC(18,4) NOT NULL,

    UNIQUE (name, version),
    CHECK (fee_percent BETWEEN 0 AND 100)
);

-- История изменения тарифов
CREATE TABLE account_tariffs (
    id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL REFERENCES accounts(id),
    tariff_id BIGINT NOT NULL REFERENCES tariffs(id),
    valid_from TIMESTAMPTZ NOT NULL,
    valid_until TIMESTAMPTZ,

    UNIQUE (account_id, valid_from),
    CHECK (valid_until > valid_from)
);

-- ============================================
-- 3. ФИНАНСОВЫЕ ИНСТРУМЕНТЫ И РЫНОК
-- ============================================

-- Отрасли экономики
CREATE TABLE industries (
    id BIGSERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

-- Эмитенты
CREATE TABLE issuers (
    id BIGSERIAL PRIMARY KEY,
    industry_id BIGINT NOT NULL REFERENCES industries(id),
    country_id BIGINT NOT NULL REFERENCES countries(id),
    legal_name TEXT NOT NULL
);

-- Виды финансовых инструментов
CREATE TABLE instrument_types (
    id BIGSERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

-- Фондовые биржи
CREATE TABLE exchanges (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name TEXT NOT NULL
);

-- Ценные бумаги
CREATE TABLE instruments (
    id BIGSERIAL PRIMARY KEY,
    issuer_id BIGINT NOT NULL REFERENCES issuers(id),
    type_id BIGINT NOT NULL REFERENCES instrument_types(id),
    name TEXT NOT NULL,
    isin VARCHAR(32) NOT NULL UNIQUE
);

-- Дополнительные характеристики облигаций
CREATE TABLE bond_terms (
    id BIGSERIAL PRIMARY KEY,
    instrument_id BIGINT NOT NULL UNIQUE
        REFERENCES instruments(id),
    face_value NUMERIC(18,4) NOT NULL,
    maturity_on DATE NOT NULL,
    coupon_description TEXT,

    CHECK (face_value > 0)
);

-- Листинги ценных бумаг
CREATE TABLE listings (
    id BIGSERIAL PRIMARY KEY,
    instrument_id BIGINT NOT NULL REFERENCES instruments(id),
    exchange_id BIGINT NOT NULL REFERENCES exchanges(id),
    ticker VARCHAR(32) NOT NULL,
    lot_size INT NOT NULL,

    UNIQUE (exchange_id, ticker),
    CHECK (lot_size > 0)
);

-- История котировок
CREATE TABLE quotes (
    id BIGSERIAL PRIMARY KEY,
    listing_id BIGINT NOT NULL REFERENCES listings(id),
    quote_date DATE NOT NULL,
    close_price NUMERIC(18,4) NOT NULL,

    UNIQUE (listing_id, quote_date),
    CHECK (close_price > 0)
);

-- ============================================
-- 4. ДЕНЕЖНЫЕ ОПЕРАЦИИ, ЗАЯВКИ И СДЕЛКИ
-- ============================================

-- Пополнения и выводы денежных средств
CREATE TABLE cash_operations (
    id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL REFERENCES accounts(id),
    amount NUMERIC(18,4) NOT NULL,
    operation_time TIMESTAMPTZ NOT NULL,

    CHECK (amount <> 0)
);

-- Торговые заявки
CREATE TABLE orders (
    id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL REFERENCES accounts(id),
    listing_id BIGINT NOT NULL REFERENCES listings(id),
    is_buy BOOLEAN NOT NULL,
    quantity INT NOT NULL,
    limit_price NUMERIC(18,4),
    cash_cap NUMERIC(18,4),
    order_time TIMESTAMPTZ NOT NULL,
    expiry_time TIMESTAMPTZ,
    order_ref TEXT NOT NULL UNIQUE,

    CHECK (
        quantity > 0
        AND (limit_price IS NULL OR limit_price > 0)
        AND (expiry_time IS NULL OR expiry_time > order_time)
        AND (
            (is_buy AND cash_cap IS NOT NULL AND cash_cap > 0)
            OR
            (NOT is_buy AND cash_cap IS NULL)
        )
    )
);

-- Справочник статусов заявок
CREATE TABLE order_statuses (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name TEXT NOT NULL UNIQUE,
    is_final BOOLEAN NOT NULL,
    requires_reason BOOLEAN NOT NULL
);

-- История изменения статусов заявок
CREATE TABLE order_events (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders(id),
    seq INT NOT NULL,
    status_id BIGINT NOT NULL REFERENCES order_statuses(id),
    event_time TIMESTAMPTZ NOT NULL,
    reason TEXT,

    UNIQUE (order_id, seq)
);

-- Совершённые сделки
CREATE TABLE trades (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders(id),
    quantity INT NOT NULL,
    price NUMERIC(18,4) NOT NULL,
    fee NUMERIC(18,4) NOT NULL,
    trade_time TIMESTAMPTZ NOT NULL,
    execution_ref TEXT NOT NULL UNIQUE,

    CHECK (
        quantity > 0
        AND price > 0
        AND fee >= 0
    )
);

-- ============================================
-- 5. ВЫПЛАТЫ И НАЛОГООБЛОЖЕНИЕ
-- ============================================

-- Виды выплат
CREATE TABLE income_types (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name TEXT NOT NULL UNIQUE,
    reduces_position BOOLEAN NOT NULL
);

-- События выплат по ценным бумагам
CREATE TABLE income_events (
    id BIGSERIAL PRIMARY KEY,
    instrument_id BIGINT NOT NULL REFERENCES instruments(id),
    type_id BIGINT NOT NULL REFERENCES income_types(id),
    record_on DATE NOT NULL,
    amount_per_unit NUMERIC(18,4) NOT NULL,

    UNIQUE (instrument_id, type_id, record_on),
    CHECK (amount_per_unit > 0)
);

-- Фактические выплаты клиентам
CREATE TABLE payouts (
    id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL REFERENCES accounts(id),
    event_id BIGINT NOT NULL REFERENCES income_events(id),
    units INT NOT NULL,
    gross_amount NUMERIC(18,4) NOT NULL,
    payment_time TIMESTAMPTZ NOT NULL,

    UNIQUE (account_id, event_id),

    CHECK (
        units > 0
        AND gross_amount > 0
    )
);

-- Категории налогооблагаемых доходов
CREATE TABLE tax_categories (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name TEXT NOT NULL UNIQUE
);

-- Налоговые расчёты
CREATE TABLE tax_lines (
    id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL REFERENCES accounts(id),
    tax_year INT NOT NULL,
    category_id BIGINT NOT NULL REFERENCES tax_categories(id),
    version INT NOT NULL,
    calculation_time TIMESTAMPTZ NOT NULL,
    taxable_base NUMERIC(18,4) NOT NULL,
    assessed_amount NUMERIC(18,4) NOT NULL,

    UNIQUE (account_id, tax_year, category_id, version),

    CHECK (
        taxable_base >= 0
        AND assessed_amount >= 0
    )
);

-- Удержания и возвраты налогов
CREATE TABLE tax_operations (
    id BIGSERIAL PRIMARY KEY,
    line_id BIGINT NOT NULL REFERENCES tax_lines(id),
    amount NUMERIC(18,4) NOT NULL,
    operation_time TIMESTAMPTZ NOT NULL,

    CHECK (amount <> 0)
);

-- ============================================
-- 6. ДОКУМЕНТЫ И ОТЧЁТНОСТЬ
-- ============================================

-- Виды документов
CREATE TABLE document_types (
    id BIGSERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE
);

-- Запросы брокерских отчётов
CREATE TABLE report_requests (
    id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL REFERENCES accounts(id),
    type_id BIGINT NOT NULL REFERENCES document_types(id),
    from_date DATE NOT NULL,
    to_date DATE NOT NULL,
    request_time TIMESTAMPTZ NOT NULL,
    report_content TEXT,
    completion_time TIMESTAMPTZ,
    rejection_reason TEXT,
    CONSTRAINT check_report_dates
CHECK (to_date >= from_date),
    CONSTRAINT check_report_result
CHECK (
    (
        completion_time IS NULL
        AND report_content IS NULL
        AND rejection_reason IS NULL
    )
    OR
    (
        completion_time IS NOT NULL
        AND completion_time >= request_time
        AND (
            (report_content IS NOT NULL
             AND rejection_reason IS NULL)
            OR
            (report_content IS NULL
             AND rejection_reason IS NOT NULL)
        )
    )
)
);
COMMIT;

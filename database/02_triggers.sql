BEGIN;
SET search_path = public;
SET TIME ZONE 'Europe/Moscow';
CREATE OR REPLACE FUNCTION check_account_dates()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NEW.signed_on > NEW.opening_time::DATE THEN
        RAISE EXCEPTION
        'Счёт нельзя открыть раньше подписания договора';
    END IF;

    IF NEW.signed_on > CURRENT_DATE THEN
        RAISE EXCEPTION
        'Дата подписания договора не может быть в будущем';
    END IF;

    IF NEW.opening_time > CURRENT_TIMESTAMP THEN
        RAISE EXCEPTION
        'Дата открытия счёта не может быть в будущем';
    END IF;

    IF NEW.closing_time > CURRENT_TIMESTAMP THEN
        RAISE EXCEPTION
        'Дата закрытия счёта не может быть в будущем';
    END IF;

    IF TG_OP = 'UPDATE' THEN

        IF OLD.closing_time IS NOT NULL
           AND NEW.closing_time IS NULL
        THEN
            RAISE EXCEPTION
            'Закрытый счёт нельзя открыть повторно';
        END IF;

    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_account_dates
BEFORE INSERT OR UPDATE ON accounts
FOR EACH ROW
EXECUTE FUNCTION check_account_dates();

-- ==============================================
-- ТРИГГЕР №2
-- КОНТРОЛЬ ПЕРЕСЕЧЕНИЯ ТАРИФОВ
-- ==============================================

CREATE OR REPLACE FUNCTION check_tariff_period()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    account_opening TIMESTAMPTZ;
BEGIN

    SELECT opening_time
    INTO account_opening
    FROM accounts
    WHERE id = NEW.account_id
    FOR UPDATE;

    IF NEW.valid_from < account_opening THEN
        RAISE EXCEPTION
        'Тариф нельзя назначить раньше открытия счёта';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM account_tariffs
        WHERE account_id = NEW.account_id
          AND id <> NEW.id
          AND (
              NEW.valid_until IS NULL
              OR valid_from < NEW.valid_until
          )
          AND (
              valid_until IS NULL
              OR valid_until > NEW.valid_from
          )
    ) THEN

        RAISE EXCEPTION
        'Периоды действия тарифов пересекаются';

    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_tariff_period
BEFORE INSERT OR UPDATE ON account_tariffs
FOR EACH ROW
EXECUTE FUNCTION check_tariff_period();

-- ==============================================
-- ТРИГГЕР №3
-- ПРОВЕРКА ТИПА ОБЛИГАЦИИ
-- ==============================================

CREATE OR REPLACE FUNCTION check_bond_type()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    instrument_type TEXT;
BEGIN

    SELECT it.name
    INTO instrument_type
    FROM instruments i
    JOIN instrument_types it
        ON i.type_id = it.id
    WHERE i.id = NEW.instrument_id;

    IF instrument_type IS DISTINCT FROM 'Облигация' THEN

        RAISE EXCEPTION
        'Дополнительные условия доступны только для облигаций';

    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_bond_type
BEFORE INSERT OR UPDATE ON bond_terms
FOR EACH ROW
EXECUTE FUNCTION check_bond_type();

-- ==============================================
-- ТРИГГЕР №4
-- ПРОВЕРКА ТОРГОВОЙ ЗАЯВКИ И РАЗМЕРА ЛОТА
-- ==============================================

CREATE OR REPLACE FUNCTION check_order_lot()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    lot INT;
    account_opening TIMESTAMPTZ;
    account_closing TIMESTAMPTZ;
    maturity_date DATE;
BEGIN

    SELECT opening_time, closing_time
    INTO account_opening, account_closing
    FROM accounts
    WHERE id = NEW.account_id
    FOR UPDATE;

    IF account_closing IS NOT NULL THEN

        RAISE EXCEPTION
        'Нельзя создать заявку по закрытому счёту';

    END IF;

    IF NEW.order_time < account_opening THEN

        RAISE EXCEPTION
        'Заявка не может быть создана раньше открытия счёта';

    END IF;

    SELECT lot_size
    INTO lot
    FROM listings
    WHERE id = NEW.listing_id;

    IF NEW.quantity % lot <> 0 THEN

        RAISE EXCEPTION
        'Количество бумаг должно быть кратно размеру лота: %',
        lot;

    END IF;

    SELECT bt.maturity_on
    INTO maturity_date
    FROM listings l
    JOIN bond_terms bt
        ON l.instrument_id = bt.instrument_id
    WHERE l.id = NEW.listing_id;

    IF maturity_date IS NOT NULL
       AND NEW.order_time::DATE >= maturity_date
    THEN

        RAISE EXCEPTION
        'Срок обращения облигации истёк';

    END IF;

    IF TG_OP = 'UPDATE' THEN

        IF EXISTS (
            SELECT 1
            FROM trades
            WHERE order_id = OLD.id
        ) THEN
            RAISE EXCEPTION
            'Нельзя изменять заявку, по которой совершены сделки';
        END IF;

    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_order_lot
BEFORE INSERT OR UPDATE ON orders
FOR EACH ROW
EXECUTE FUNCTION check_order_lot();

-- ==============================================
-- ТРИГГЕР №5
-- АВТОМАТИЧЕСКОЕ ПРИНЯТИЕ ЗАЯВКИ
-- ==============================================

CREATE OR REPLACE FUNCTION accept_order()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    accepted_status BIGINT;
BEGIN

    SELECT id
    INTO accepted_status
    FROM order_statuses
    WHERE code = 'accepted';

    IF accepted_status IS NULL THEN

        RAISE EXCEPTION
        'В справочнике отсутствует статус accepted';

    END IF;

    INSERT INTO order_events (
        order_id,
        seq,
        status_id,
        event_time
    )
    VALUES (
        NEW.id,
        1,
        accepted_status,
        NEW.order_time
    );

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_accept_order
AFTER INSERT ON orders
FOR EACH ROW
EXECUTE FUNCTION accept_order();

-- ==============================================
-- ТРИГГЕР №6
-- ПРОВЕРКА КОРРЕКТНОСТИ СДЕЛКИ
-- ==============================================

CREATE OR REPLACE FUNCTION check_trade_quantity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    order_data RECORD;
    executed_quantity BIGINT;
    final_status BOOLEAN;
    last_event_time TIMESTAMPTZ;
    lot INT;
    account_closing TIMESTAMPTZ;
BEGIN

    SELECT *
    INTO order_data
    FROM orders
    WHERE id = NEW.order_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Заявка не найдена';
    END IF;

    SELECT closing_time
    INTO account_closing
    FROM accounts
    WHERE id = order_data.account_id
    FOR UPDATE;

    IF account_closing IS NOT NULL THEN
        RAISE EXCEPTION 'Брокерский счёт закрыт';
    END IF;

    SELECT os.is_final, oe.event_time
    INTO final_status, last_event_time
    FROM order_events oe
    JOIN order_statuses os
        ON oe.status_id = os.id
    WHERE oe.order_id = NEW.order_id
    ORDER BY oe.seq DESC
    LIMIT 1;

    IF final_status THEN

        RAISE EXCEPTION
        'Заявка уже завершена';

    END IF;

    IF NEW.trade_time < order_data.order_time THEN

        RAISE EXCEPTION
        'Сделка не может быть совершена раньше заявки';

    END IF;

    IF NEW.trade_time < last_event_time THEN

        RAISE EXCEPTION
        'Нарушена последовательность исполнения заявки';

    END IF;

    IF order_data.expiry_time IS NOT NULL
       AND NEW.trade_time >= order_data.expiry_time
    THEN

        RAISE EXCEPTION
        'Срок действия заявки истёк';

    END IF;

    SELECT COALESCE(SUM(quantity), 0)
    INTO executed_quantity
    FROM trades
    WHERE order_id = NEW.order_id;

    IF executed_quantity + NEW.quantity
       > order_data.quantity
    THEN

        RAISE EXCEPTION
        'Количество бумаг превышает объём заявки';

    END IF;

    SELECT lot_size
    INTO lot
    FROM listings
    WHERE id = order_data.listing_id;

    IF NEW.quantity % lot <> 0 THEN

        RAISE EXCEPTION
        'Количество бумаг в сделке не кратно размеру лота';

    END IF;

    IF order_data.is_buy
       AND NEW.price > order_data.limit_price
    THEN

        RAISE EXCEPTION
        'Цена покупки превышает установленный лимит';

    END IF;

    IF NOT order_data.is_buy
       AND NEW.price < order_data.limit_price
    THEN

        RAISE EXCEPTION
        'Цена продажи ниже установленного лимита';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM listings l
        JOIN bond_terms bt
            ON l.instrument_id = bt.instrument_id
        WHERE l.id = order_data.listing_id
          AND NEW.trade_time::DATE >= bt.maturity_on
    ) THEN

        RAISE EXCEPTION
        'Срок обращения облигации истёк';

    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_trade_quantity
BEFORE INSERT ON trades
FOR EACH ROW
EXECUTE FUNCTION check_trade_quantity();

-- ==============================================
-- ТРИГГЕР №7
-- АВТОМАТИЧЕСКИЙ РАСЧЁТ КОМИССИИ
-- ==============================================

CREATE OR REPLACE FUNCTION calculate_trade_fee()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    commission_percent NUMERIC;
    trade_amount NUMERIC;
    previous_amount NUMERIC;
    order_data RECORD;
BEGIN

    SELECT *
    INTO order_data
    FROM orders
    WHERE id = NEW.order_id
    FOR UPDATE;

    SELECT t.fee_percent
    INTO commission_percent

    FROM account_tariffs a
    JOIN tariffs t
        ON a.tariff_id = t.id

    WHERE a.account_id = order_data.account_id
      AND a.valid_from <= NEW.trade_time
      AND (
          a.valid_until IS NULL
          OR a.valid_until > NEW.trade_time
      );

    IF commission_percent IS NULL THEN

        RAISE EXCEPTION
        'На момент сделки отсутствует действующий тариф';

    END IF;

    trade_amount := NEW.quantity * NEW.price;

    NEW.fee := ROUND(
        trade_amount * commission_percent / 100,
        4
    );

    IF order_data.is_buy THEN

        SELECT COALESCE(
            SUM(quantity * price + fee),
            0
        )
        INTO previous_amount
        FROM trades
        WHERE order_id = NEW.order_id;

        IF previous_amount + trade_amount + NEW.fee
           > order_data.cash_cap
        THEN

            RAISE EXCEPTION
            'Превышен денежный лимит заявки';

        END IF;

    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_calculate_fee
BEFORE INSERT ON trades
FOR EACH ROW
EXECUTE FUNCTION calculate_trade_fee();

-- ==============================================
-- ТРИГГЕР №8
-- АВТОМАТИЧЕСКОЕ ИЗМЕНЕНИЕ СТАТУСА ЗАЯВКИ
-- ==============================================

CREATE OR REPLACE FUNCTION update_order_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    total_quantity INT;
    executed_quantity BIGINT;
    next_seq INT;
    new_status BIGINT;
BEGIN

    SELECT quantity
    INTO total_quantity
    FROM orders
    WHERE id = NEW.order_id;

    SELECT COALESCE(SUM(quantity), 0)
    INTO executed_quantity
    FROM trades
    WHERE order_id = NEW.order_id
      AND id <= NEW.id;

    IF executed_quantity = total_quantity THEN

        SELECT id
        INTO new_status
        FROM order_statuses
        WHERE code = 'filled';

    ELSE

        SELECT id
        INTO new_status
        FROM order_statuses
        WHERE code = 'partial';

    END IF;

    IF new_status IS NULL THEN

        RAISE EXCEPTION
        'Необходимый статус отсутствует в справочнике';

    END IF;

    SELECT COALESCE(MAX(seq), 0) + 1
    INTO next_seq
    FROM order_events
    WHERE order_id = NEW.order_id;

    INSERT INTO order_events (
        order_id,
        seq,
        status_id,
        event_time
    )
    VALUES (
        NEW.order_id,
        next_seq,
        new_status,
        NEW.trade_time
    );

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_order_status
AFTER INSERT ON trades
FOR EACH ROW
EXECUTE FUNCTION update_order_status();

-- ==============================================
-- ТРИГГЕР №9
-- АВТОМАТИЧЕСКИЙ РАСЧЁТ ВЫПЛАТ
-- ==============================================

CREATE OR REPLACE FUNCTION calculate_payout()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    event_data RECORD;
    total_units BIGINT;
    redeemed_units BIGINT;
    account_data RECORD;
BEGIN

    SELECT *
    INTO account_data
    FROM accounts
    WHERE id = NEW.account_id
    FOR UPDATE;

    IF account_data.closing_time IS NOT NULL THEN

        RAISE EXCEPTION
        'Нельзя начислить выплату на закрытый счёт';

    END IF;

    SELECT
        e.instrument_id,
        e.record_on,
        e.amount_per_unit,
        it.code,
        it.reduces_position

    INTO event_data

    FROM income_events e
    JOIN income_types it
        ON e.type_id = it.id

    WHERE e.id = NEW.event_id;

    IF NOT FOUND THEN

        RAISE EXCEPTION
        'Событие выплаты не найдено';

    END IF;

    IF NEW.payment_time::DATE < event_data.record_on THEN

        RAISE EXCEPTION
        'Дата выплаты раньше даты фиксации';

    END IF;

    IF NEW.payment_time < account_data.opening_time THEN

        RAISE EXCEPTION
        'Дата выплаты раньше открытия счёта';

    END IF;

    SELECT COALESCE(
        SUM(
            CASE
                WHEN o.is_buy THEN t.quantity
                ELSE -t.quantity
            END
        ),
        0
    )
    INTO total_units

    FROM trades t
    JOIN orders o
        ON t.order_id = o.id
    JOIN listings l
        ON o.listing_id = l.id

    WHERE o.account_id = NEW.account_id
      AND l.instrument_id = event_data.instrument_id
      AND t.trade_time::DATE <= event_data.record_on;

    SELECT COALESCE(SUM(p.units), 0)
    INTO redeemed_units

    FROM payouts p
    JOIN income_events e
        ON p.event_id = e.id
    JOIN income_types it
        ON e.type_id = it.id

    WHERE p.account_id = NEW.account_id
      AND e.instrument_id = event_data.instrument_id
      AND it.reduces_position = TRUE
      AND p.payment_time::DATE < event_data.record_on;

    total_units := total_units - redeemed_units;

    IF total_units <= 0 THEN

        RAISE EXCEPTION
        'У клиента отсутствуют бумаги для начисления выплаты';

    END IF;

    IF event_data.reduces_position THEN

        IF NOT EXISTS (
            SELECT 1
            FROM bond_terms
            WHERE instrument_id = event_data.instrument_id
              AND face_value = event_data.amount_per_unit
              AND maturity_on = event_data.record_on
        ) THEN

            RAISE EXCEPTION
            'Некорректные условия погашения облигации';

        END IF;

        IF EXISTS (
            SELECT 1
            FROM payouts p
            JOIN income_events e
                ON p.event_id = e.id
            JOIN income_types it
                ON e.type_id = it.id
            WHERE p.account_id = NEW.account_id
              AND e.instrument_id = event_data.instrument_id
              AND it.reduces_position = TRUE
        ) THEN

            RAISE EXCEPTION
            'Облигация уже погашена';

        END IF;

    END IF;

    NEW.units := total_units;

    NEW.gross_amount :=
        total_units * event_data.amount_per_unit;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_calculate_payout
BEFORE INSERT ON payouts
FOR EACH ROW
EXECUTE FUNCTION calculate_payout();

-- ==============================================
-- ТРИГГЕР №10
-- АВТОМАТИЧЕСКАЯ НУМЕРАЦИЯ НАЛОГОВЫХ РАСЧЁТОВ
-- ==============================================

CREATE OR REPLACE FUNCTION set_tax_version()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    last_calculation TIMESTAMPTZ;
BEGIN

    PERFORM 1
    FROM accounts
    WHERE id = NEW.account_id
    FOR UPDATE;

    SELECT MAX(calculation_time)
    INTO last_calculation
    FROM tax_lines

    WHERE account_id = NEW.account_id
      AND tax_year = NEW.tax_year
      AND category_id = NEW.category_id;

    IF NEW.calculation_time < last_calculation THEN

        RAISE EXCEPTION
        'Нарушена последовательность налоговых расчётов';

    END IF;

    SELECT COALESCE(MAX(version), 0) + 1
    INTO NEW.version
    FROM tax_lines

    WHERE account_id = NEW.account_id
      AND tax_year = NEW.tax_year
      AND category_id = NEW.category_id;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_tax_version
BEFORE INSERT ON tax_lines
FOR EACH ROW
EXECUTE FUNCTION set_tax_version();

-- ==============================================
-- ТРИГГЕР №11
-- АВТОМАТИЧЕСКОЕ ФОРМИРОВАНИЕ ОТЧЁТОВ
-- ==============================================

CREATE OR REPLACE FUNCTION generate_report()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    client_name TEXT;
    account_number TEXT;
    document_name TEXT;
    account_opening TIMESTAMPTZ;

    start_period TIMESTAMPTZ;
    end_period TIMESTAMPTZ;

    total_deposits NUMERIC;
    total_withdrawals NUMERIC;

    trade_count BIGINT;
    total_purchases NUMERIC;
    total_sales NUMERIC;
    total_commission NUMERIC;

    total_dividends NUMERIC;
    total_coupons NUMERIC;
    total_redemptions NUMERIC;

    total_tax NUMERIC;
    total_refunds NUMERIC;

    trade_details TEXT;
    portfolio_details TEXT;

    report_text TEXT;

BEGIN

    -- Получение информации о клиенте

    SELECT
        CONCAT_WS(
            ' ',
            c.surname,
            c.given_name,
            c.patronymic
        ),
        a.account_no,
        a.opening_time

    INTO
        client_name,
        account_number,
        account_opening

    FROM accounts a
    JOIN clients c
        ON a.client_id = c.id

    WHERE a.id = NEW.account_id;

    -- Определение вида документа

    SELECT name
    INTO document_name
    FROM document_types
    WHERE id = NEW.type_id;

    -- Проверка периода отчёта

    IF NEW.from_date > NEW.to_date THEN

        RAISE EXCEPTION
        'Дата начала периода позже даты окончания';

    END IF;

    IF NEW.request_time IS NULL THEN
        NEW.request_time := CLOCK_TIMESTAMP();
    END IF;

    IF NEW.request_time > CLOCK_TIMESTAMP() THEN
        RAISE EXCEPTION
        'Дата запроса не может быть в будущем';
    END IF;

    IF NEW.to_date > NEW.request_time::DATE THEN

        NEW.report_content := NULL;
        NEW.rejection_reason :=
            'Запрошен период после даты запроса';

        NEW.completion_time := CLOCK_TIMESTAMP();

        RETURN NEW;

    END IF;

    IF NEW.to_date < account_opening::DATE THEN

        NEW.report_content := NULL;
        NEW.rejection_reason :=
            'В указанный период счёт ещё не был открыт';

        NEW.completion_time := CLOCK_TIMESTAMP();

        RETURN NEW;

    END IF;

    -- Начало и конец периода

    start_period := NEW.from_date::TIMESTAMPTZ;

    end_period := LEAST(
        (NEW.to_date + 1)::TIMESTAMPTZ,
        NEW.request_time + INTERVAL '1 microsecond'
    );

    -- Расчёт пополнений и выводов

    SELECT

        COALESCE(
            SUM(
                CASE
                    WHEN amount > 0 THEN amount
                    ELSE 0
                END
            ), 0
        ),

        COALESCE(
            SUM(
                CASE
                    WHEN amount < 0 THEN ABS(amount)
                    ELSE 0
                END
            ), 0
        )

    INTO
        total_deposits,
        total_withdrawals

    FROM cash_operations

    WHERE account_id = NEW.account_id
      AND operation_time >= start_period
      AND operation_time < end_period;

    -- Расчёт торговых операций

    SELECT

        COUNT(*),

        COALESCE(
            SUM(
                CASE
                    WHEN o.is_buy
                    THEN t.quantity * t.price
                    ELSE 0
                END
            ), 0
        ),

        COALESCE(
            SUM(
                CASE
                    WHEN NOT o.is_buy
                    THEN t.quantity * t.price
                    ELSE 0
                END
            ), 0
        ),

        COALESCE(SUM(t.fee), 0)

    INTO
        trade_count,
        total_purchases,
        total_sales,
        total_commission

    FROM trades t
    JOIN orders o
        ON t.order_id = o.id

    WHERE o.account_id = NEW.account_id
      AND t.trade_time >= start_period
      AND t.trade_time < end_period;

    -- Расчёт дивидендов, купонов и погашений

    SELECT

        COALESCE(
            SUM(
                CASE
                    WHEN it.code = 'dividend'
                    THEN p.gross_amount
                    ELSE 0
                END
            ), 0
        ),

        COALESCE(
            SUM(
                CASE
                    WHEN it.code = 'coupon'
                    THEN p.gross_amount
                    ELSE 0
                END
            ), 0
        ),

        COALESCE(
            SUM(
                CASE
                    WHEN it.code = 'redemption'
                    THEN p.gross_amount
                    ELSE 0
                END
            ), 0
        )

    INTO
        total_dividends,
        total_coupons,
        total_redemptions

    FROM payouts p
    JOIN income_events e
        ON p.event_id = e.id
    JOIN income_types it
        ON e.type_id = it.id

    WHERE p.account_id = NEW.account_id
      AND p.payment_time >= start_period
      AND p.payment_time < end_period;

    -- Расчёт удержанных и возвращённых налогов

    SELECT

        COALESCE(
            SUM(
                CASE
                    WHEN t.amount < 0
                    THEN ABS(t.amount)
                    ELSE 0
                END
            ), 0
        ),

        COALESCE(
            SUM(
                CASE
                    WHEN t.amount > 0
                    THEN t.amount
                    ELSE 0
                END
            ), 0
        )

    INTO
        total_tax,
        total_refunds

    FROM tax_operations t
    JOIN tax_lines tl
        ON t.line_id = tl.id

    WHERE tl.account_id = NEW.account_id
      AND t.operation_time >= start_period
      AND t.operation_time < end_period;

    -- Формирование заголовка документа

    report_text :=

        '========================================' || E'\n' ||
        UPPER(document_name) || E'\n' ||
        '========================================' || E'\n\n' ||

        'Клиент: ' || client_name || E'\n' ||

        'Брокерский счёт: ' ||
        account_number || E'\n' ||

        'Период: ' ||
        TO_CHAR(NEW.from_date, 'DD.MM.YYYY') ||
        ' — ' ||
        TO_CHAR(NEW.to_date, 'DD.MM.YYYY') ||
        E'\n\n';

    -- ВИД ДОКУМЕНТА №1
    -- Брокерский отчёт

    IF document_name = 'Брокерский отчёт' THEN

        report_text := report_text ||

        'ДВИЖЕНИЕ ДЕНЕЖНЫХ СРЕДСТВ' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        'Пополнения: ' ||
        ROUND(total_deposits, 2) || ' руб.' || E'\n' ||

        'Выводы: ' ||
        ROUND(total_withdrawals, 2) || ' руб.' || E'\n\n' ||

        'ТОРГОВЫЕ ОПЕРАЦИИ' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        'Количество сделок: ' ||
        trade_count || E'\n' ||

        'Сумма покупок: ' ||
        ROUND(total_purchases, 2) || ' руб.' || E'\n' ||

        'Сумма продаж: ' ||
        ROUND(total_sales, 2) || ' руб.' || E'\n' ||

        'Общий торговый оборот: ' ||
        ROUND(total_purchases + total_sales, 2) ||
        ' руб.' || E'\n' ||

        'Комиссия брокера: ' ||
        ROUND(total_commission, 2) ||
        ' руб.' || E'\n\n' ||

        'ВЫПЛАТЫ ПО ЦЕННЫМ БУМАГАМ' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        'Дивиденды: ' ||
        ROUND(total_dividends, 2) || ' руб.' || E'\n' ||

        'Купоны: ' ||
        ROUND(total_coupons, 2) || ' руб.' || E'\n' ||

        'Погашение облигаций: ' ||
        ROUND(total_redemptions, 2) || ' руб.' || E'\n\n' ||

        'НАЛОГОВЫЕ ОПЕРАЦИИ' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        'Удержано налогов: ' ||
        ROUND(total_tax, 2) || ' руб.' || E'\n' ||

        'Возвращено налогов: ' ||
        ROUND(total_refunds, 2) || ' руб.' || E'\n\n' ||

        'ИЗМЕНЕНИЕ ДЕНЕЖНОГО ОСТАТКА' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        ROUND(
            total_deposits
            - total_withdrawals
            - total_purchases
            + total_sales
            - total_commission
            + total_dividends
            + total_coupons
            + total_redemptions
            - total_tax
            + total_refunds,
            2
        ) || ' руб.' || E'\n';

    -- ВИД ДОКУМЕНТА №2
    -- Отчёт о сделках

    ELSIF document_name = 'Отчёт о сделках' THEN

        SELECT STRING_AGG(

            TO_CHAR(t.trade_time, 'DD.MM.YYYY HH24:MI') ||

            ' | ' || l.ticker ||

            ' | ' ||

            CASE
                WHEN o.is_buy THEN 'Покупка'
                ELSE 'Продажа'
            END ||

            ' | Количество: ' || t.quantity ||

            ' | Цена: ' || t.price ||

            ' | Комиссия: ' || t.fee,

            E'\n' ORDER BY t.trade_time, t.id

        )

        INTO trade_details

        FROM trades t
        JOIN orders o
            ON t.order_id = o.id
        JOIN listings l
            ON o.listing_id = l.id

        WHERE o.account_id = NEW.account_id
          AND t.trade_time >= start_period
          AND t.trade_time < end_period;

        report_text := report_text ||

        'ИСТОРИЯ СДЕЛОК' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        COALESCE(
            trade_details,
            'За указанный период сделок не было'
        ) || E'\n\n' ||

        'Количество сделок: ' ||
        trade_count || E'\n' ||

        'Торговый оборот: ' ||
        ROUND(total_purchases + total_sales, 2) ||
        ' руб.' || E'\n' ||

        'Сумма комиссий: ' ||
        ROUND(total_commission, 2) ||
        ' руб.' || E'\n';

    -- ВИД ДОКУМЕНТА №3
    -- Налоговый отчёт

    ELSIF document_name = 'Налоговый отчёт' THEN

        report_text := report_text ||

        'НАЛОГОВЫЕ ОПЕРАЦИИ' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        'Удержано налогов: ' ||
        ROUND(total_tax, 2) ||
        ' руб.' || E'\n' ||

        'Возвращено налогов: ' ||
        ROUND(total_refunds, 2) ||
        ' руб.' || E'\n' ||

        'Чистая сумма удержаний: ' ||
        ROUND(total_tax - total_refunds, 2) ||
        ' руб.' || E'\n';

    -- ВИД ДОКУМЕНТА №4
    -- Отчёт о доходах

    ELSIF document_name = 'Отчёт о доходах' THEN

        report_text := report_text ||

        'ДОХОДЫ ПО ЦЕННЫМ БУМАГАМ' || E'\n' ||
        '----------------------------------------' || E'\n' ||

        'Дивиденды: ' ||
        ROUND(total_dividends, 2) ||
        ' руб.' || E'\n' ||

        'Купонные выплаты: ' ||
        ROUND(total_coupons, 2) ||
        ' руб.' || E'\n' ||

        'Общая сумма дивидендов и купонов: ' ||
        ROUND(total_dividends + total_coupons, 2) ||
        ' руб.' || E'\n';

    -- ВИД ДОКУМЕНТА №5
    -- Отчёт о составе портфеля

    ELSIF document_name = 'Отчёт о составе портфеля' THEN

        WITH movements AS (

            SELECT
                l.instrument_id,

                CASE
                    WHEN o.is_buy THEN t.quantity
                    ELSE -t.quantity
                END AS quantity

            FROM trades t
            JOIN orders o
                ON t.order_id = o.id
            JOIN listings l
                ON o.listing_id = l.id

            WHERE o.account_id = NEW.account_id
              AND t.trade_time < end_period

            UNION ALL

            SELECT
                e.instrument_id,
                -p.units

            FROM payouts p
            JOIN income_events e
                ON p.event_id = e.id
            JOIN income_types it
                ON e.type_id = it.id

            WHERE p.account_id = NEW.account_id
              AND it.reduces_position = TRUE
              AND p.payment_time < end_period

        ),

        positions AS (

            SELECT
                instrument_id,
                SUM(quantity) AS total_quantity

            FROM movements

            GROUP BY instrument_id

            HAVING SUM(quantity) > 0

        ),

        last_quotes AS (

            SELECT DISTINCT ON (l.instrument_id)
                l.instrument_id,
                q.close_price,
                q.quote_date

            FROM quotes q
            JOIN listings l
                ON q.listing_id = l.id

            WHERE q.quote_date <= NEW.to_date

            ORDER BY
                l.instrument_id,
                q.quote_date DESC,
                l.id

        )

        SELECT STRING_AGG(

            i.name ||

            ' | Количество: ' ||
            p.total_quantity ||

            ' | Стоимость: ' ||

            COALESCE(
                ROUND(
                    p.total_quantity * q.close_price,
                    2
                )::TEXT || ' руб.',
                'Нет котировки'
            ),

            E'\n' ORDER BY i.name

        )

        INTO portfolio_details

        FROM positions p

        JOIN instruments i
            ON p.instrument_id = i.id

        LEFT JOIN last_quotes q
            ON p.instrument_id = q.instrument_id;

        report_text := report_text ||

        'СОСТАВ ПОРТФЕЛЯ НА КОНЕЦ ПЕРИОДА' ||
        E'\n' ||

        '----------------------------------------' ||
        E'\n' ||

        COALESCE(
            portfolio_details,
            'Ценные бумаги отсутствуют'
        ) || E'\n';

    -- Неизвестный вид документа

    ELSE

        NEW.report_content := NULL;

        NEW.rejection_reason :=
            'Формирование данного документа не поддерживается';

        NEW.completion_time := CLOCK_TIMESTAMP();

        RETURN NEW;

    END IF;

    -- Завершение формирования документа

    NEW.completion_time := CLOCK_TIMESTAMP();

    report_text := report_text ||

        E'\n' ||
        '========================================' ||
        E'\n' ||

        'Дата формирования: ' ||

        TO_CHAR(
            NEW.completion_time,
            'DD.MM.YYYY HH24:MI:SS'
        ) ||

        E'\n' ||
        '========================================';

    NEW.report_content := report_text;

    NEW.rejection_reason := NULL;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_generate_report
BEFORE INSERT ON report_requests
FOR EACH ROW
EXECUTE FUNCTION generate_report();

-- ==============================================
-- ЗАПОЛНЕНИЕ НЕОБХОДИМЫХ СПРАВОЧНИКОВ
-- ==============================================

INSERT INTO order_statuses (
    code,
    name,
    is_final,
    requires_reason
)
VALUES
    ('accepted', 'Принята', FALSE, FALSE),
    ('partial', 'Частично исполнена', FALSE, FALSE),
    ('filled', 'Исполнена', TRUE, FALSE),
    ('cancelled', 'Отменена', TRUE, FALSE),
    ('expired', 'Истёк срок', TRUE, FALSE),
    ('rejected', 'Отклонена', TRUE, TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO income_types (
    code,
    name,
    reduces_position
)
VALUES
    ('dividend', 'Дивиденды', FALSE),
    ('coupon', 'Купон', FALSE),
    ('redemption', 'Погашение облигации', TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO instrument_types (name)
VALUES
    ('Обыкновенная акция'),
    ('Привилегированная акция'),
    ('Облигация'),
    ('Пай инвестиционного фонда')
ON CONFLICT DO NOTHING;

INSERT INTO document_types (name)
VALUES
    ('Брокерский отчёт'),
    ('Отчёт о сделках'),
    ('Налоговый отчёт'),
    ('Отчёт о доходах'),
    ('Отчёт о составе портфеля')
ON CONFLICT DO NOTHING;

COMMIT;

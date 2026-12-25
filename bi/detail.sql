SELECT trade_id, trade_date, trade_time_msk, client_id, account_id, order_id,
       side, order_type, ticker, exchange, isin, instrument, industry, tariff,
       tariff_version, fee_percent, quantity, price, turnover, commission
FROM core.fact_trades
WHERE trade_date >= DATE '2025-01-01' AND trade_date < DATE '2026-01-01'
ORDER BY trade_id;

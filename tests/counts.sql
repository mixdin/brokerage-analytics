SELECT 'countries' AS table_name, COUNT(*) AS rows_count
FROM countries

UNION ALL
SELECT 'regions', COUNT(*) FROM regions

UNION ALL
SELECT 'cities', COUNT(*) FROM cities

UNION ALL
SELECT 'clients', COUNT(*) FROM clients

UNION ALL
SELECT 'tax_residencies', COUNT(*) FROM tax_residencies

UNION ALL
SELECT 'account_types', COUNT(*) FROM account_types

UNION ALL
SELECT 'accounts', COUNT(*) FROM accounts

UNION ALL
SELECT 'tariffs', COUNT(*) FROM tariffs

UNION ALL
SELECT 'account_tariffs', COUNT(*) FROM account_tariffs

UNION ALL
SELECT 'industries', COUNT(*) FROM industries

UNION ALL
SELECT 'issuers', COUNT(*) FROM issuers

UNION ALL
SELECT 'instrument_types', COUNT(*) FROM instrument_types

UNION ALL
SELECT 'exchanges', COUNT(*) FROM exchanges

UNION ALL
SELECT 'instruments', COUNT(*) FROM instruments

UNION ALL
SELECT 'bond_terms', COUNT(*) FROM bond_terms

UNION ALL
SELECT 'listings', COUNT(*) FROM listings

UNION ALL
SELECT 'quotes', COUNT(*) FROM quotes

UNION ALL
SELECT 'cash_operations', COUNT(*) FROM cash_operations

UNION ALL
SELECT 'orders', COUNT(*) FROM orders

UNION ALL
SELECT 'order_statuses', COUNT(*) FROM order_statuses

UNION ALL
SELECT 'order_events', COUNT(*) FROM order_events

UNION ALL
SELECT 'trades', COUNT(*) FROM trades

UNION ALL
SELECT 'income_types', COUNT(*) FROM income_types

UNION ALL
SELECT 'income_events', COUNT(*) FROM income_events

UNION ALL
SELECT 'payouts', COUNT(*) FROM payouts

UNION ALL
SELECT 'tax_categories', COUNT(*) FROM tax_categories

UNION ALL
SELECT 'tax_lines', COUNT(*) FROM tax_lines

UNION ALL
SELECT 'tax_operations', COUNT(*) FROM tax_operations

UNION ALL
SELECT 'document_types', COUNT(*) FROM document_types

UNION ALL
SELECT 'report_requests', COUNT(*) FROM report_requests

ORDER BY rows_count DESC;

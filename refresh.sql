BEGIN ISOLATION LEVEL REPEATABLE READ;
REFRESH MATERIALIZED VIEW mart.client_geography;
REFRESH MATERIALIZED VIEW mart.instrument_performance;
REFRESH MATERIALIZED VIEW mart.tariff_performance;
REFRESH MATERIALIZED VIEW mart.client_segmentation;
REFRESH MATERIALIZED VIEW mart.monthly_performance;
REFRESH MATERIALIZED VIEW mart.order_execution;
REFRESH MATERIALIZED VIEW mart.revenue_concentration;
COMMIT;

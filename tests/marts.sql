BEGIN;
DO $$
BEGIN
    IF (SELECT count(*) FROM pg_matviews WHERE schemaname='mart' AND ispopulated)<>7
       OR (SELECT count(*) FROM pg_views WHERE schemaname='core')<>5
    THEN RAISE EXCEPTION 'Не все аналитические объекты доступны'; END IF;

    IF EXISTS (SELECT trade_id FROM core.fact_trades GROUP BY trade_id
               HAVING count(*)<>1 OR count(tariff_id)<>1)
       OR (SELECT count(*) FROM core.fact_trades)<>(SELECT count(*) FROM public.trades)
    THEN RAISE EXCEPTION 'Проверьте детализацию и тарифы сделок'; END IF;

    IF (SELECT count(*) FROM mart.order_execution)<>(SELECT count(*) FROM public.orders)
       OR (SELECT count(*) FROM mart.client_segmentation)<>(SELECT count(*) FROM public.clients)
       OR (SELECT count(*) FROM mart.client_geography)<>(SELECT count(*) FROM public.cities)
       OR (SELECT count(*) FROM mart.monthly_performance)<>12
    THEN RAISE EXCEPTION 'Потеря строк при агрегации'; END IF;

    IF (SELECT sum(revenue) FROM mart.monthly_performance) IS DISTINCT FROM
       (SELECT sum(commission) FROM mart.revenue_concentration)
    THEN RAISE EXCEPTION 'Комиссии не сходятся'; END IF;
END $$;

-- Новый город виден в public сразу, в mart только после пересчёта.
INSERT INTO public.cities(id,region_id,name,locality_type)
SELECT -1,min(id),'Тест обновления','Город' FROM public.regions;
DO $$
BEGIN
    IF EXISTS (SELECT FROM mart.client_geography WHERE city_id=-1)
    THEN RAISE EXCEPTION 'Снимок изменился до обновления'; END IF;
END $$;
REFRESH MATERIALIZED VIEW mart.client_geography;
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM mart.client_geography WHERE city_id=-1 AND clients_count=0)
    THEN RAISE EXCEPTION 'Новая строка не попала в витрину'; END IF;
    RAISE NOTICE 'Витрины проверены';
END $$;
ROLLBACK;

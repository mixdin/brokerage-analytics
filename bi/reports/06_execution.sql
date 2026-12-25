SELECT order_type AS "Тип заявки",
       count(*) AS "Всего заявок",
       count(*) FILTER (WHERE code='filled') AS "Исполнено полностью",
       count(*) FILTER (WHERE code='cancelled') AS "Отменено",
       count(*) FILTER (WHERE cancelled_after_fill) AS "Отмена после части сделки",
       count(*) FILTER (WHERE code='expired') AS "Истёк срок",
       count(*) FILTER (WHERE code='rejected') AS "Отклонено",
       count(*) FILTER (WHERE NOT is_final) AS "Незавершённые",
       round(count(*) FILTER (WHERE code='filled')*100.0/count(*),2) AS "Процент исполнения",
       round(count(*) FILTER (WHERE has_fills)*100.0/count(*),2) AS "Хотя бы одно исполнение (%)",
       round(avg(execution_minutes),2) AS "Среднее время исполнения (мин)"
FROM mart.order_execution
WHERE order_date >= DATE '2025-01-01' AND order_date < DATE '2026-01-01' AND code IS NOT NULL GROUP BY order_type ORDER BY count(*) DESC;

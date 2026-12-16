-- Block1--------
ANALYZE;
SELECT COUNT(*) AS orders_count, MIN(created_at), MAX(created_at) FROM Orders;

-- Block2---
EXPLAIN (ANALYZE, BUFFERS)
WITH order_states AS(
    SELECT 
        o.ID_Darkstore,
        o.ID_Order,
        o.final_amount,
        o.status,
        EXTRACT(MINUTE FROM (op.completed_at - o.created_at)) 
        + EXTRACT(HOUR FROM (op.completed_at - o.created_at)) * 60 
        + EXTRACT(DAY FROM (op.completed_at - o.created_at)) * 1440 
        AS diff_in_minutes,
        CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END AS order_cancelled,
        CASE WHEN EXISTS (
            SELECT 1
            FROM orderposition op
            JOIN SubstitutionOffer so ON op.ID_OrderPosition = so.ID_OrderPosition
            JOIN SubstitutionDecision sd ON so.ID_SubstitutionOffer = sd.ID_SubstitutionOffer
            WHERE op.ID_Order = o.ID_Order AND sd.decision_type = 'Accept'
        ) THEN 1 ELSE 0 END AS orders_sub,      --ассепнули замену
        CASE WHEN EXISTS (
            SELECT 1 FROM OrderPosition op 
            WHERE op.ID_Order = o.ID_Order AND op.status = 'Substituted'
            ) THEN 1 ELSE 0 END AS offer_sub    --предложили змену 
    FROM orders o 
    LEFT JOIN OrderPicking op ON o.ID_Order = op.ID_Order
    WHERE o.created_at BETWEEN '2026-09-01' AND '2026-11-12'
),
darkstore_states AS (
    SELECT ID_Darkstore,
        COUNT(*) AS cnt_rows,
        SUM(orders_sub) AS cnt_orders_sub,
        SUM(order_cancelled) AS cnt_order_cancelled,
        ROUND(AVG(final_amount), 2) AS avg_amount,
        ROUND(AVG(diff_in_minutes), 2) AS avg_time,

        SUM(offer_sub) AS cnt_offered_sub,
        SUM(orders_sub) AS cnt_accepted_sub,
        SUM(order_cancelled) AS cnt_cancelled,
        ROUND(SUM(offer_sub)::numeric / COUNT(*) * 100, 2) AS sub_dl,
        ROUND(SUM(order_cancelled)::numeric / COUNT(*) * 100, 2) AS cancel_dl,
        ROUND(SUM(CASE WHEN (offer_sub = 1 OR order_cancelled = 1) THEN 1 ELSE 0 END)::numeric / COUNT(*), 3) AS problems

    FROM order_states
    GROUP BY ID_Darkstore
)
SELECT *
FROM darkstore_states
WHERE cnt_rows >= 20 AND problems > 0.10
ORDER BY problems DESC;

-- Block3-----
-- вместо двух EXISTS вычисляем признаки
-- для всех позиций одним агрегированием по ID_Order.
-- MAX(0/1) показывает наличие хотя бы одного совпадения.


ANALYZE;

-- Block4----
EXPLAIN (ANALYZE, BUFFERS)
WITH substitution_states AS (
    SELECT pos.ID_Order,
        MAX(CASE WHEN sd.decision_type = 'Accept' THEN 1 ELSE 0 END) AS orders_sub,
        MAX(CASE WHEN pos.status = 'Substituted' THEN 1 ELSE 0 END) AS offer_sub
    FROM OrderPosition pos
    LEFT JOIN SubstitutionOffer so ON pos.ID_OrderPosition = so.ID_OrderPosition
    LEFT JOIN SubstitutionDecision sd ON so.ID_SubstitutionOffer = sd.ID_SubstitutionOffer
    GROUP BY pos.ID_Order
),
order_states AS(
    SELECT 
        o.ID_Darkstore,
        o.ID_Order,
        o.final_amount,
        o.status,
        EXTRACT(MINUTE FROM (op.completed_at - o.created_at)) 
        + EXTRACT(HOUR FROM (op.completed_at - o.created_at)) * 60 
        + EXTRACT(DAY FROM (op.completed_at - o.created_at)) * 1440 
        AS diff_in_minutes,
        CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END AS order_cancelled,
        COALESCE(s.orders_sub, 0) AS orders_sub,
        COALESCE(s.offer_sub, 0) AS offer_sub
    FROM orders o 
    LEFT JOIN OrderPicking op ON o.ID_Order = op.ID_Order
    LEFT JOIN substitution_states s ON s.ID_Order = o.ID_Order
    WHERE o.created_at BETWEEN '2026-09-01' AND '2026-11-12'
),
darkstore_states AS (
    SELECT ID_Darkstore,
        COUNT(*) AS cnt_rows,
        SUM(orders_sub) AS cnt_orders_sub,
        SUM(order_cancelled) AS cnt_order_cancelled,
        ROUND(AVG(final_amount), 2) AS avg_amount,
        ROUND(AVG(diff_in_minutes), 2) AS avg_time,

        SUM(offer_sub) AS cnt_offered_sub,
        SUM(orders_sub) AS cnt_accepted_sub,
        SUM(order_cancelled) AS cnt_cancelled,
        ROUND(SUM(offer_sub)::numeric / COUNT(*) * 100, 2) AS sub_dl,
        ROUND(SUM(order_cancelled)::numeric / COUNT(*) * 100, 2) AS cancel_dl,
        ROUND(SUM(CASE WHEN (offer_sub = 1 OR order_cancelled = 1) THEN 1 ELSE 0 END)::numeric / COUNT(*), 3) AS problems

    FROM order_states
    GROUP BY ID_Darkstore
)
SELECT *
FROM darkstore_states
WHERE cnt_rows >= 20 AND problems > 0.10
ORDER BY problems DESC;


-- Block5----
-- проверка на эквивалентность

WITH before_result AS (
WITH order_states AS(
    SELECT 
        o.ID_Darkstore,
        o.ID_Order,
        o.final_amount,
        o.status,
        EXTRACT(MINUTE FROM (op.completed_at - o.created_at)) 
        + EXTRACT(HOUR FROM (op.completed_at - o.created_at)) * 60 
        + EXTRACT(DAY FROM (op.completed_at - o.created_at)) * 1440 
        AS diff_in_minutes,
        CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END AS order_cancelled,
        CASE WHEN EXISTS (
            SELECT 1
            FROM orderposition op
            JOIN SubstitutionOffer so ON op.ID_OrderPosition = so.ID_OrderPosition
            JOIN SubstitutionDecision sd ON so.ID_SubstitutionOffer = sd.ID_SubstitutionOffer
            WHERE op.ID_Order = o.ID_Order AND sd.decision_type = 'Accept'
        ) THEN 1 ELSE 0 END AS orders_sub,      --ассепнули замену
        CASE WHEN EXISTS (
            SELECT 1 FROM OrderPosition op 
            WHERE op.ID_Order = o.ID_Order AND op.status = 'Substituted'
            ) THEN 1 ELSE 0 END AS offer_sub    --предложили змену 
    FROM orders o 
    LEFT JOIN OrderPicking op ON o.ID_Order = op.ID_Order
    WHERE o.created_at BETWEEN '2026-09-01' AND '2026-11-12'
),
darkstore_states AS (
    SELECT ID_Darkstore,
        COUNT(*) AS cnt_rows,
        SUM(orders_sub) AS cnt_orders_sub,
        SUM(order_cancelled) AS cnt_order_cancelled,
        ROUND(AVG(final_amount), 2) AS avg_amount,
        ROUND(AVG(diff_in_minutes), 2) AS avg_time,

        SUM(offer_sub) AS cnt_offered_sub,
        SUM(orders_sub) AS cnt_accepted_sub,
        SUM(order_cancelled) AS cnt_cancelled,
        ROUND(SUM(offer_sub)::numeric / COUNT(*) * 100, 2) AS sub_dl,
        ROUND(SUM(order_cancelled)::numeric / COUNT(*) * 100, 2) AS cancel_dl,
        ROUND(SUM(CASE WHEN (offer_sub = 1 OR order_cancelled = 1) THEN 1 ELSE 0 END)::numeric / COUNT(*), 3) AS problems

    FROM order_states
    GROUP BY ID_Darkstore
)
SELECT *
FROM darkstore_states
WHERE cnt_rows >= 20 AND problems > 0.10
ORDER BY problems DESC
), after_result AS (
WITH substitution_states AS (
    SELECT pos.ID_Order,
        MAX(CASE WHEN sd.decision_type = 'Accept' THEN 1 ELSE 0 END) AS orders_sub,
        MAX(CASE WHEN pos.status = 'Substituted' THEN 1 ELSE 0 END) AS offer_sub
    FROM OrderPosition pos
    LEFT JOIN SubstitutionOffer so ON pos.ID_OrderPosition = so.ID_OrderPosition
    LEFT JOIN SubstitutionDecision sd ON so.ID_SubstitutionOffer = sd.ID_SubstitutionOffer
    GROUP BY pos.ID_Order
),
order_states AS(
    SELECT 
        o.ID_Darkstore,
        o.ID_Order,
        o.final_amount,
        o.status,
        EXTRACT(MINUTE FROM (op.completed_at - o.created_at)) 
        + EXTRACT(HOUR FROM (op.completed_at - o.created_at)) * 60 
        + EXTRACT(DAY FROM (op.completed_at - o.created_at)) * 1440 
        AS diff_in_minutes,
        CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END AS order_cancelled,
        COALESCE(s.orders_sub, 0) AS orders_sub,
        COALESCE(s.offer_sub, 0) AS offer_sub
    FROM orders o 
    LEFT JOIN OrderPicking op ON o.ID_Order = op.ID_Order
    LEFT JOIN substitution_states s ON s.ID_Order = o.ID_Order
    WHERE o.created_at BETWEEN '2026-09-01' AND '2026-11-12'
),
darkstore_states AS (
    SELECT ID_Darkstore,
        COUNT(*) AS cnt_rows,
        SUM(orders_sub) AS cnt_orders_sub,
        SUM(order_cancelled) AS cnt_order_cancelled,
        ROUND(AVG(final_amount), 2) AS avg_amount,
        ROUND(AVG(diff_in_minutes), 2) AS avg_time,

        SUM(offer_sub) AS cnt_offered_sub,
        SUM(orders_sub) AS cnt_accepted_sub,
        SUM(order_cancelled) AS cnt_cancelled,
        ROUND(SUM(offer_sub)::numeric / COUNT(*) * 100, 2) AS sub_dl,
        ROUND(SUM(order_cancelled)::numeric / COUNT(*) * 100, 2) AS cancel_dl,
        ROUND(SUM(CASE WHEN (offer_sub = 1 OR order_cancelled = 1) THEN 1 ELSE 0 END)::numeric / COUNT(*), 3) AS problems

    FROM order_states
    GROUP BY ID_Darkstore
)
SELECT *
FROM darkstore_states
WHERE cnt_rows >= 20 AND problems > 0.10
ORDER BY problems DESC
)
(SELECT * FROM before_result EXCEPT ALL SELECT * FROM after_result)
UNION ALL
(SELECT * FROM after_result EXCEPT ALL SELECT * FROM before_result);

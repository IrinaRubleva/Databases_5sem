-- Block1----
DROP INDEX IF EXISTS lab7_q2_position_order;
DROP INDEX IF EXISTS lab7_q2_reserve_position;
DROP INDEX IF EXISTS lab7_q2_picking_order;
DROP INDEX IF EXISTS lab7_q2_fulfillment_picking;
DROP INDEX IF EXISTS lab7_q2_delivery_order;
DROP INDEX IF EXISTS lab7_q2_capture;
ANALYZE;
SELECT COUNT(*) AS orders_count FROM Orders;
SELECT COUNT(*) AS recent_orders FROM Orders WHERE created_at >= NOW() - INTERVAL '30 days';

-- Block2-----
EXPLAIN (ANALYZE, BUFFERS)
WITH order_issues AS(
    SELECT
    --позиция заказа без созданного резерва
    CASE WHEN o.status IN ('Confirmed', 'Assembling', 'Ready', 'Delivering', 'Delivered') 
    THEN (
        SELECT COUNT(*)
        FROM orderposition op
        WHERE op.ID_Order = o.ID_Order 
            AND NOT EXISTS(
                SELECT 1
                FROM reserve r
                WHERE r.ID_OrderPosition = op.ID_OrderPosition
            )
    ) ELSE 0 
    END AS cnt_pos_without_reserve,

    --завершённая сборка без фактически зафиксированных партий товара
    CASE WHEN NOT EXISTS (
        SELECT 1 
        FROM OrderPicking op
        JOIN ActualFulfillment af ON af.ID_OrderPicking = op.ID_OrderPicking
        WHERE op.ID_Order = o.ID_Order
    ) AND EXISTS (
        SELECT 1 FROM OrderPicking opick 
        WHERE opick.ID_Order = o.ID_Order AND opick.status = 'Completed'
    )   THEN 1 ELSE 0 
    END AS cnt_pos_no_fulfillment,

    --заказ в статусе доставки без созданной записи доставки
    CASE WHEN NOT EXISTS(
        SELECT 1
        FROM orderdelivery od 
        WHERE od.ID_Order = o.ID_Order
    ) AND o.status IN ('Delivering', 'Delivered')
    THEN 1 ELSE 0 
    END AS cnt_pos_no_delivery,


    --доставленный заказ без успешной операции окончательного списания оплаты
    CASE WHEN o.status = 'Delivered' 
        AND NOT EXISTS(
            SELECT 1
            FROM transactions t
            WHERE t.ID_Order = o.ID_Order 
                AND t.operation_type = 'Capture' AND t.status = 'Success'
        ) THEN 1 ELSE 0 
    END AS cnt_pos_no_transaction,

    (SELECT COUNT(*) 
    FROM orderposition op 
    WHERE op.ID_Order = o.ID_Order) AS cnt_pos,
    o.ID_Order,
    o.ID_Darkstore,
    o.created_at,
    o.status

    FROM orders o
    WHERE o.created_at >= NOW() - INTERVAL '30 days'
)
SELECT ID_Order,
    ID_Darkstore,
    created_at,
    status,
    cnt_pos,
    cnt_pos_without_reserve,
    cnt_pos_no_delivery,
    cnt_pos_no_fulfillment,
    cnt_pos_no_transaction
FROM order_issues
WHERE cnt_pos_without_reserve > 0 
   OR cnt_pos_no_delivery = 1 
   OR cnt_pos_no_fulfillment = 1 
   OR cnt_pos_no_transaction = 1
ORDER BY created_at DESC;

-- Block3--------

CREATE INDEX lab7_q2_position_order ON OrderPosition (ID_Order);

CREATE INDEX lab7_q2_reserve_position ON Reserve (ID_OrderPosition);

--CREATE INDEX lab7_q2_picking_order ON OrderPicking (ID_Order);

--CREATE INDEX lab7_q2_fulfillment_picking ON ActualFulfillment (ID_OrderPicking);

--CREATE INDEX lab7_q2_delivery_order ON OrderDelivery (ID_Order);

CREATE INDEX lab7_q2_capture ON Transactions (ID_Order)
WHERE operation_type = 'Capture' AND status = 'Success';

ANALYZE;

--- Block4-------
EXPLAIN (ANALYZE, BUFFERS)
WITH order_issues AS(
    SELECT
    --позиция заказа без созданного резерва
    CASE WHEN o.status IN ('Confirmed', 'Assembling', 'Ready', 'Delivering', 'Delivered') 
    THEN (
        SELECT COUNT(*)
        FROM orderposition op
        WHERE op.ID_Order = o.ID_Order 
            AND NOT EXISTS(
                SELECT 1
                FROM reserve r
                WHERE r.ID_OrderPosition = op.ID_OrderPosition
            )
    ) ELSE 0 
    END AS cnt_pos_without_reserve,

    --завершённая сборка без фактически зафиксированных партий товара
    CASE WHEN NOT EXISTS (
        SELECT 1 
        FROM OrderPicking op
        JOIN ActualFulfillment af ON af.ID_OrderPicking = op.ID_OrderPicking
        WHERE op.ID_Order = o.ID_Order
    ) AND EXISTS (
        SELECT 1 FROM OrderPicking opick 
        WHERE opick.ID_Order = o.ID_Order AND opick.status = 'Completed'
    )   THEN 1 ELSE 0 
    END AS cnt_pos_no_fulfillment,

    --заказ в статусе доставки без созданной записи доставки
    CASE WHEN NOT EXISTS(
        SELECT 1
        FROM orderdelivery od 
        WHERE od.ID_Order = o.ID_Order
    ) AND o.status IN ('Delivering', 'Delivered')
    THEN 1 ELSE 0 
    END AS cnt_pos_no_delivery,


    --доставленный заказ без успешной операции окончательного списания оплаты
    CASE WHEN o.status = 'Delivered' 
        AND NOT EXISTS(
            SELECT 1
            FROM transactions t
            WHERE t.ID_Order = o.ID_Order 
                AND t.operation_type = 'Capture' AND t.status = 'Success'
        ) THEN 1 ELSE 0 
    END AS cnt_pos_no_transaction,

    (SELECT COUNT(*) 
    FROM orderposition op 
    WHERE op.ID_Order = o.ID_Order) AS cnt_pos,
    o.ID_Order,
    o.ID_Darkstore,
    o.created_at,
    o.status

    FROM orders o
    WHERE o.created_at >= NOW() - INTERVAL '30 days'
)
SELECT ID_Order,
    ID_Darkstore,
    created_at,
    status,
    cnt_pos,
    cnt_pos_without_reserve,
    cnt_pos_no_delivery,
    cnt_pos_no_fulfillment,
    cnt_pos_no_transaction
FROM order_issues
WHERE cnt_pos_without_reserve > 0 
   OR cnt_pos_no_delivery = 1 
   OR cnt_pos_no_fulfillment = 1 
   OR cnt_pos_no_transaction = 1
ORDER BY created_at DESC;

-- Block5----
SELECT indexname, pg_size_pretty(pg_relation_size((quote_ident(schemaname) || '.' || quote_ident(indexname))::regclass)) AS size
FROM pg_indexes
WHERE indexname LIKE 'lab7_q2_%'
ORDER BY indexname;
SELECT pg_size_pretty(pg_database_size(current_database()));
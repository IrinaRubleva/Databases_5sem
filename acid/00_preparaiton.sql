BEGIN;

WITH base AS (
    SELECT
        d.ID_Darkstore,
        p.ID_Product,
        v.ID_Vendor,
        c.ID_Customer
    FROM DarkStore d
    CROSS JOIN Product p
    CROSS JOIN Vendor v
    CROSS JOIN Customer c
    WHERE d.status = 'Active'
        AND p.status = 'Active'
        AND v.cooperation_status = 'Cooperate'
    ORDER BY d.ID_Darkstore,
             p.ID_Product,
             v.ID_Vendor,
             c.ID_Customer
    LIMIT 1
),

-- создаём новую партию с одной единицей товара
new_batch AS (
    INSERT INTO Batch (
        ID_Darkstore,
        ID_Product,
        ID_Vendor,
        production_date,
        acceptance_date,
        expiration_date,
        init_quantity,
        current_balance,
        priority,
        status
    )
    SELECT
        ID_Darkstore,
        ID_Product,
        ID_Vendor,
        NOW() - INTERVAL '2 days',
        NOW() - INTERVAL '1 day',
        NOW() + INTERVAL '30 days',
        1,
        1,
        0,
        'Available'
    FROM base
    RETURNING ID_Batch, ID_Product, ID_Darkstore
),

-- создаём два заказа
new_orders AS (
    INSERT INTO Orders (
        ID_Customer,
        ID_Darkstore,
        created_at,
        planned_amount,
        total_weight,
        status
    )
    SELECT
        b.ID_Customer,
        b.ID_Darkstore,
        NOW(),
        100,
        1,
        'Confirmed'
    FROM base b
    CROSS JOIN generate_series(1, 2)
    RETURNING ID_Order
),

-- создаём по одной позиции для каждого заказа
new_positions AS (
    INSERT INTO OrderPosition (
        ID_Order,
        ID_Product,
        quantity,
        unit_amount,
        status
    )
    SELECT
        o.ID_Order,
        b.ID_Product,
        1,
        100,
        'Planned'
    FROM new_orders o
    CROSS JOIN new_batch b
    RETURNING ID_OrderPosition
)

-- получаем идентификаторы для лабораторной
SELECT
    b.ID_Batch AS id_batch,
    b.ID_Product AS product_id,
    b.ID_Darkstore AS darkstore_id,
    MIN(p.ID_OrderPosition) AS min_orderPos,
    MAX(p.ID_OrderPosition) AS max_orderPos
FROM new_batch b
CROSS JOIN new_positions p
GROUP BY
    b.ID_Batch,
    b.ID_Product,
    b.ID_Darkstore;

COMMIT;
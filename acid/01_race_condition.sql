-- найти две позиции разных заказов одного даркстора
-- с одинаковым товаром, без резервов, и подходящую партию без резервов
SELECT b.ID_Batch, b.ID_Product, b.ID_Darkstore,
       p1.ID_OrderPosition AS position1,
       p2.ID_OrderPosition AS position2
FROM Batch b
JOIN Orders o1 ON o1.ID_Darkstore = b.ID_Darkstore
JOIN OrderPosition p1 ON p1.ID_Order = o1.ID_Order
    AND p1.ID_Product = b.ID_Product
JOIN Orders o2 ON o2.ID_Darkstore = b.ID_Darkstore
    AND o2.ID_Order <> o1.ID_Order
JOIN OrderPosition p2 ON p2.ID_Order = o2.ID_Order
    AND p2.ID_Product = b.ID_Product
WHERE b.status = 'Available' AND b.expiration_date > NOW()
    AND o1.status IN ('Confirmed', 'Assembling')
    AND o2.status IN ('Confirmed', 'Assembling')
    AND p1.status = 'Planned' AND p2.status = 'Planned'
    AND p1.quantity >= 1 AND p2.quantity >= 1
    AND p1.ID_OrderPosition < p2.ID_OrderPosition
    AND NOT EXISTS (SELECT 1 FROM Reserve r WHERE r.ID_Batch = b.ID_Batch)
    AND NOT EXISTS (SELECT 1 FROM Reserve r WHERE r.ID_OrderPosition IN
        (p1.ID_OrderPosition, p2.ID_OrderPosition))
    AND NOT EXISTS (SELECT 1 FROM ActualFulfillment a WHERE a.ID_Batch = b.ID_Batch
        OR a.ID_OrderPosition IN (p1.ID_OrderPosition, p2.ID_OrderPosition))
    AND NOT EXISTS (SELECT 1 FROM WriteOff w WHERE w.ID_Batch = b.ID_Batch)
LIMIT 10;

-- Шаг0 T1: установка начального остатка (один раз)
UPDATE Batch SET init_quantity = 1, current_balance = 1
WHERE ID_Batch = 327;

-- Шаг1 T1
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT current_balance FROM Batch WHERE ID_Batch = 327;

-- Шаг2 T2
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT current_balance FROM Batch WHERE ID_Batch = 327;

-- Шаг3 T1: прочитали 1, вычислили 1 - 1 = 0

INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at)
VALUES (327, 2220, 1, NOW() + INTERVAL '30 minutes');

-- Шаг4 T2: используем ранее прочитанное значение 1

INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at)
VALUES (327, 2221, 1, NOW() + INTERVAL '30 minutes');

---- Шаг4.1 T1:
COMMIT;

-- Шаг4.2 T2:
COMMIT;

-- Шаг5 T1: проверка на 1, 0, 2, false
SELECT b.current_balance,
       COALESCE(SUM(r.reserved_quantity), 0) AS reserved,
       b.current_balance >=
           COALESCE(SUM(r.reserved_quantity), 0) AS invariant_ok
FROM Batch b
LEFT JOIN Reserve r ON r.ID_Batch = b.ID_Batch
    AND r.status = 'Active'
WHERE b.ID_Batch = 327
GROUP BY b.ID_Batch;

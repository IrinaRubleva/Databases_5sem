DROP TABLE IF EXISTS demo;

-- любой заказ
CREATE TEMP TABLE demo AS
SELECT o.ID_Order
FROM Orders o
LIMIT 1  OFFSET 26;

SELECT ID_Order AS demo_order_id FROM demo;

-- перемотка в 'New'
UPDATE Orders 
SET status = 'New'
WHERE ID_Order = (SELECT ID_Order FROM demo);

-- перемотка в 'Planned'
UPDATE OrderPosition 
SET status = 'Planned'
WHERE ID_Order = (SELECT ID_Order FROM demo);

-- удаляем старые резервы (чтобы процедура создала их заново)
DELETE FROM Reserve 
WHERE ID_OrderPosition IN (
    SELECT ID_OrderPosition FROM OrderPosition WHERE ID_Order = (SELECT ID_Order FROM demo)
);

-- возвращаем зарезервированный товар на склад (чтобы хватило баланса)
UPDATE Batch b
SET current_balance = current_balance + r.reserved_quantity
FROM Reserve r
JOIN OrderPosition op ON r.ID_OrderPosition = op.ID_OrderPosition
WHERE op.ID_Order = (SELECT ID_Order FROM demo)
  AND b.ID_Batch = r.ID_Batch;


-- 3
SELECT '=== ДО ===' AS stage;

SELECT ID_Order, status, planned_amount, final_amount, total_weight
FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT ID_OrderPosition, ID_Product, quantity, unit_amount, status
FROM OrderPosition 
WHERE ID_Order = (SELECT ID_Order FROM demo);


SELECT b.ID_Batch, b.ID_Product, b.current_balance, b.expiration_date, b.status
FROM Batch b
JOIN OrderPosition op ON b.ID_Product = op.ID_Product
WHERE op.ID_Order = (SELECT ID_Order FROM demo)
  AND b.ID_Darkstore = (SELECT ID_Darkstore FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo))
  AND b.status = 'Available'
  AND b.expiration_date > NOW()
ORDER BY b.ID_Product, b.expiration_date;

-- резервов ещё нет
SELECT COUNT(*) AS reserves_count
FROM Reserve r
JOIN OrderPosition op ON r.ID_OrderPosition = op.ID_OrderPosition
WHERE op.ID_Order = (SELECT ID_Order FROM demo);


-- 4
DO $$
DECLARE
    v_id INT;
    v_reserves INT;
    v_qty NUMERIC;
BEGIN
    SELECT ID_Order INTO v_id FROM demo;
    CALL confirm_order_and_reserve(v_id, v_reserves, v_qty);
    
    RAISE NOTICE '-------------------------------';
    RAISE NOTICE ' Процедура успешно завершена';
    RAISE NOTICE ' Заказ №%', v_id;
    RAISE NOTICE ' Создано резервов: %', v_reserves;
    RAISE NOTICE ' Зарезервировано: %', v_qty;
    RAISE NOTICE '-------------------------------';
END;
$$;


-- 5
SELECT '=== ПОСЛЕ ===' AS stage;

SELECT ID_Order, status, planned_amount, final_amount, total_weight
FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT ID_OrderPosition, ID_Product, quantity, unit_amount, status
FROM OrderPosition 
WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT r.ID_Reserve, r.ID_Batch, r.ID_OrderPosition, r.reserved_quantity, r.expires_at, r.status
FROM Reserve r
JOIN OrderPosition op ON r.ID_OrderPosition = op.ID_OrderPosition
WHERE op.ID_Order = (SELECT ID_Order FROM demo)
ORDER BY r.ID_Reserve;

SELECT b.ID_Batch, b.ID_Product, b.current_balance, b.expiration_date, b.status
FROM Batch b
JOIN OrderPosition op ON b.ID_Product = op.ID_Product
WHERE op.ID_Order = (SELECT ID_Order FROM demo)
  AND b.ID_Darkstore = (SELECT ID_Darkstore FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo))
ORDER BY b.ID_Product, b.expiration_date;
DROP TABLE IF EXISTS demo;

--1
-- находим подходящий заказ и сохраняем его ID
CREATE TEMP TABLE demo AS
SELECT o.ID_Order
FROM Orders o
JOIN OrderPicking op ON o.ID_Order = op.ID_Order
JOIN ActualFulfillment af ON op.ID_OrderPicking = af.ID_OrderPicking
WHERE o.status = 'Assembling' 
  AND op.status = 'In Progress'
LIMIT 1;

SELECT ID_Order AS demo_order_id FROM demo;

UPDATE Orders 
SET final_amount = NULL, 
    status = 'Assembling'
WHERE ID_Order = (SELECT ID_Order FROM demo);

-- перемотка состояния
UPDATE OrderPicking 
SET status = 'In Progress', 
    completed_at = NULL
WHERE ID_Order = (SELECT ID_Order FROM demo);

DELETE FROM Transactions 
WHERE ID_Order = (SELECT ID_Order FROM demo)
  AND operation_type = 'Correction';


--2
SELECT ID_Order, status, planned_amount, final_amount, total_weight 
FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT ID_OrderPicking, status, started_at, completed_at 
FROM OrderPicking WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT af.ID_OrderPosition, af.actual_quantity, af.actual_price, p.is_weighted
FROM ActualFulfillment af
JOIN OrderPosition op ON af.ID_OrderPosition = op.ID_OrderPosition
JOIN Product p ON op.ID_Product = p.ID_Product
WHERE af.ID_OrderPicking = (SELECT ID_OrderPicking FROM OrderPicking WHERE ID_Order = (SELECT ID_Order FROM demo));

-- Транзакции (без Correction)
SELECT operation_type, amount, status 
FROM Transactions WHERE ID_Order = (SELECT ID_Order FROM demo);


--3
SELECT '-------Было-----------';

SELECT ID_Order, status, planned_amount, final_amount, total_weight
FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT ID_OrderPicking, status, started_at, completed_at
FROM OrderPicking WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT operation_type, amount, status
FROM Transactions WHERE ID_Order = (SELECT ID_Order FROM demo)
ORDER BY created_at;


DO $$
DECLARE
    v_id INT;
    v_order_id INT;
    v_planned NUMERIC;
    v_final NUMERIC;
    v_correction NUMERIC;
    v_weight NUMERIC;
BEGIN
    SELECT ID_Order INTO v_id FROM demo;
    CALL complete_order(v_id, v_order_id, v_planned, v_final, v_correction, v_weight);
    
    RAISE NOTICE '-------------------------------';
    RAISE NOTICE ' Процедура успешно завершена';
    RAISE NOTICE ' Заказ №%', v_order_id;
    RAISE NOTICE ' Запланировано: % руб.', v_planned;
    RAISE NOTICE ' Итоговая сумма: % руб.', v_final;
    RAISE NOTICE ' Коррекция: % руб.', v_correction;
    RAISE NOTICE ' Фактический вес: % кг', v_weight;
    RAISE NOTICE '-------------------------------';
END;
$$;


SELECT '-------Стало-----------';

SELECT ID_Order, status, planned_amount, final_amount, total_weight
FROM Orders WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT ID_OrderPicking, status, started_at, completed_at
FROM OrderPicking WHERE ID_Order = (SELECT ID_Order FROM demo);

SELECT operation_type, amount, status
FROM Transactions WHERE ID_Order = (SELECT ID_Order FROM demo)
ORDER BY created_at;
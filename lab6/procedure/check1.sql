
BEGIN;
DO $$
DECLARE
    ds INT := (SELECT ID_Darkstore FROM DarkStore LIMIT 1);
    vend INT := (SELECT ID_Vendor FROM Vendor LIMIT 1);
    cust INT := (SELECT ID_Customer FROM Customer LIMIT 1);
    prod INT;
    ord INT;
    pos INT;
    b1 INT;
    b2 INT;
    v_reserves INT;
    v_qty NUMERIC;
BEGIN
    INSERT INTO Product (name_, category, unit)
    VALUES ('Тест процедуры 1', 'drinks', 'pcs') RETURNING ID_Product INTO prod;
    INSERT INTO Orders (ID_Customer, ID_Darkstore, planned_amount)
    VALUES (cust, ds, 100) RETURNING ID_Order INTO ord;
    INSERT INTO OrderPosition (ID_Order, ID_Product, quantity)
    VALUES (ord, prod, 11) RETURNING ID_OrderPosition INTO pos;

    INSERT INTO Batch (ID_Darkstore, ID_Product, ID_Vendor, production_date,
                       expiration_date, init_quantity, current_balance)
    VALUES (ds, prod, vend, NOW()-INTERVAL '1 day', NOW()+INTERVAL '2 days', 4, 4)
    RETURNING ID_Batch INTO b1;
    INSERT INTO Batch (ID_Darkstore, ID_Product, ID_Vendor, production_date,
                       expiration_date, init_quantity, current_balance)
    VALUES (ds, prod, vend, NOW()-INTERVAL '1 day', NOW()+INTERVAL '5 days', 6, 6)
    RETURNING ID_Batch INTO b2;

    -- не ок: нужно 11, доступно 10. Проверяем откат.
    BEGIN
        CALL confirm_order_and_reserve(ord, v_reserves, v_qty);
        RAISE EXCEPTION 'ОШИБКА: недостаток товара не обнаружен';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE 'Недостаточно товара%' THEN RAISE; END IF;
        RAISE NOTICE 'Негативный тест: %', SQLERRM;
    END;
    IF EXISTS (SELECT 1 FROM Reserve WHERE ID_OrderPosition = pos)
       OR (SELECT status FROM Orders WHERE ID_Order = ord) IS DISTINCT FROM 'New' THEN
        RAISE EXCEPTION 'ОШИБКА: частичные резервы сохранились';
    END IF;
    RAISE NOTICE 'Откат проверен: резервов нет, статус New';

    -- ок: нужно 8, берём 4+4 по FEFO.
    UPDATE OrderPosition SET quantity = 8 WHERE ID_OrderPosition = pos;
    CALL confirm_order_and_reserve(ord, v_reserves, v_qty);
    IF v_reserves IS DISTINCT FROM 2 OR v_qty IS DISTINCT FROM 8
       OR (SELECT SUM(reserved_quantity) FROM Reserve WHERE ID_OrderPosition = pos AND ID_Batch = b1) IS DISTINCT FROM 4
       OR (SELECT SUM(reserved_quantity) FROM Reserve WHERE ID_OrderPosition = pos AND ID_Batch = b2) IS DISTINCT FROM 4
       OR (SELECT status FROM Orders WHERE ID_Order = ord) IS DISTINCT FROM 'Confirmed' THEN
        RAISE EXCEPTION 'ОШИБКА: подтверждение заказа';
    END IF;
    RAISE NOTICE 'Позитивный тест: заказ %, резервов %, количество %, FEFO 4+4', ord, v_reserves, v_qty;

    BEGIN
        CALL confirm_order_and_reserve(ord, v_reserves, v_qty);
        RAISE EXCEPTION 'ОШИБКА: повторное подтверждение';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE 'Заказ % подтверждение невозможно' THEN RAISE; END IF;
        RAISE NOTICE 'Повторное подтверждение отклонено: %', SQLERRM;
    END;
END;
$$;
ROLLBACK;

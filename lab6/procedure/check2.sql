
BEGIN;
DO $$
DECLARE
    ds INT := (SELECT ID_Darkstore FROM DarkStore LIMIT 1);
    vend INT := (SELECT ID_Vendor FROM Vendor LIMIT 1);
    cust INT := (SELECT ID_Customer FROM Customer LIMIT 1);
    emp INT := (SELECT ID_Employee FROM Employee LIMIT 1);
    prod INT;
    ord INT;
    pos INT;
    batch_id INT;
    picking INT;
    v_id INT;
    v_planned NUMERIC;
    v_final NUMERIC;
    v_correction NUMERIC;
    v_weight NUMERIC;
BEGIN
    INSERT INTO Product (name_, category, unit, is_weighted)
    VALUES ('Тест процедуры 2', 'fruits', 'kg', true) RETURNING ID_Product INTO prod;
    INSERT INTO Batch (ID_Darkstore, ID_Product, ID_Vendor, production_date,
                       expiration_date, init_quantity, current_balance)
    VALUES (ds, prod, vend, NOW()-INTERVAL '1 day', NOW()+INTERVAL '5 days', 10, 10)
    RETURNING ID_Batch INTO batch_id;
    INSERT INTO Orders (ID_Customer, ID_Darkstore, planned_amount, status)
    VALUES (cust, ds, 60, 'Assembling') RETURNING ID_Order INTO ord;
    INSERT INTO OrderPosition (ID_Order, ID_Product, quantity, unit_amount)
    VALUES (ord, prod, 6, 10) RETURNING ID_OrderPosition INTO pos;
    INSERT INTO OrderPicking (ID_Order, ID_Employee)
    VALUES (ord, emp) RETURNING ID_OrderPicking INTO picking;

    INSERT INTO ActualFulfillment (ID_OrderPicking, ID_Batch, ID_OrderPosition, actual_quantity, actual_price)
    VALUES (picking, batch_id, pos, 2, 10), (picking, batch_id, pos, 3, 10);
    INSERT INTO Transactions (ID_Order, operation_type, amount, status)
    VALUES (ord, 'Authorization', 60, 'Success');

    -- ок: 2+3 кг, 50 рублей, коррекция -10 рублей.
    CALL complete_order(ord, v_id, v_planned, v_final, v_correction, v_weight);
    IF v_id IS DISTINCT FROM ord OR v_planned IS DISTINCT FROM 60
       OR v_final IS DISTINCT FROM 50 OR v_correction IS DISTINCT FROM -10
       OR v_weight IS DISTINCT FROM 5
       OR (SELECT status FROM OrderPicking WHERE ID_OrderPicking = picking) IS DISTINCT FROM 'Completed'
       OR NOT EXISTS (SELECT 1 FROM Transactions WHERE ID_Order = ord AND operation_type = 'Correction' AND amount = -10)
       OR NOT EXISTS (SELECT 1 FROM Transactions WHERE ID_Order = ord AND operation_type = 'Authorization' AND amount = 60) THEN
        RAISE EXCEPTION 'ОШИБКА: завершение сборки';
    END IF;
    RAISE NOTICE 'Позитивный тест: сумма %, вес %, коррекция %', v_final, v_weight, v_correction;

    -- не ок: повторное завершение.
    BEGIN
        CALL complete_order(ord, v_id, v_planned, v_final, v_correction, v_weight);
        RAISE EXCEPTION 'ОШИБКА: повторное завершение';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE 'Активная сборка%' THEN RAISE; END IF;
        RAISE NOTICE 'Негативный тест: %', SQLERRM;
    END;

    -- граница: авторизация равна итоговой сумме.
    UPDATE OrderPicking SET status = 'In Progress', completed_at = NULL
    WHERE ID_OrderPicking = picking;
    DELETE FROM Transactions WHERE ID_Order = ord;
    INSERT INTO Transactions (ID_Order, operation_type, amount, status)
    VALUES (ord, 'Authorization', 50, 'Success');
    CALL complete_order(ord, v_id, v_planned, v_final, v_correction, v_weight);
    IF v_final IS DISTINCT FROM 50 OR v_correction IS DISTINCT FROM 0
       OR EXISTS (SELECT 1 FROM Transactions WHERE ID_Order = ord AND operation_type = 'Correction') THEN
        RAISE EXCEPTION 'ОШИБКА: коррекция при равных суммах';
    END IF;
    RAISE NOTICE 'Граничный тест: итог 50, авторизация 50, коррекция 0';
END;
$$;
ROLLBACK;

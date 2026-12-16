BEGIN;
DO $$
DECLARE
    v_route_id INT;
    v_route_2 INT;
    v_order_1 INT;
    v_order_2 INT;
    v_order_3 INT;
    ds INT := (SELECT ID_Darkstore FROM DarkStore LIMIT 1);
    emp INT := (SELECT ID_Employee FROM Employee LIMIT 1);
    cust INT := (SELECT ID_Customer FROM Customer LIMIT 1);
BEGIN
    INSERT INTO CourierRoute (ID_Employee, ID_Darkstore, max_weight, current_weight)
    VALUES (emp, ds, 50, 0) RETURNING ID_CourierRoute INTO v_route_id;
    INSERT INTO CourierRoute (ID_Employee, ID_Darkstore, max_weight, current_weight)
    VALUES (emp, ds, 50, 0) RETURNING ID_CourierRoute INTO v_route_2;

    INSERT INTO Orders (ID_Customer, ID_Darkstore, total_weight, status)
    VALUES (cust, ds, 30, 'Confirmed') RETURNING ID_Order INTO v_order_1;
    INSERT INTO Orders (ID_Customer, ID_Darkstore, total_weight, status)
    VALUES (cust, ds, 20, 'Confirmed') RETURNING ID_Order INTO v_order_2;
    INSERT INTO Orders (ID_Customer, ID_Darkstore, total_weight, status)
    VALUES (cust, ds, 1, 'Confirmed') RETURNING ID_Order INTO v_order_3;

    INSERT INTO OrderDelivery (ID_Order, ID_CourierRoute)
    VALUES (v_order_1, v_route_id), (v_order_2, v_route_id);
    IF (SELECT current_weight FROM CourierRoute WHERE ID_CourierRoute = v_route_id) IS DISTINCT FROM 50 THEN
        RAISE EXCEPTION 'ОШИБКА: вес не равен 50';
    END IF;
    RAISE NOTICE 'Позитивный и граничный тест: 30+20 = 50 кг';

    BEGIN
        INSERT INTO OrderDelivery (ID_Order, ID_CourierRoute)
        VALUES (v_order_3, v_route_id);
        RAISE EXCEPTION 'ОШИБКА: лимит не сработал';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE 'Превышен лимит веса%' THEN RAISE; END IF;
        RAISE NOTICE 'Негативный тест: %', SQLERRM;
    END;
    IF (SELECT current_weight FROM CourierRoute WHERE ID_CourierRoute = v_route_id) IS DISTINCT FROM 50 THEN
        RAISE EXCEPTION 'ОШИБКА: вес изменился после отказа';
    END IF;

    UPDATE OrderDelivery SET ID_CourierRoute = v_route_2
    WHERE ID_Order = v_order_2;
    IF (SELECT current_weight FROM CourierRoute WHERE ID_CourierRoute = v_route_id) IS DISTINCT FROM 30
       OR (SELECT current_weight FROM CourierRoute WHERE ID_CourierRoute = v_route_2) IS DISTINCT FROM 20 THEN
        RAISE EXCEPTION 'ОШИБКА: перенос заказа';
    END IF;
    RAISE NOTICE 'Перенос: первый маршрут 30 кг, второй 20 кг';

    DELETE FROM OrderDelivery WHERE ID_Order = v_order_2;
    IF (SELECT current_weight FROM CourierRoute WHERE ID_CourierRoute = v_route_2) IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'ОШИБКА: удаление заказа';
    END IF;
    RAISE NOTICE 'Удаление: второй маршрут 0 кг';

    UPDATE Orders SET status = 'Cancelled' WHERE ID_Order = v_order_3;
    INSERT INTO OrderDelivery (ID_Order, ID_CourierRoute) VALUES (v_order_3, v_route_id);
    IF (SELECT current_weight FROM CourierRoute WHERE ID_CourierRoute = v_route_id) IS DISTINCT FROM 30 THEN
        RAISE EXCEPTION 'ОШИБКА: учтён отменённый заказ';
    END IF;
    RAISE NOTICE 'Отменённый заказ не учитывается';
END;
$$;
ROLLBACK;

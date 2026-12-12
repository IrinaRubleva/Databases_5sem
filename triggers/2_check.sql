BEGIN;

DO $$
DECLARE
    v_route_id INT;
    v_order_1 INT;
    v_order_2 INT;
BEGIN

    INSERT INTO CourierRoute (ID_Employee, ID_Darkstore, max_weight, current_weight, status)
    VALUES (1, 1, 50.000, 0, 'Planning')
    RETURNING ID_CourierRoute INTO v_route_id;

    INSERT INTO Orders (ID_Customer, ID_Darkstore, total_weight, status)
    VALUES (1, 1, 30.000, 'Confirmed')
    RETURNING ID_Order INTO v_order_1;
    INSERT INTO OrderDelivery (ID_Order, ID_CourierRoute) VALUES (v_order_1, v_route_id);

    INSERT INTO Orders (ID_Customer, ID_Darkstore, total_weight, status)
    VALUES (2, 1, 25.000, 'Confirmed')
    RETURNING ID_Order INTO v_order_2;
	
	--если неправильно, то exception вылетит здесь
    INSERT INTO OrderDelivery (ID_Order, ID_CourierRoute) VALUES (v_order_2, v_route_id);
    
    RAISE EXCEPTION 'Тест провален: лимит веса не сработал';
    
EXCEPTION
    WHEN OTHERS THEN
        -- Проверяем, что это именно наша ошибка лимита
        IF SQLERRM LIKE 'Превышен лимит веса%' THEN
            RAISE NOTICE 'Тест пройден: %', SQLERRM;
        ELSE
            RAISE;  
        END IF;
END;
$$;

-- current_weight остался 30 (а не 55)
SELECT ID_CourierRoute, max_weight, current_weight, status
FROM CourierRoute
WHERE status = 'Planning'
ORDER BY ID_CourierRoute DESC
LIMIT 1;
ROLLBACK;
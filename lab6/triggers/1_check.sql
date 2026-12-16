BEGIN;

DO $$
DECLARE
    ds_id int;
    prod_id int;
    vend_id int;
    cust_id int;
    ord_id int;
    pos_id int;
    batch_ok int;
    batch_exp int;
    res_id int;
BEGIN

    INSERT INTO DarkStore (address, service_zone)
    VALUES ('Тестовый адрес', 'Зона 1')
    RETURNING ID_Darkstore INTO ds_id;

    INSERT INTO Product (name_, category, unit)
    VALUES ('Тестовый товар', 'drinks', 'pcs')
    RETURNING ID_Product INTO prod_id;

    INSERT INTO Vendor (inn, name_, email)
    VALUES ('1234567890', 'Тест Поставщик', 'test_vendor@mail.com')
    RETURNING ID_Vendor INTO vend_id;

    INSERT INTO Customer (phone_number, email, password_hash)
    VALUES ('+79991112233', '1111@mail.com', 'hash')
    RETURNING ID_Customer INTO cust_id;

    INSERT INTO Orders (ID_Customer, ID_Darkstore, planned_amount)
    VALUES (cust_id, ds_id, 500)
    RETURNING ID_Order INTO ord_id;

    INSERT INTO OrderPosition (ID_Order, ID_Product, quantity)
    VALUES (ord_id, prod_id, 200)
    RETURNING ID_OrderPosition INTO pos_id;

    INSERT INTO Batch (ID_Darkstore, ID_Product, ID_Vendor, production_date, acceptance_date, expiration_date, init_quantity, current_balance)
    VALUES (ds_id, prod_id, vend_id, NOW() - INTERVAL '5 days', NOW() - INTERVAL '1 day', NOW() + INTERVAL '10 days', 100, 100)
    RETURNING ID_Batch INTO batch_ok;

    INSERT INTO Batch (ID_Darkstore, ID_Product, ID_Vendor, production_date, acceptance_date, expiration_date, init_quantity, current_balance)
    VALUES (ds_id, prod_id, vend_id, NOW() - INTERVAL '10 days', NOW() - INTERVAL '5 days', NOW() - INTERVAL '1 hour', 100, 100)
    RETURNING ID_Batch INTO batch_exp;

    -- успешно
    INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at, status)
    VALUES (batch_ok, pos_id, 60, NOW() + INTERVAL '1 hour', 'Active')
    RETURNING ID_Reserve INTO res_id;
    RAISE NOTICE 'Тест 1 пройден: резерв % успешно создан', res_id;

    -- зарезервировать больше остатка (40 < 50)
    BEGIN
        INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at, status)
        VALUES (batch_ok, pos_id, 50, NOW() + INTERVAL '1 hour', 'Active');
        RAISE EXCEPTION 'ОШИБКА ТЕСТА 2: Триггер пропустил превышение остатка!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE 'Недостаточно остатка%' THEN
            RAISE NOTICE 'Тест 2 пройден: перехвачена ошибка (%)', SQLERRM;
        ELSE
            RAISE;
        END IF;
    END;

    -- зарезервировать просроченную партию
    BEGIN
        INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at, status)
        VALUES (batch_exp, pos_id, 10, NOW() + INTERVAL '1 hour', 'Active');
        RAISE EXCEPTION 'ОШИБКА ТЕСТА 3: Триггер пропустил просроченную партию!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%истёкшим сроком годности%' THEN
            RAISE NOTICE 'Тест 3 пройден: перехвачена ошибка (%)', SQLERRM;
        ELSE
            RAISE;
        END IF;
    END;

    -- ок UPDATE (меняем 60 на 90 при общем остатке 100)
    UPDATE Reserve SET reserved_quantity = 90 WHERE ID_Reserve = res_id;
    RAISE NOTICE 'Тест 4 пройден: обновление до 90 прошло без двойного суммирования';   
    -- 90+4+7 > 100.
    BEGIN
        INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at, status)
        VALUES (batch_ok, pos_id, 4, NOW() + INTERVAL '1 hour', 'Active'),
               (batch_ok, pos_id, 7, NOW() + INTERVAL '1 hour', 'Active');
        RAISE EXCEPTION 'ОШИБКА: превышение при множественной вставке';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE 'Недостаточно остатка%' THEN RAISE; END IF;
        RAISE NOTICE 'Тест 5 пройден: множественная вставка отклонена';
    END;
    IF (SELECT SUM(reserved_quantity) FROM Reserve WHERE ID_Batch = batch_ok) <> 90 THEN
        RAISE EXCEPTION 'ОШИБКА: частичная вставка сохранилась';
    END IF;

    -- граница: 90+4+6 = 100.
    INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at, status)
    VALUES (batch_ok, pos_id, 4, NOW() + INTERVAL '1 hour', 'Active'),
           (batch_ok, pos_id, 6, NOW() + INTERVAL '1 hour', 'Active');
    IF (SELECT SUM(reserved_quantity) FROM Reserve WHERE ID_Batch = batch_ok) <> 100 THEN
        RAISE EXCEPTION 'ОШИБКА: итоговый резерв не равен 100';
    END IF;
    RAISE NOTICE 'Тест 6 пройден: зарезервировано ровно 100';
END $$;


ROLLBACK;

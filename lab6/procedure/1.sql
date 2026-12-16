--Процедура подтверждения заказа и создания резервов.
--Реализовать процедуру подтверждения заказа, которая получает идентификатор заказа, проверяет, 
--что заказ находится в состоянии, допускающем подтверждение, и для каждой позиции пытается сформировать 
--необходимый резерв товара на складе соответствующего даркстора. Резервирование выполнять по партиям 
--с непросроченным сроком годности, начиная с партий с наиболее ранним сроком годности, 
--пока требуемое количество позиции не будет полностью зарезервировано, для каждой используемой партии 
--создавать отдельную запись резерва. Если хотя бы по одной позиции доступного количества недостаточно, 
--процедура должна завершиться ошибкой и не сохранять частично созданные резервы; при успешном выполнении 
--изменить статус заказа на подтвержденный и вернуть информацию о количестве созданных резервов 
--и общей зарезервированной массе или количестве товара.

CREATE OR REPLACE PROCEDURE confirm_order_and_reserve(
    order_id INT,
    OUT reserves_created INT,
    OUT total_reserved_qty NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    order_status TEXT;
    darkstore_id INT;
    v_position RECORD;
    v_batch RECORD;
    remaining_qty NUMERIC(10,3);
    reserve_qty NUMERIC(10,3);
BEGIN

    SELECT status, ID_Darkstore
      INTO order_status, darkstore_id
      FROM Orders
     WHERE ID_Order = order_id
       FOR UPDATE;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Заказ % не найден', order_id;
    END IF;
    
    IF order_status != 'New' THEN
        RAISE EXCEPTION 'Заказ % в статусе "%", подтверждение невозможно', 
              order_id, order_status;
    END IF;
    
    reserves_created := 0;
    total_reserved_qty := 0;
    
    FOR v_position IN
        SELECT ID_OrderPosition, ID_Product, quantity
          FROM OrderPosition
         WHERE ID_Order = order_id AND status = 'Planned'
    LOOP
        remaining_qty := v_position.quantity;
        
        FOR v_batch IN
            SELECT b.ID_Batch,
                b.expiration_date,
                b.current_balance - (
                    SELECT COALESCE(SUM(r.reserved_quantity), 0)
                    FROM Reserve r
                    WHERE r.ID_Batch = b.ID_Batch
                        AND r.status = 'Active'
                ) AS available_balance
            FROM Batch b
            WHERE b.ID_Product = v_position.ID_Product
            AND b.ID_Darkstore = darkstore_id
            AND b.expiration_date > NOW()
            AND b.current_balance > 0
            AND b.status = 'Available'
            ORDER BY b.expiration_date ASC
            FOR UPDATE
        LOOP
            EXIT WHEN remaining_qty <= 0;
            
            IF v_batch.available_balance <= 0 THEN
                CONTINUE;
            END IF;

            reserve_qty := LEAST(remaining_qty, v_batch.available_balance);
            
            INSERT INTO Reserve (ID_Batch, ID_OrderPosition, reserved_quantity, expires_at)
            VALUES (v_batch.ID_Batch, v_position.ID_OrderPosition, reserve_qty, v_batch.expiration_date);
            
            UPDATE Batch
               SET current_balance = current_balance - reserve_qty
             WHERE ID_Batch = v_batch.ID_Batch;
            
            remaining_qty := remaining_qty - reserve_qty;
            reserves_created := reserves_created + 1;
            total_reserved_qty := total_reserved_qty + reserve_qty;
        END LOOP;
        
        IF remaining_qty > 0 THEN
            RAISE EXCEPTION 'Недостаточно товара для позиции %: не хватает %',
                  v_position.ID_OrderPosition, remaining_qty;
        END IF;
    END LOOP;  
    
    UPDATE Orders SET status = 'Confirmed' WHERE ID_Order = order_id;
    
    RAISE NOTICE 'Заказ №% подтверждён. Резервов: %, объём: %',
          order_id, reserves_created, total_reserved_qty;
END;
$$;
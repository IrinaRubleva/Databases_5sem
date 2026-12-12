--Процедура завершения сборки и расчёта итоговой суммы заказа.
--Реализовать процедуру завершения сборки заказа, которая на основании фактически собранных позиций 
--определяет итоговое количество товаров и окончательную стоимость заказа, учитывая фактический вес весовых товаров, 
--замены и фактическую цену собранных позиций. Процедура должна проверить, что сборка заказа существует и ещё не завершена, 
--рассчитать итоговую сумму по данным фактической комплектации, сохранить её в заказе, завершить сборку 
--и при наличии ранее выполненной авторизации платежа определить разницу между авторизованной и итоговой суммой. 
--Если итоговая сумма отличается от авторизованной, необходимо создать отдельную платежную операцию типа Correction, 
--исходную операцию авторизации изменять запрещается. После успешного завершения вернуть идентификатор заказа,
--исходную запланированную сумму, итоговую сумму, величину корректировки и фактически собранный вес заказа.



CREATE OR REPLACE PROCEDURE complete_order(
    p_order_id INT,
    OUT p_order_id_out INT,
    OUT p_planned_amount NUMERIC,
    OUT p_final_amount NUMERIC,
    OUT p_correction_amount NUMERIC,
    OUT p_actual_weight NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_picking_id INT;
    v_authorized_amount NUMERIC;
BEGIN

    SELECT ID_OrderPicking INTO v_picking_id
      FROM OrderPicking
     WHERE ID_Order = p_order_id AND status != 'Completed'
     ORDER BY started_at DESC
     LIMIT 1
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Активная сборка для заказа % не найдена', p_order_id;
    END IF;


    SELECT COALESCE(SUM(af.actual_quantity * COALESCE(af.actual_price, 0)), 0),
           COALESCE(SUM(CASE WHEN p.is_weighted THEN af.actual_quantity ELSE 0 END), 0),
           o.planned_amount
      INTO p_final_amount, p_actual_weight, p_planned_amount
      FROM Orders o
      LEFT JOIN ActualFulfillment af ON af.ID_OrderPicking = v_picking_id
      LEFT JOIN OrderPosition op ON op.ID_OrderPosition = af.ID_OrderPosition
      LEFT JOIN Product p ON p.ID_Product = op.ID_Product
     WHERE o.ID_Order = p_order_id
      GROUP BY o.planned_amount; 


    UPDATE Orders
       SET final_amount = p_final_amount, total_weight = p_actual_weight
     WHERE ID_Order = p_order_id;

    UPDATE OrderPicking
       SET status = 'Completed', completed_at = NOW()
     WHERE ID_OrderPicking = v_picking_id;


    SELECT amount INTO v_authorized_amount
      FROM Transactions
     WHERE ID_Order = p_order_id AND operation_type = 'Authorization' AND status = 'Success'
     ORDER BY created_at DESC
     LIMIT 1;

    p_correction_amount := COALESCE(p_final_amount - v_authorized_amount, 0);

    IF v_authorized_amount IS NOT NULL AND p_correction_amount != 0 THEN
        INSERT INTO Transactions (ID_Order, operation_type, amount, status)
        VALUES (p_order_id, 'Correction', p_correction_amount, 'Success');
    END IF;

    p_order_id_out := p_order_id;
END;
$$;




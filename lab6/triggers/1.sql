--Триггер контроля резервирования партий товара.
--Реализовать триггер, который при создании или изменении резерва проверяет возможность резервирования выбранной партии, 
--резерв не должен создаваться для партии с истекшим сроком годности, 
--резервируемое количество не должно превышать фактически доступный остаток партии с учётом уже активных резервов по этой же партии, 
--при нарушении любого из условий операция должна быть отклонена с понятным сообщением об ошибке. 
--Проверку выполнять до сохранения записи резерва, при изменении существующего резерва учитывать его предыдущее количество так, 
--чтобы запись не учитывалась дважды при расчете доступного остатка.

CREATE OR REPLACE FUNCTION tr_controle_reservation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    res_exp timestamptz;       
    res_cur_bl numeric;
    res_cnt_act numeric;
    res_available numeric; 
BEGIN
    SELECT expiration_date, current_balance INTO res_exp, res_cur_bl
    FROM Batch WHERE ID_Batch = NEW.ID_Batch;

    --резерв не должен создаваться для партии с истекшим сроком годности, 
    IF res_exp <= NOW() THEN
        RAISE EXCEPTION 'Партия % с истёкшим сроком годности', NEW.ID_Batch;
    END IF;

    --резервируемое количество (старое, до вставки или изменения)
    SELECT COALESCE(SUM(reserved_quantity), 0) INTO res_cnt_act
    FROM Reserve WHERE ID_Batch = NEW.ID_Batch AND status = 'Active';
    
    -- при изменении логика должна отличатся от вставки. т.к. мы можем проссумировать значение дважды
    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'Active'
        AND OLD.ID_Batch = NEW.ID_Batch THEN
            res_cnt_act := res_cnt_act - OLD.reserved_quantity;
        END IF;
    END IF;

    IF NEW.status IS DISTINCT FROM 'Active' THEN
        RETURN NEW;
    END IF;

    res_available := res_cur_bl - res_cnt_act;

    IF NEW.reserved_quantity > res_available THEN
        RAISE EXCEPTION 'Недостаточно остатка. Доступно: %, запрошено: %', res_available, NEW.reserved_quantity;
    END IF;
    RETURN NEW;
END;
$$;


DROP TRIGGER IF EXISTS controle_reserve ON Reserve;
CREATE TRIGGER controle_reserve
BEFORE INSERT OR UPDATE On Reserve
FOR EACH ROW
EXECUTE FUNCTION tr_controle_reservation()
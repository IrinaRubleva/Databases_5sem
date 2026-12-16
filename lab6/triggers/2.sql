--Реализовать триггер, который при назначении заказа на курьерский маршрут 
--или переносе заказа между маршрутами автоматически пересчитывает суммарный вес заказов маршрута 
--и не позволяет превысить установленный для маршрута предел max_weight(придумать максимальный вес самому), 
--при успешном назначении значение текущего веса маршрута должно быть актуализировано, 
--при удалении заказа из маршрута или его переносе на другой маршрут вес предыдущего маршрута 
--также должен быть пересчитан. 
--В расчёт включать только заказы, фактически закреплённые за маршрутом и не находящиеся в отменённом состоянии.


CREATE OR REPLACE FUNCTION courier_route_stat()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_weight    numeric(10,3);
    v_status    text;
    v_order_id  int;
    v_current   numeric(10,3);
    v_max       numeric(10,3);
BEGIN
    v_order_id := COALESCE(NEW.ID_Order, OLD.ID_Order);

    SELECT COALESCE(total_weight, 0), status
      INTO v_weight, v_status
      FROM Orders
     WHERE ID_Order = v_order_id;

    -- отменённые заказы не считать 
    IF v_status = 'Cancelled' THEN
        RETURN COALESCE(NEW, OLD);
    END IF;

    -- проверка лимита маршрута
    IF TG_OP IN ('INSERT', 'UPDATE')
       AND (TG_OP = 'INSERT' OR OLD.ID_CourierRoute IS DISTINCT FROM NEW.ID_CourierRoute) THEN

        SELECT COALESCE(current_weight, 0), max_weight
          INTO v_current, v_max
          FROM CourierRoute
         WHERE ID_CourierRoute = NEW.ID_CourierRoute;

        IF v_max IS NOT NULL AND v_current + v_weight > v_max THEN
            RAISE EXCEPTION
                'Превышен лимит веса маршрута %: максимум %, станет %',
                NEW.ID_CourierRoute, v_max, v_current + v_weight;
        END IF;
    END IF;

    -- вычитаем вес со старого маршрута
    IF TG_OP IN ('UPDATE', 'DELETE')
       AND (TG_OP = 'DELETE' OR OLD.ID_CourierRoute IS DISTINCT FROM NEW.ID_CourierRoute) THEN
        UPDATE CourierRoute
           SET current_weight = current_weight - v_weight
         WHERE ID_CourierRoute = OLD.ID_CourierRoute;
    END IF;

    -- прибавляем вес к новому маршруту
    IF TG_OP IN ('INSERT', 'UPDATE')
       AND (TG_OP = 'INSERT' OR OLD.ID_CourierRoute IS DISTINCT FROM NEW.ID_CourierRoute) THEN
        UPDATE CourierRoute
           SET current_weight = current_weight + v_weight
         WHERE ID_CourierRoute = NEW.ID_CourierRoute;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;


DROP TRIGGER IF EXISTS tr_courier_route_stat ON OrderDelivery;

CREATE TRIGGER tr_courier_route_stat
BEFORE INSERT OR UPDATE OR DELETE
ON OrderDelivery
FOR EACH ROW
EXECUTE FUNCTION courier_route_stat();
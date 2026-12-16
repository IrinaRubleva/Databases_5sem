-- Шаг0 T1: сброс
BEGIN;

DELETE FROM Reserve
WHERE ID_Batch = 328
AND ID_OrderPosition IN (2220, 2221);

UPDATE Batch SET current_balance = 1
WHERE ID_Batch = 328;

COMMIT;

-- Шаг1 T1: резервирование
BEGIN ISOLATION LEVEL SERIALIZABLE;

INSERT INTO Reserve (
    ID_Batch, ID_OrderPosition,
    reserved_quantity, expires_at, status
)
VALUES (328, 2220, 1,
        NOW() + INTERVAL '30 minutes', 'Active');

-- Шаг2 T2: 
BEGIN ISOLATION LEVEL SERIALIZABLE;

INSERT INTO Reserve (
    ID_Batch, ID_OrderPosition,
    reserved_quantity, expires_at, status
)
VALUES (328, 2221, 1,
        NOW() + INTERVAL '30 minutes', 'Active');

-- Шаг3 T1
COMMIT;

-- Шаг4 T2: запрос завершится без вставки строк
COMMIT;

-- Шаг5 T1: ожидается 1, 0, 1, true
SELECT b.init_quantity,
       b.current_balance,
       COALESCE(SUM(r.reserved_quantity), 0) AS reserved,
       b.current_balance -
           COALESCE(SUM(r.reserved_quantity), 0) AS available,
       b.current_balance >=
           COALESCE(SUM(r.reserved_quantity), 0) AS invariant_ok
FROM Batch b
LEFT JOIN Reserve r ON r.ID_Batch = b.ID_Batch
    AND r.status = 'Active'
WHERE b.ID_Batch = 328
GROUP BY b.ID_Batch;
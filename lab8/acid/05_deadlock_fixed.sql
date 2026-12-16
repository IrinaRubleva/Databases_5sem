-- Шаг1 T1
BEGIN;
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 318 FOR UPDATE;

-- Шаг2 T2 (ожидает завершения T1)
BEGIN;
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 318 FOR UPDATE;

-- Шаг3 T1
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 328 FOR UPDATE;

COMMIT;

-- Шаг4 T2 (после освобождения партии 318)
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 328 FOR UPDATE;

COMMIT;
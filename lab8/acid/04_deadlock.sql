-- обе партии существуют
SELECT ID_Batch
FROM Batch
WHERE ID_Batch IN (318, 328);

-- Шаг1 T1
BEGIN;
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 328 FOR UPDATE;

-- Шаг2 T2
BEGIN;
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 318 FOR UPDATE;

-- Шаг3 T1 (ожидает освобождения партии 318)
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 318 FOR UPDATE;

-- Шаг4 T2
SELECT ID_Batch FROM Batch
WHERE ID_Batch = 328 FOR UPDATE;

-- Шаг5 c Т1 и T2
ROLLBACK;
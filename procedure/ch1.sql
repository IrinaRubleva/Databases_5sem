

SELECT r.ID_Reserve, r.ID_Batch, r.ID_OrderPosition, 
       r.reserved_quantity, r.expires_at, r.status
FROM Reserve r
JOIN OrderPosition op ON r.ID_OrderPosition = op.ID_OrderPosition
WHERE op.ID_Order = 135;


SELECT b.ID_Batch, b.ID_Product, b.current_balance, b.expiration_date
FROM Batch b
JOIN Reserve r ON b.ID_Batch = r.ID_Batch
JOIN OrderPosition op ON r.ID_OrderPosition = op.ID_OrderPosition
WHERE op.ID_Order = 135;


SELECT ID_Order, status FROM Orders WHERE ID_Order = 135;

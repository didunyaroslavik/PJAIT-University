-- Example 1

DROP PROCEDURE IF EXISTS usp_CountOrders;
GO

CREATE PROCEDURE usp_CountOrders
    @CustomerID INT,
    @Status NVARCHAR(12) = NULL,
    @OrderCount INT OUTPUT
AS
BEGIN
    SET @OrderCount = 0;

    IF @CustomerID IS NULL OR @CustomerID <= 0
    BEGIN
        THROW 5001, 'CustomerID must be a positive number.', 1;
    end;

    IF NOT EXISTS (SELECT 1 FROM Customer WHERE ID = @CustomerID)
    BEGIN
        RETURN 1;
    end;

    SELECT @OrderCount = COUNT(*)
    FROM Orders
    WHERE Customer_ID = @CustomerID AND (@Status IS NULL OR Status = @Status);

    RETURN 0;
end;
GO

BEGIN
    DECLARE @ReturnCode INT, @Count INT;
    EXEC @ReturnCode = usp_CountOrders @CustomerID = 2, @Status = N'New', @OrderCount = @Count OUTPUT;
    SELECT @ReturnCode AS ReturnCode, @Count AS OrderCount;
end;
GO





-- Example 1 (practice)

DROP PROCEDURE IF EXISTS usp_CountUnits;
GO

CREATE PROCEDURE usp_CountUnits
    @OrderID INT,
    @ProductID INT = NULL,
    @Units INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @Units = 0;

    IF @OrderID IS NULL OR @OrderID <= 0
    BEGIN
        THROW 50001, 'OrderID must be a positive number.', 1;
    end;

    IF NOT EXISTS(SELECT 1 FROM Orders WHERE ID = @OrderID)
    BEGIN
        RETURN 1;
    end;

    SELECT @Units = COALESCE(SUM(Quantity), 0)
    FROM OrderItem
    WHERE Order_ID = @OrderID AND (@ProductID IS NULL OR Product_ID = @ProductID)

    RETURN 0;
end;
GO

BEGIN
    DECLARE @ReturnCode INT, @U INT;
    EXEC @ReturnCode = usp_CountUnits @OrderID = 1003, @ProductID = 101, @Units = @U OUTPUT;
    SELECT @ReturnCode AS ReturnCode, @U AS Units;
END;
GO





-- Example 2

DROP PROCEDURE IF EXISTS usp_FindDateReached;
GO

CREATE PROCEDURE usp_FindDateReached
    @OrderID INT,
    @Target DECIMAL(12,2),
    @DateReached DATE OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @DateReached = NULL;

    DECLARE PaymentCursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT PaymentDate, Amount
        FROM Payment
        WHERE Order_ID = @OrderID AND Status = 'Posted'
        ORDER BY PaymentDate, ID;

    DECLARE @PaymentDate DATE, @Amount DECIMAL(12,2);
    DECLARE @Running DECIMAL(12,2) = 0;

    OPEN PaymentCursor;
    FETCH NEXT FROM PaymentCursor INTO @PaymentDate, @Amount;

    WHILE @@FETCH_STATUS = 0 AND @DateReached IS NULL
    BEGIN
        SET @Running = @Running + @Amount;

        IF @Running >= @Target
        BEGIN
            SET @DateReached = @PaymentDate;
        END;

        FETCH NEXT FROM PaymentCursor INTO @PaymentDate, @Amount;
    END;

    CLOSE PaymentCursor;
    DEALLOCATE PaymentCursor;
END;
GO

BEGIN
    DECLARE @Date DATE;
    EXEC usp_FindDateReached @OrderID = 1003, @Target = 500, @DateReached = @Date OUTPUT;
    SELECT @Date AS DateReached;
END;
GO





-- Example 2 (practice)

DROP PROCEDURE IF EXISTS usp_FindOrderReached
GO
CREATE PROCEDURE usp_FindOrderReached
    @CustomerID INT,
    @Target DECIMAL(12,2),
    @OrderReached INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @OrderReached = NULL;

    IF @Target IS NULL OR @Target <= 0
    BEGIN
        THROW 50001, 'Target must be more than 0.', 1;
    end;

    DECLARE OrderCursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT o.ID, SUM(i.Quantity * i.UnitPrice) AS OrderValue
        FROM Orders o
        JOIN OrderItem i ON i.Order_ID = o.ID
        WHERE o.Customer_ID = @CustomerID AND o.Status <> 'Cancelled'
        GROUP BY o.ID, o.OrderDate
        ORDER BY o.OrderDate, o.ID;

    DECLARE @Running DECIMAL(12, 2) = 0;
    DECLARE @OrderID INT, @OrderValue DECIMAL(12,2);

    OPEN OrderCursor;
    FETCH NEXT FROM OrderCursor INTO @OrderID, @OrderValue;

    WHILE @@FETCH_STATUS = 0 AND @OrderReached IS NULL
    BEGIN
        SET @Running = @Running + @OrderValue;

        IF @Running >= @Target
        BEGIN
            SET @OrderReached = @OrderID;
        end;

        FETCH NEXT FROM OrderCursor INTO @OrderID, @OrderValue;
    end;

    CLOSE OrderCursor;
    DEALLOCATE OrderCursor;
end;
GO

BEGIN
    DECLARE @Order INT;
    EXEC usp_FindOrderReached @CustomerID = 1, @Target = 1000, @OrderReached = @Order OUTPUT;
    SELECT @Order AS OrderReached;
END;
GO





-- Example 3

DROP PROCEDURE IF EXISTS usp_OrdersPerDay;
GO

CREATE PROCEDURE usp_OrdersPerDay
    @DateFrom DATE,
    @DateTo DATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Result TABLE ([Day] DATE, OrderCount INT);
    DECLARE @CurrentDay DATE = @DateFrom;
    DECLARE @Count INT;

    WHILE @CurrentDay <= @DateTo
    BEGIN
        SELECT @Count = COUNT(*)
        FROM Orders
        WHERE OrderDate = @CurrentDay;

        INSERT INTO @Result ([Day], OrderCount)
        VALUES (@CurrentDay, @Count);

        SET @CurrentDay = DATEADD(DAY, 1, @CurrentDay);
    END;

    SELECT [Day], OrderCount
    FROM @Result
    ORDER BY [Day];
END;
GO

BEGIN
    EXEC usp_OrdersPerDay @DateFrom = '20261001', @DateTo = '20261007';
END;
GO





-- Example 3 (practice)

DROP PROCEDURE IF EXISTS usp_PaymentsPerDay;
GO
CREATE PROCEDURE usp_PaymentsPerDay
    @DateFrom DATE,
    @DateTo DATE,
    @TotalPosted DECIMAL(12, 2) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @TotalPosted = 0;

    IF @DateFrom IS NULL OR @DateTo IS NULL OR @DateFrom > @DateTo
    BEGIN
        THROW 50001, 'Invalid date range.', 1;
    end;

    DECLARE @Result TABLE([DAY] DATE, PaymentCount INT, Amount DECIMAL(12, 2));

    DECLARE @CurrentDay DATE = @DateFrom;
    DECLARE @PaymentCount INT, @Amount DECIMAL(12, 2);

    WHILE @CurrentDay <= @DateTo
    BEGIN
        SELECT @PaymentCount = COUNT(*), @Amount = COALESCE(SUM(Amount), 0)
        FROM Payment
        WHERE Status = 'Posted' AND PaymentDate = @CurrentDay;

        INSERT INTO @Result([Day], PaymentCount, Amount)
        VALUES (@CurrentDay, @PaymentCount, @Amount);

        SET @CurrentDay = DATEADD(DAY, 1, @CurrentDay);
    end

    SELECT [Day], PaymentCount, Amount
    FROM @Result
    ORDER BY [Day];

    SELECT @TotalPosted = COALESCE(SUM(Amount), 0)
    FROM @Result;

    IF @TotalPosted = 0
    BEGIN
        RETURN 1;
    end
    ELSE
    BEGIN
        RETURN 0;
    end
end;
GO
BEGIN
    DECLARE @RC INT, @Total DECIMAL(12,2);
    EXEC @RC = usp_PaymentsPerDay @DateFrom = '20261001', @DateTo = '20261004',
                                  @TotalPosted = @Total OUTPUT;
    SELECT @RC AS ReturnCode, @Total AS TotalPosted;
END;
GO





-- Task 1 (practice)

DROP PROCEDURE IF EXISTS usp_GetProduct;
GO

CREATE PROCEDURE usp_GetProduct
    @ProductID INT
AS
BEGIN
    SET NOCOUNT ON;

    IF @ProductID IS NULL OR @ProductID <= 0
    BEGIN
        THROW 50001, 'ProductID must be a positive number.', 1;
    END;

    DECLARE @Name NVARCHAR(100), @Category NVARCHAR(80), @Supplier NVARCHAR(100);
    DECLARE @Price DECIMAL(10,2), @IsActive BIT;
    DECLARE @AvailableStock INT, @Availability NVARCHAR(20);

    SELECT @Name = p.Name,
           @Category = c.Name,
           @Supplier = s.Name,
           @Price = p.Price,
           @IsActive = p.IsActive
    FROM Product AS p
    JOIN Category AS c ON c.ID = p.Category_ID
    JOIN Supplier AS s ON s.ID = p.Supplier_ID
    WHERE p.ID = @ProductID;

    IF @Name IS NULL
    BEGIN
        RETURN 1;
    END;

    SELECT @AvailableStock = COALESCE(SUM(i.Quantity), 0)
    FROM Inventory AS i
    JOIN Warehouse AS w ON w.ID = i.Warehouse_ID
    WHERE i.Product_ID = @ProductID AND w.IsActive = 1;

    IF @IsActive = 0
    BEGIN
        SET @Availability = 'Discontinued';
    END
    ELSE IF @AvailableStock = 0
    BEGIN
        SET @Availability = 'Out of stock';
    END
    ELSE
    BEGIN
        SET @Availability = 'Available';
    END;

    SELECT @ProductID AS ProductID, @Name AS Name, @Category AS Category,
           @Supplier AS Supplier, @Price AS Price,
           @AvailableStock AS AvailableStock, @Availability AS Availability;

    RETURN 0;
END;
GO

BEGIN
    DECLARE @ReturnCode INT;
    EXEC @ReturnCode = usp_GetProduct @ProductID = 101;
    SELECT @ReturnCode AS ReturnCode;
END;
GO





-- Task 1 (practice)

DROP PROCEDURE IF EXISTS usp_GetCustomer
GO
CREATE PROCEDURE usp_GetCustomer
    @CustomerID INT
AS
BEGIN
    IF @CustomerID IS NULL OR @CustomerID <= 0
    BEGIN
        THROW 50001, 'CustomerID must be a positive number.', 1;
    end;

    DECLARE @Name NVARCHAR(100), @City NVARCHAR(100), @OrderCount INT, @TotalSpent DECIMAL(12,2), @Level NVARCHAR(100);
    DECLARE @IsActive BIT;

    SELECT @Name = c.Name, @City = ci.Name, @IsActive = c.IsActive
    FROM Customer c
    JOIN City ci ON ci.ID = c.City_ID
    WHERE @CustomerID = c.ID;

    SELECT @OrderCount = COUNT(*)
    FROM Customer c
    JOIN Orders o ON o.Customer_ID = c.ID
    WHERE @CustomerID = c.ID AND o.Status <> 'Cancelled';

    SELECT @TotalSpent = COALESCE(SUM(i.Quantity * i.UnitPrice), 0)
    FROM Orders o
    JOIN OrderItem i ON i.Order_ID = o.ID
    WHERE o.Customer_ID = @CustomerID AND o.Status <> 'Cancelled';

    IF @Name IS NULL
    BEGIN
        RETURN 1;
    end

    IF @IsActive = 0
    BEGIN
        SET @Level = 'Inactive';
    end
    ELSE IF @OrderCount = 0
    BEGIN
        SET @Level = 'New';
    end
    ELSE
    BEGIN
        SET @Level = 'Regular';
    end

    SELECT @CustomerID AS CustomerID, @Name AS Name, @City AS City, @OrderCount AS OrderCount, @TotalSpent AS TotalSpent, @Level AS Level;
    RETURN 0;
end
GO
BEGIN
    DECLARE @ReturnCode INT;
    EXEC @ReturnCode = usp_GetCustomer @CustomerID = 3;
    SELECT @ReturnCode AS ReturnCode;
END;
GO





-- Task 2

DROP PROCEDURE IF EXISTS usp_GetOrderBalance
GO
CREATE PROCEDURE usp_GetOrderBalance
    @OrderID INT,
    @AmountDue DECIMAL(14, 2) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @AmountDue = NULL;

    IF @OrderID IS NULL OR @OrderID <= 0
    BEGIN
        THROW 50001, 'OrderID must be a positive integer.', 1;
    end

    DECLARE @OrderDate DATE, @OrderValue DECIMAL(14,2), @AmountPaid DECIMAL(14,2);

    SELECT @OrderDate = OrderDate
    FROM Orders
    WHERE ID = @OrderID;

    IF @OrderDate IS NULL
    BEGIN
        RETURN 1;
    end

    SELECT @OrderValue = COALESCE(SUM(Quantity * UnitPrice), 0)
    FROM OrderItem
    WHERE Order_ID = @OrderID;

    SELECT @AmountPaid = COALESCE(SUM(Amount), 0)
    FROM Payment
    WHERE Order_ID = @OrderID AND Status = N'Posted';

    SET @AmountDue = @OrderValue - @AmountPaid;

    SELECT @OrderID AS OrderID, @OrderValue AS OrderValue, @AmountPaid AS AmountPaid, @AmountDue AS AmountDue;
    RETURN 0;

end
GO
BEGIN
    DECLARE @ReturnCode INT, @Balance DECIMAL(14,2);
    EXEC @ReturnCode = usp_GetOrderBalance @OrderID = 1011, @AmountDue = @Balance OUTPUT;
    SELECT @ReturnCode AS ReturnCode, @Balance AS AmountDue;
end






-- Task 3

DROP PROCEDURE IF EXISTS usp_GetCustomerOrders
GO
CREATE PROCEDURE usp_GetCustomerOrders
    @CustomerID INT,
    @Status NVARCHAR(12) = NULL,
    @DateFrom DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @CustomerID IS NULL OR @CustomerID <= 0
    BEGIN
        THROW 50001, 'CustomerID must be a positive integer.', 1;
    end;

    IF @Status IS NOT NULL AND @Status NOT IN('New', 'Paid', 'Shipped', 'Cancelled')
    BEGIN
        THROW 50001, 'Status is invalid.', 1;
    end;

    DECLARE @Name NVARCHAR(100);

    SELECT @Name = Name FROM Customer WHERE ID = @CustomerID;

    IF @Name IS NULL
    BEGIN
        RETURN 1;
    end

    SELECT o.ID AS OrderID, o.orderDate, o.PaymentDueDate, o.Status, c.Name AS DeliveryCity
    FROM Orders o
    JOIN CustomerAddress a ON a.ID = o.Address_ID
    JOIN City c ON c.ID = a.City_ID
    WHERE o.Customer_ID = @CustomerID AND (@Status IS NULL OR o.Status = @Status)
        AND (@DateFrom IS NULL OR o.OrderDate >= @DateFrom)
    ORDER BY o.OrderDate DESC, o.ID DESC;

    RETURN 0;
end
GO
BEGIN
    EXEC usp_GetCustomerOrders @CustomerID = 2, @Status = N'New', @DateFrom = '20261010';
end;





-- Task 3 (practice)

DROP PROCEDURE IF EXISTS usp_GetCustomerPayments
GO
CREATE PROCEDURE usp_GetCustomerPayments
    @CustomerID INT,
    @Status NVARCHAR(15) = NULL,
    @DateFrom DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @CustomerID IS NULL OR @CustomerID <= 0
    BEGIN
        THROW 50001, 'CustomerID must be a positive integer.', 1;
    end;

    IF @Status IS NOT NULL AND @Status NOT IN('Posted', 'Rejected', 'Pending')
    BEGIN
        THROW 50001, 'Invalid status.', 1;
    end;

    DECLARE @Name NVARCHAR(100);
    SELECT @Name = Name FROM Customer WHERE ID = @CustomerID

    IF @Name IS NULL
    BEGIN
        RETURN 1;
    end;

    SELECT p.ID AS PaymentID, o.ID AS OrderID, p.PaymentDate, p.Amount, @Status AS Status
    FROM Orders o
    JOIN Payment p ON p.Order_ID = o.ID
    WHERE o.Customer_ID = @CustomerID AND
          (@Status IS NULL OR @Status = p.Status) AND
          (@DateFrom IS NULL OR p.PaymentDate >= @DateFrom)
    ORDER BY p.PaymentDate DESC, p.ID DESC;

    RETURN 0;
end;



















USE NSI;
GO

IF OBJECT_ID(N'dbo.SP122_Audit', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SP122_Audit (
        auditId BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SP122_Audit PRIMARY KEY,
        prkey INT NOT NULL,
        operation VARCHAR(6) NOT NULL CONSTRAINT CK_SP122_Audit_Operation
            CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
        changedAtUtc DATETIME2(7) NOT NULL,
        sqlLogin SYSNAME NOT NULL,
        beforeJson NVARCHAR(MAX) NULL,
        afterJson NVARCHAR(MAX) NULL
    );
END
GO

CREATE OR ALTER TRIGGER dbo.TR_SP122_Audit
ON dbo.[SP-122]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @changedAtUtc DATETIME2(7) = SYSUTCDATETIME();

    INSERT dbo.SP122_Audit (prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson)
    SELECT COALESCE(i.prkey, d.prkey),
           CASE WHEN d.prkey IS NULL THEN 'INSERT'
                WHEN i.prkey IS NULL THEN 'DELETE'
                ELSE 'UPDATE' END,
           @changedAtUtc, ORIGINAL_LOGIN(),
           CASE WHEN d.prkey IS NOT NULL THEN (
               SELECT d.ng, d.vg, d.kol, d.ves, d.udl, d.dm, d.prg, d.utv, d.rod, d.spec,
                      d.negab, d.n_slujb AS nSlujb, d.naz_gr AS nazGr, d.naz_rus AS nazRus
               FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER
           ) END,
           CASE WHEN i.prkey IS NOT NULL THEN (
               SELECT i.ng, i.vg, i.kol, i.ves, i.udl, i.dm, i.prg, i.utv, i.rod, i.spec,
                      i.negab, i.n_slujb AS nSlujb, i.naz_gr AS nazGr, i.naz_rus AS nazRus
               FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER
           ) END
    FROM inserted AS i
    FULL OUTER JOIN deleted AS d ON i.prkey = d.prkey;
END
GO

CREATE OR ALTER PROCEDURE dbo.SP122_GetHistory
    @Page INT,
    @PageSize INT,
    @RecordId INT = NULL,
    @FromUtc DATETIME2(7) = NULL,
    @UntilUtc DATETIME2(7) = NULL,
    @TotalCount BIGINT = NULL OUTPUT,
    @RecordIdPrefix VARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT @TotalCount = COUNT_BIG(*)
    FROM dbo.SP122_Audit
    WHERE (@RecordId IS NULL OR prkey = @RecordId)
      AND (@RecordIdPrefix IS NULL OR CONVERT(VARCHAR(11), prkey) LIKE @RecordIdPrefix + '%')
      AND (@FromUtc IS NULL OR changedAtUtc >= @FromUtc)
      AND (@UntilUtc IS NULL OR changedAtUtc < @UntilUtc);

    DECLARE @LastPage BIGINT = (@TotalCount + @PageSize - 1) / @PageSize;
    IF @LastPage = 0 SET @LastPage = 1;
    IF @Page > @LastPage SET @Page = CONVERT(INT, @LastPage);

    SELECT auditId, prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson
    FROM dbo.SP122_Audit
    WHERE (@RecordId IS NULL OR prkey = @RecordId)
      AND (@RecordIdPrefix IS NULL OR CONVERT(VARCHAR(11), prkey) LIKE @RecordIdPrefix + '%')
      AND (@FromUtc IS NULL OR changedAtUtc >= @FromUtc)
      AND (@UntilUtc IS NULL OR changedAtUtc < @UntilUtc)
    ORDER BY auditId DESC
    OFFSET (CONVERT(BIGINT, @Page) - 1) * @PageSize ROWS
    FETCH NEXT @PageSize ROWS ONLY;
END
GO

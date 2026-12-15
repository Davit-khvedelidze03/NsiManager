IF OBJECT_ID(N'dbo.SP122_Audit', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SP122_Audit (
        auditId      BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SP122_Audit PRIMARY KEY,
        prkey        INT NOT NULL,
        operation    VARCHAR(6) NOT NULL CONSTRAINT CK_SP122_Audit_Operation
                         CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
        changedAtUtc DATETIME2(7) NOT NULL,
        sqlLogin     NVARCHAR(128) NOT NULL,
        beforeJson   NVARCHAR(MAX) NULL,
        afterJson    NVARCHAR(MAX) NULL
    );
END
GO

IF OBJECT_ID(N'dbo.SP122_GetHistory', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_GetHistory AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_GetHistory
    @Page           INT,
    @PageSize       INT,
    @RecordId       INT = NULL,
    @FromUtc        DATETIME2(7) = NULL,
    @UntilUtc       DATETIME2(7) = NULL,
    @TotalCount     BIGINT = NULL OUTPUT,
    @RecordIdPrefix VARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Page < 1 SET @Page = 1;
    IF @PageSize < 1 SET @PageSize = 20;

    SELECT @TotalCount = COUNT_BIG(*)
    FROM dbo.SP122_Audit
    WHERE (@RecordId IS NULL OR prkey = @RecordId)
      AND (@RecordIdPrefix IS NULL OR CONVERT(VARCHAR(11), prkey) LIKE @RecordIdPrefix + '%')
      AND (@FromUtc IS NULL OR changedAtUtc >= @FromUtc)
      AND (@UntilUtc IS NULL OR changedAtUtc < @UntilUtc);

    DECLARE @LastPage BIGINT = (@TotalCount + @PageSize - 1) / @PageSize;
    IF @LastPage = 0 SET @LastPage = 1;
    IF @Page > @LastPage SET @Page = CONVERT(INT, @LastPage);

    DECLARE @From BIGINT = (CAST(@Page AS BIGINT) - 1) * @PageSize;
    DECLARE @To   BIGINT = CAST(@Page AS BIGINT) * @PageSize;

    WITH filtered AS (
        SELECT auditId, prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson,
               ROW_NUMBER() OVER (ORDER BY auditId DESC) AS rn
        FROM dbo.SP122_Audit
        WHERE (@RecordId IS NULL OR prkey = @RecordId)
          AND (@RecordIdPrefix IS NULL OR CONVERT(VARCHAR(11), prkey) LIKE @RecordIdPrefix + '%')
          AND (@FromUtc IS NULL OR changedAtUtc >= @FromUtc)
          AND (@UntilUtc IS NULL OR changedAtUtc < @UntilUtc)
    )
    SELECT auditId, prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson
    FROM filtered
    WHERE rn > @From AND rn <= @To
    ORDER BY rn;
END
GO

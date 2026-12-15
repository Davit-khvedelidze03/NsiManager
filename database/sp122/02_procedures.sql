/* =====================================================================
   SP-122 — stored procedure-ები
   გაშვება შეიძლება რამდენჯერმე (CREATE OR ALTER).

   შენახვა ამოწმებს ძველი ფორმის ვალიდაციებს.
   რიცხვითი ინტერვალების გადაკვეთა გაფრთხილებაა (SP122_CheckOverlap), არა აკრძალვა.
   GetList-ის ნომრით ძებნა ინარჩუნებს ციფრების მიხედვით ძებნას.

   შეცდომების ერთიანი წესი (API მათ HTTP კოდად გადათარგმნის):
     50001 → 400  არასწორი მონაცემი
     50002 → 409  კონფლიქტი (დუბლიკატი ან დიაპაზონების გადაფარვა)
     50004 → 404  ჩანაწერი ვერ მოიძებნა
   ===================================================================== */

IF OBJECT_ID(N'dbo.SP122_JsonText', N'FN') IS NULL
    EXEC (N'CREATE FUNCTION dbo.SP122_JsonText (@s NVARCHAR(4000)) RETURNS NVARCHAR(4000) AS BEGIN RETURN NULL END');
GO

ALTER FUNCTION dbo.SP122_JsonText (@s NVARCHAR(4000))
RETURNS NVARCHAR(4000)
AS
BEGIN
    IF @s IS NULL RETURN N'null';
    RETURN N'"' + REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@s,
               N'\', N'\\'), N'"', N'\"'), NCHAR(13), N'\r'), NCHAR(10), N'\n'), NCHAR(9), N'\t') + N'"';
END
GO

IF OBJECT_ID(N'dbo.SP122_AuditJson', N'FN') IS NULL
    EXEC (N'CREATE FUNCTION dbo.SP122_AuditJson (@prkey INT) RETURNS NVARCHAR(MAX) AS BEGIN RETURN NULL END');
GO

ALTER FUNCTION dbo.SP122_AuditJson (@prkey INT)
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @json NVARCHAR(MAX);

    SELECT @json =
          N'{"ng":'      + CAST(CAST(ng AS INT) AS NVARCHAR(12))
        + N',"vg":'      + CAST(CAST(vg AS INT) AS NVARCHAR(12))
        + N',"kol":'     + dbo.SP122_JsonText(CAST(kol AS NVARCHAR(12)))
        + N',"ves":'     + CAST(ves AS NVARCHAR(20))
        + N',"udl":'     + dbo.SP122_JsonText(CAST(CAST(udl AS BIGINT) AS NVARCHAR(20)))
        + N',"dm":'      + dbo.SP122_JsonText(CAST(CAST(dm  AS BIGINT) AS NVARCHAR(20)))
        + N',"prg":'     + dbo.SP122_JsonText(CAST(CAST(prg AS BIGINT) AS NVARCHAR(20)))
        + N',"utv":'     + dbo.SP122_JsonText(CAST(CAST(utv AS BIGINT) AS NVARCHAR(20)))
        + N',"rod":'     + dbo.SP122_JsonText(RTRIM(rod))
        + N',"spec":'    + CAST(spec    AS NVARCHAR(20))
        + N',"negab":'   + CAST(negab   AS NVARCHAR(20))
        + N',"nSlujb":'  + CAST(n_slujb AS NVARCHAR(20))
        + N',"nazGr":'   + dbo.SP122_JsonText(NULLIF(RTRIM(naz_gr),  N''))
        + N',"nazRus":'  + dbo.SP122_JsonText(NULLIF(RTRIM(naz_rus), N''))
        + N'}'
    FROM dbo.sp122
    WHERE prkey = @prkey;

    RETURN @json;
END
GO

/* ---------------------------------------------------------------------
   სია: ძებნა ნებისმიერი პარამეტრით + გვერდებად დაყოფა.
   8-ნიშნა ნომრით ძებნისას პოულობს იმ ჩანაწერს, რომელსაც ეს ვაგონი ეკუთვნის.
   @PageSize = 0 → ყველა ჩანაწერი (Excel-ში ექსპორტისთვის).
   TotalCount — ფილტრის შემდეგ ჩანაწერების საერთო რაოდენობა.
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.SP122_GetList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_GetList AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_GetList
    @Search   NVARCHAR(100) = NULL,
    @SearchGr NVARCHAR(100) = NULL,
    @Page     INT = 1,
    @PageSize INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    SET @Search   = NULLIF(LTRIM(RTRIM(@Search)), N'');
    SET @SearchGr = ISNULL(NULLIF(LTRIM(RTRIM(@SearchGr)), N''), @Search);

    DECLARE @Like   NVARCHAR(102) = N'%' + @Search   + N'%';
    DECLARE @LikeGr NVARCHAR(102) = N'%' + @SearchGr + N'%';
    DECLARE @Number CHAR(8) = CASE
        WHEN LEN(@Search) = 8 AND @Search NOT LIKE N'%[^0-9]%' COLLATE Latin1_General_BIN THEN @Search
    END;

    IF @Page < 1 SET @Page = 1;
    IF @PageSize <= 0
    BEGIN
        SET @Page = 1;
        SET @PageSize = 2147483647;
    END

    DECLARE @From BIGINT = (CAST(@Page AS BIGINT) - 1) * @PageSize;
    DECLARE @To   BIGINT = CAST(@Page AS BIGINT) * @PageSize;

    WITH filtered AS (
        SELECT  s.prkey, s.ng, s.vg, s.kol, s.ves, s.udl, s.dm, s.prg, s.utv,
                s.rod, s.spec, s.negab, s.n_slujb, s.naz_gr, s.naz_rus,
                ROW_NUMBER() OVER (ORDER BY s.ng, s.vg, s.prkey) AS rn,
                COUNT(*) OVER () AS TotalCount
        FROM    dbo.sp122 AS s
        WHERE   @Search IS NULL
             OR (    @Number IS NOT NULL
                 AND LEFT(@Number, 3)         BETWEEN s.ng3 AND s.vg3
                 AND SUBSTRING(@Number, 4, 1) BETWEEN s.ng4 AND s.vg4
                 AND SUBSTRING(@Number, 5, 1) BETWEEN s.ng5 AND s.vg5
                 AND SUBSTRING(@Number, 6, 1) BETWEEN s.ng6 AND s.vg6
                 AND SUBSTRING(@Number, 7, 1) BETWEEN s.ng7 AND s.vg7)
             OR s.ng LIKE @Like OR s.vg LIKE @Like OR s.rod LIKE @Like
             OR CAST(s.kol     AS NVARCHAR(12)) LIKE @Like
             OR CAST(s.ves     AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.udl     AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.dm      AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.prg     AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.utv     AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.spec    AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.negab   AS NVARCHAR(20)) LIKE @Like
             OR CAST(s.n_slujb AS NVARCHAR(20)) LIKE @Like
             OR s.naz_rus LIKE @Like
             OR s.naz_gr  LIKE @LikeGr
    )
    SELECT  prkey,
            CAST(ng AS INT)                          AS ng,
            CAST(vg AS INT)                          AS vg,
            CAST(kol AS VARCHAR(12))                 AS kol,
            ves,
            CAST(CAST(udl AS BIGINT) AS VARCHAR(20)) AS udl,
            CAST(CAST(dm  AS BIGINT) AS VARCHAR(20)) AS dm,
            CAST(CAST(prg AS BIGINT) AS VARCHAR(20)) AS prg,
            CAST(CAST(utv AS BIGINT) AS VARCHAR(20)) AS utv,
            RTRIM(rod)                               AS rod,
            spec, negab, n_slujb,
            NULLIF(RTRIM(naz_gr),  '')               AS naz_gr,
            NULLIF(RTRIM(naz_rus), '')               AS naz_rus,
            TotalCount
    FROM    filtered
    WHERE   rn > @From AND rn <= @To
    ORDER BY rn;
END
GO

/* ---------------------------------------------------------------------
   ერთი ჩანაწერი
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.SP122_GetById', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_GetById AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_GetById
    @prkey INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT  prkey,
            CAST(ng AS INT)                          AS ng,
            CAST(vg AS INT)                          AS vg,
            CAST(kol AS VARCHAR(12))                 AS kol,
            ves,
            CAST(CAST(udl AS BIGINT) AS VARCHAR(20)) AS udl,
            CAST(CAST(dm  AS BIGINT) AS VARCHAR(20)) AS dm,
            CAST(CAST(prg AS BIGINT) AS VARCHAR(20)) AS prg,
            CAST(CAST(utv AS BIGINT) AS VARCHAR(20)) AS utv,
            RTRIM(rod)                               AS rod,
            spec, negab, n_slujb,
            NULLIF(RTRIM(naz_gr),  '')               AS naz_gr,
            NULLIF(RTRIM(naz_rus), '')               AS naz_rus
    FROM    dbo.sp122
    WHERE   prkey = @prkey;
END
GO

-- რიცხვითი ინტერვალები, საზღვრების ჩათვლით; საკუთარი ჩანაწერი გამოირიცხება.
IF OBJECT_ID(N'dbo.SP122_CheckOverlap', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_CheckOverlap AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_CheckOverlap
    @ng    INT,
    @vg    INT,
    @prkey INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ngText CHAR(8) = RIGHT('00000000' + CAST(@ng AS VARCHAR(10)), 8);
    DECLARE @vgText CHAR(8) = RIGHT('00000000' + CAST(@vg AS VARCHAR(10)), 8);

    SELECT CAST(CASE WHEN EXISTS (
        SELECT 1 FROM dbo.sp122
        WHERE (@prkey IS NULL OR prkey <> @prkey)
          AND ng <= @vgText AND vg >= @ngText
    ) THEN 1 ELSE 0 END AS BIT);
END
GO

IF OBJECT_ID(N'dbo.SP122_Validate', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_Validate AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_Validate
    @ng      INT,
    @vg      INT,
    @kol     NVARCHAR(50),
    @ves     DECIMAL(18,4),
    @udl     NVARCHAR(50),
    @dm      NVARCHAR(50),
    @prg     NVARCHAR(50),
    @utv     NVARCHAR(50),
    @rod     NVARCHAR(50),
    @spec    DECIMAL(18,4),
    @negab   DECIMAL(18,4),
    @n_slujb DECIMAL(18,4)
AS
BEGIN
    SET NOCOUNT ON;

    IF @ng IS NULL OR @vg IS NULL
    BEGIN
        RAISERROR (N'ვაგონის ნომრის ქვედა და ზედა ზღვარი სავალდებულოა', 16, 1);
        RETURN 1;
    END

    IF @ng NOT BETWEEN 10000000 AND 99999999 OR @vg NOT BETWEEN 10000000 AND 99999999
    BEGIN
        RAISERROR (N'ვაგონის ნომერი უნდა იყოს 8-ნიშნა', 16, 1);
        RETURN 1;
    END

    IF @ng >= @vg
    BEGIN
        RAISERROR (N'ზედა ზღვარი უნდა აღემატებოდეს ქვედას', 16, 1);
        RETURN 1;
    END

    IF @ng % 10 <> 0 OR @vg % 10 <> 9
    BEGIN
        RAISERROR (N'ქვედა ზღვარი უნდა მთავრდებოდეს 0-ით, ზედა — 9-ით', 16, 1);
        RETURN 1;
    END

    IF @ves IS NULL OR @ves = 0
    BEGIN
        RAISERROR (N'შეიყვანეთ ნულისგან განსხვავებული წონა', 16, 1);
        RETURN 1;
    END

    IF @ves < 0 OR @ves >= 10000 OR @ves <> ROUND(@ves, 0)
    BEGIN
        RAISERROR (N'წონა უნდა იყოს დადებითი მთელი რიცხვი, მაქსიმუმ 4 ციფრი', 16, 1);
        RETURN 1;
    END

    DECLARE @fields TABLE (name NVARCHAR(20), value NVARCHAR(50), max_digits INT, required BIT);
    INSERT @fields VALUES
        (N'kol', LTRIM(RTRIM(ISNULL(@kol, N''))), 2, 1),
        (N'udl', LTRIM(RTRIM(ISNULL(@udl, N''))), 3, 1),
        (N'dm',  LTRIM(RTRIM(ISNULL(@dm,  N''))), 5, 1),
        (N'rod', LTRIM(RTRIM(ISNULL(@rod, N''))), 2, 1),
        (N'utv', LTRIM(RTRIM(ISNULL(@utv, N''))), 4, 1),
        (N'prg', LTRIM(RTRIM(ISNULL(@prg, N''))), 4, 0);

    IF EXISTS (
        SELECT 1 FROM @fields
        WHERE (value = N'' AND required = 1)
           OR LEN(value) > 18
           OR value LIKE N'%[^0-9]%' COLLATE Latin1_General_BIN
    )
    BEGIN
        RAISERROR (N'რაოდენობა, სიგრძეები, ტვირთამწეობა, ტიპი და სახეობა უნდა იყოს დადებითი მთელი რიცხვები', 16, 1);
        RETURN 1;
    END

    IF EXISTS (
        SELECT 1 FROM @fields
        WHERE value <> N'' AND LEN(CAST(CAST(value AS BIGINT) AS NVARCHAR(20))) > max_digits
    )
    BEGIN
        RAISERROR (N'რაოდენობის, სიგრძის, ტვირთამწეობის, ტიპის ან სახეობის მნიშვნელობაში მეტისმეტად ბევრი ციფრია', 16, 1);
        RETURN 1;
    END

    IF EXISTS (
        SELECT 1 FROM @fields
        WHERE required = 1 AND CAST(value AS BIGINT) = 0
    )
    BEGIN
        RAISERROR (N'რაოდენობა, სიგრძეები, ტიპი და სახეობა უნდა იყოს ნულისგან განსხვავებული', 16, 1);
        RETURN 1;
    END

    IF EXISTS (
        SELECT 1 FROM (
            SELECT @spec AS value, 999 AS maximum UNION ALL
            SELECT @negab, 99 UNION ALL
            SELECT @n_slujb, 9999
        ) AS f
        WHERE value < 0 OR value > maximum OR value <> ROUND(value, 0, 1)
    )
    BEGIN
        RAISERROR (N'სპეციალიზაცია, არაგაბარიტულობა და მომსახურების ვადა უნდა იყოს დასაშვებ დიაპაზონში', 16, 1);
        RETURN 1;
    END

    DECLARE @length INT = CASE WHEN @ng BETWEEN 39000000 AND 39999999 OR @ng BETWEEN 50000000 AND 59999999 THEN 4 ELSE 3 END;
    IF LEN(CAST(CAST(LTRIM(RTRIM(@utv)) AS BIGINT) AS VARCHAR(20))) <> @length
    BEGIN
        RAISERROR (N'ტიპის კოდის სიგრძე არ შეესაბამება ვაგონის ნომერს', 16, 1);
        RETURN 1;
    END

    RETURN 0;
END
GO

/* ---------------------------------------------------------------------
   დამატება — აბრუნებს ახალ ჩანაწერს
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.SP122_Insert', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_Insert AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_Insert
    @ng      INT,
    @vg      INT,
    @kol     NVARCHAR(50)  = NULL,
    @ves     DECIMAL(18,4) = NULL,
    @udl     NVARCHAR(50)  = NULL,
    @dm      NVARCHAR(50)  = NULL,
    @prg     NVARCHAR(50)  = NULL,
    @utv     NVARCHAR(50)  = NULL,
    @rod     NVARCHAR(50)  = NULL,
    @spec    DECIMAL(18,4) = NULL,
    @negab   DECIMAL(18,4) = NULL,
    @n_slujb DECIMAL(18,4) = NULL,
    @naz_gr  NVARCHAR(MAX) = NULL,
    @naz_rus NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @rc INT;
    EXEC @rc = dbo.SP122_Validate @ng, @vg, @kol, @ves, @udl, @dm, @prg, @utv, @rod, @spec, @negab, @n_slujb;
    IF @rc <> 0 RETURN;

    DECLARE @ngText CHAR(8) = CAST(@ng AS CHAR(8)),
            @vgText CHAR(8) = CAST(@vg AS CHAR(8)),
            @rodInt INT     = CAST(LTRIM(RTRIM(@rod)) AS INT),
            @prkey  INT;

    BEGIN TRANSACTION;

        SELECT @prkey = ISNULL(MAX(prkey), 0) + 1 FROM dbo.sp122 WITH (UPDLOCK, HOLDLOCK);

        INSERT INTO dbo.sp122
               (prkey, ng, vg, ng3, vg3, ng4, vg4, ng5, vg5, ng6, vg6, ng7, vg7,
                kol, uch_rod, ves, udl, dm, prg, utv, rod, spec,
                naz_rus, naz_gr, negab, n_slujb, nomp, nomd, nomk, nomkrp)
        VALUES (@prkey, @ngText, @vgText,
                LEFT(@ngText, 3),         LEFT(@vgText, 3),
                SUBSTRING(@ngText, 4, 1), SUBSTRING(@vgText, 4, 1),
                SUBSTRING(@ngText, 5, 1), SUBSTRING(@vgText, 5, 1),
                SUBSTRING(@ngText, 6, 1), SUBSTRING(@vgText, 6, 1),
                SUBSTRING(@ngText, 7, 1), SUBSTRING(@vgText, 7, 1),
                CAST(LTRIM(RTRIM(@kol)) AS INT),
                REPLACE(STR(CASE WHEN @rodInt > 10 THEN (@rodInt / 10) * 10 ELSE @rodInt END, 2), ' ', '0'),
                @ves,
                CAST(LTRIM(RTRIM(@udl)) AS BIGINT),
                CAST(LTRIM(RTRIM(@dm))  AS BIGINT),
                ISNULL(CAST(NULLIF(LTRIM(RTRIM(@prg)), N'') AS BIGINT), 0),
                CAST(LTRIM(RTRIM(@utv)) AS BIGINT),
                REPLACE(STR(@rodInt, 2), ' ', '0'),
                ISNULL(@spec, 0),
                ISNULL(LEFT(LTRIM(RTRIM(@naz_rus)), 70), N''),
                ISNULL(LEFT(LTRIM(RTRIM(@naz_gr)),  70), N''),
                ISNULL(@negab, 0), ISNULL(@n_slujb, 0),
                0, 0, 0, 0);

        INSERT dbo.SP122_Audit (prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson)
        VALUES (@prkey, 'INSERT', SYSUTCDATETIME(), ORIGINAL_LOGIN(), NULL, dbo.SP122_AuditJson(@prkey));

    COMMIT TRANSACTION;

    EXEC dbo.SP122_GetById @prkey = @prkey;
END
GO

/* ---------------------------------------------------------------------
   რედაქტირება — აბრუნებს განახლებულ ჩანაწერს
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.SP122_Update', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_Update AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_Update
    @prkey   INT,
    @ng      INT,
    @vg      INT,
    @kol     NVARCHAR(50)  = NULL,
    @ves     DECIMAL(18,4) = NULL,
    @udl     NVARCHAR(50)  = NULL,
    @dm      NVARCHAR(50)  = NULL,
    @prg     NVARCHAR(50)  = NULL,
    @utv     NVARCHAR(50)  = NULL,
    @rod     NVARCHAR(50)  = NULL,
    @spec    DECIMAL(18,4) = NULL,
    @negab   DECIMAL(18,4) = NULL,
    @n_slujb DECIMAL(18,4) = NULL,
    @naz_gr  NVARCHAR(MAX) = NULL,
    @naz_rus NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @rc INT;
    EXEC @rc = dbo.SP122_Validate @ng, @vg, @kol, @ves, @udl, @dm, @prg, @utv, @rod, @spec, @negab, @n_slujb;
    IF @rc <> 0 RETURN;

    DECLARE @ngText CHAR(8) = CAST(@ng AS CHAR(8)),
            @vgText CHAR(8) = CAST(@vg AS CHAR(8)),
            @rodInt INT     = CAST(LTRIM(RTRIM(@rod)) AS INT),
            @before NVARCHAR(MAX);

    BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.sp122 WITH (UPDLOCK, HOLDLOCK) WHERE prkey = @prkey)
        BEGIN
            ROLLBACK TRANSACTION;
            RAISERROR (N'ჩანაწერი ვერ მოიძებნა', 16, 4);
            RETURN;
        END

        SET @before = dbo.SP122_AuditJson(@prkey);

        UPDATE dbo.sp122
        SET    ng      = @ngText,
               vg      = @vgText,
               ng3     = LEFT(@ngText, 3),         vg3 = LEFT(@vgText, 3),
               ng4     = SUBSTRING(@ngText, 4, 1), vg4 = SUBSTRING(@vgText, 4, 1),
               ng5     = SUBSTRING(@ngText, 5, 1), vg5 = SUBSTRING(@vgText, 5, 1),
               ng6     = SUBSTRING(@ngText, 6, 1), vg6 = SUBSTRING(@vgText, 6, 1),
               ng7     = SUBSTRING(@ngText, 7, 1), vg7 = SUBSTRING(@vgText, 7, 1),
               kol     = CAST(LTRIM(RTRIM(@kol)) AS INT),
               uch_rod = REPLACE(STR(CASE WHEN @rodInt > 10 THEN (@rodInt / 10) * 10 ELSE @rodInt END, 2), ' ', '0'),
               ves     = @ves,
               udl     = CAST(LTRIM(RTRIM(@udl)) AS BIGINT),
               dm      = CAST(LTRIM(RTRIM(@dm))  AS BIGINT),
               prg     = ISNULL(CAST(NULLIF(LTRIM(RTRIM(@prg)), N'') AS BIGINT), 0),
               utv     = CAST(LTRIM(RTRIM(@utv)) AS BIGINT),
               rod     = REPLACE(STR(@rodInt, 2), ' ', '0'),
               spec    = ISNULL(@spec, 0),
               negab   = ISNULL(@negab, 0),
               n_slujb = ISNULL(@n_slujb, 0),
               naz_rus = ISNULL(LEFT(LTRIM(RTRIM(@naz_rus)), 70), N''),
               naz_gr  = ISNULL(LEFT(LTRIM(RTRIM(@naz_gr)),  70), N'')
        WHERE  prkey = @prkey;

        INSERT dbo.SP122_Audit (prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson)
        VALUES (@prkey, 'UPDATE', SYSUTCDATETIME(), ORIGINAL_LOGIN(), @before, dbo.SP122_AuditJson(@prkey));

    COMMIT TRANSACTION;

    EXEC dbo.SP122_GetById @prkey = @prkey;
END
GO

/* ---------------------------------------------------------------------
   წაშლა
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.SP122_Delete', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.SP122_Delete AS RETURN 0');
GO

ALTER PROCEDURE dbo.SP122_Delete
    @prkey INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @before NVARCHAR(MAX);

    BEGIN TRANSACTION;

        SELECT @before = dbo.SP122_AuditJson(prkey)
        FROM   dbo.sp122 WITH (UPDLOCK, HOLDLOCK)
        WHERE  prkey = @prkey;

        IF @before IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            RAISERROR (N'ჩანაწერი ვერ მოიძებნა', 16, 4);
            RETURN;
        END

        DELETE FROM dbo.sp122 WHERE prkey = @prkey;

        INSERT dbo.SP122_Audit (prkey, operation, changedAtUtc, sqlLogin, beforeJson, afterJson)
        VALUES (@prkey, 'DELETE', SYSUTCDATETIME(), ORIGINAL_LOGIN(), @before, NULL);

    COMMIT TRANSACTION;
END
GO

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
USE NSI;
GO

/* ---------------------------------------------------------------------
   სია: ძებნა ნებისმიერი პარამეტრით + გვერდებად დაყოფა.
   8-ნიშნა ნომრით ძებნისას პოულობს იმ ჩანაწერს, რომელსაც ეს ვაგონი ეკუთვნის.
   @PageSize = 0 → ყველა ჩანაწერი (Excel-ში ექსპორტისთვის).
   TotalCount — ფილტრის შემდეგ ჩანაწერების საერთო რაოდენობა.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.SP122_GetList
    @Search   NVARCHAR(100) = NULL,
    @Page     INT = 1,
    @PageSize INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    DECLARE @Number INT = TRY_CAST(@Search AS INT);
    DECLARE @Like NVARCHAR(102) = N'%' + @Search + N'%';

    IF @Page < 1 SET @Page = 1;
    IF @PageSize <= 0
    BEGIN
        SET @Page = 1;
        SET @PageSize = 2147483647;
    END

    SELECT  s.prkey, s.ng, s.vg, s.kol, s.ves, s.udl, s.dm, s.prg, s.utv,
            s.rod, s.spec, s.negab, s.n_slujb, s.naz_gr, s.naz_rus,
            COUNT(*) OVER () AS TotalCount
    FROM    dbo.[SP-122] AS s
    WHERE   @Search IS NULL
         OR (    @Number BETWEEN 10000000 AND 99999999
             AND @Number / 100000     BETWEEN s.ng / 100000     AND s.vg / 100000
             AND @Number / 10000 % 10 BETWEEN s.ng / 10000 % 10 AND s.vg / 10000 % 10
             AND @Number / 1000 % 10  BETWEEN s.ng / 1000 % 10  AND s.vg / 1000 % 10
             AND @Number / 100 % 10   BETWEEN s.ng / 100 % 10   AND s.vg / 100 % 10
             AND @Number / 10 % 10    BETWEEN s.ng / 10 % 10    AND s.vg / 10 % 10)
         OR CAST(s.ng AS NVARCHAR(20)) LIKE @Like
         OR CAST(s.vg AS NVARCHAR(20)) LIKE @Like
         OR s.kol LIKE @Like OR s.udl LIKE @Like OR s.dm  LIKE @Like
         OR s.prg LIKE @Like OR s.utv LIKE @Like OR s.rod LIKE @Like
         OR CAST(s.ves     AS NVARCHAR(30)) LIKE @Like
         OR CAST(s.spec    AS NVARCHAR(30)) LIKE @Like
         OR CAST(s.negab   AS NVARCHAR(30)) LIKE @Like
         OR CAST(s.n_slujb AS NVARCHAR(30)) LIKE @Like
         OR s.naz_gr LIKE @Like OR s.naz_rus LIKE @Like
    ORDER BY s.ng, s.vg
    OFFSET (@Page - 1) * @PageSize ROWS
    FETCH NEXT @PageSize ROWS ONLY;
END
GO

/* ---------------------------------------------------------------------
   ერთი ჩანაწერი
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.SP122_GetById
    @prkey INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT  prkey, ng, vg, kol, ves, udl, dm, prg, utv,
            rod, spec, negab, n_slujb, naz_gr, naz_rus
    FROM    dbo.[SP-122]
    WHERE   prkey = @prkey;
END
GO

/* ---------------------------------------------------------------------
   დიაპაზონის შემოწმება (Insert-ი და Update-ი ორივე იყენებს)
   @prkey — Update-ისას თავად ჩანაწერი შემოწმებიდან გამოირიცხება.
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.SP122_ValidateRange
    @prkey INT = NULL,
    @ng    INT,
    @vg    INT
AS
BEGIN
    SET NOCOUNT ON;

    IF @ng IS NULL OR @vg IS NULL
    BEGIN
        THROW 50001, N'ვაგონის ნომრის ქვედა და ზედა ზღვარი სავალდებულოა', 1;
    END

    IF @ng NOT BETWEEN 10000000 AND 99999999 OR @vg NOT BETWEEN 10000000 AND 99999999
    BEGIN
        THROW 50001, N'ვაგონის ნომერი უნდა იყოს 8-ნიშნა', 1;
    END

    IF @ng >= @vg
    BEGIN
        THROW 50001, N'ზედა ზღვარი უნდა აღემატებოდეს ქვედას', 1;
    END

    IF @ng % 10 <> 0 OR @vg % 10 <> 9
        THROW 50001, N'ქვედა ზღვარი უნდა მთავრდებოდეს 0-ით, ზედა — 9-ით', 1;
END
GO

-- რიცხვითი ინტერვალები, საზღვრების ჩათვლით; საკუთარი ჩანაწერი გამოირიცხება.
CREATE OR ALTER PROCEDURE dbo.SP122_CheckOverlap
    @ng INT,
    @vg INT,
    @prkey INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CAST(CASE WHEN EXISTS (
        SELECT 1 FROM dbo.[SP-122]
        WHERE (@prkey IS NULL OR prkey <> @prkey)
          AND ng <= @vg AND vg >= @ng
    ) THEN 1 ELSE 0 END AS BIT);
END
GO

CREATE OR ALTER PROCEDURE dbo.SP122_ValidateValues
    @ng INT,
    @kol NVARCHAR(MAX),
    @ves DECIMAL(38,18),
    @udl NVARCHAR(MAX),
    @dm NVARCHAR(MAX),
    @rod NVARCHAR(MAX),
    @utv NVARCHAR(MAX),
    @prg NVARCHAR(MAX) = NULL,
    @spec DECIMAL(38,18) = NULL,
    @negab DECIMAL(38,18) = NULL,
    @n_slujb DECIMAL(38,18) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @ves IS NULL OR @ves = 0
        THROW 50001, N'შეიყვანეთ ნულისგან განსხვავებული წონა', 1;

    IF ABS(@ves) >= 10000 OR @ves <> ROUND(@ves, 2, 1)
        THROW 50001, N'წონა: მაქსიმუმ 4 ციფრი მთელ ნაწილში და 2 ათწილადი', 1;

    -- ტექსტურ სვეტებშიც მხოლოდ არანულოვანი რიცხვები მიიღება; დადებითობა არ მოითხოვება.
    IF EXISTS (
        SELECT 1 FROM (VALUES (@kol), (@udl), (@dm), (@rod), (@utv)) AS fields(value)
        WHERE value IS NULL OR DATALENGTH(value) > 20
           OR value COLLATE Latin1_General_100_BIN2 NOT LIKE N'[0-9]%'
              AND value COLLATE Latin1_General_100_BIN2 NOT LIKE N'-[0-9]%'
           OR value COLLATE Latin1_General_100_BIN2 NOT LIKE N'%[0-9]'
           OR value LIKE N'%[^0-9.,-]%' COLLATE Latin1_General_100_BIN2
           OR TRY_CONVERT(DECIMAL(28,10), REPLACE(value, N',', N'.')) IS NULL
           OR TRY_CONVERT(DECIMAL(28,10), REPLACE(value, N',', N'.')) = 0
    )
        THROW 50001, N'რაოდენობა, წონა, სიგრძეები, სახეობა და ტიპი უნდა იყოს არანულოვანი რიცხვები', 1;

    IF EXISTS (
        SELECT 1
        FROM (VALUES (@kol, 2), (@udl, 3), (@dm, 5), (@rod, 2)) AS fields(value, max_digits)
        CROSS APPLY (VALUES (REPLACE(REPLACE(value, N'-', N''), N',', N'.'))) AS normalized(digits)
        WHERE CHARINDEX(N'.', digits + N'.') - 1 > max_digits
    )
        THROW 50001, N'რაოდენობის, სიგრძის ან სახეობის მთელ ნაწილში მეტისმეტად ბევრი ციფრია', 1;

    IF DATALENGTH(@prg) > 8 OR @prg COLLATE Latin1_General_100_BIN2 LIKE N'%[^0-9]%'
        THROW 50001, N'ტვირთამწეობის ზღვარი: მაქსიმუმ 4 ციფრი', 1;

    IF EXISTS (
        SELECT 1 FROM (VALUES (@spec, 999), (@negab, 99), (@n_slujb, 9999)) AS fields(value, maximum)
        WHERE value < 0 OR value > maximum OR value <> ROUND(value, 0, 1)
    )
        THROW 50001, N'სპეციალიზაცია, არაგაბარიტულობა და მომსახურების ვადა უნდა იყოს დასაშვებ დიაპაზონში', 1;

    DECLARE @length INT = CASE WHEN @ng BETWEEN 39000000 AND 39999999 OR @ng BETWEEN 50000000 AND 59999999 THEN 4 ELSE 3 END;
    DECLARE @code DECIMAL(28,10) = TRY_CONVERT(DECIMAL(28,10), REPLACE(@utv, N',', N'.'));
    IF LEN(CONVERT(VARCHAR(40), CONVERT(DECIMAL(28,0), ROUND(@code, 0)))) <> @length
        THROW 50001, N'ტიპის კოდის სიგრძე არ შეესაბამება ვაგონის ნომერს', 1;
END
GO

/* ---------------------------------------------------------------------
   დამატება — აბრუნებს ახალ ჩანაწერს
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.SP122_Insert
    @ng      INT,
    @vg      INT,
    @kol     NVARCHAR(MAX)  = NULL,
    @ves     DECIMAL(38,18) = NULL,
    @udl     NVARCHAR(MAX)  = NULL,
    @dm      NVARCHAR(MAX)  = NULL,
    @prg     NVARCHAR(MAX)  = NULL,
    @utv     NVARCHAR(MAX)  = NULL,
    @rod     NVARCHAR(MAX)  = NULL,
    @spec    DECIMAL(38,18) = NULL,
    @negab   DECIMAL(38,18) = NULL,
    @n_slujb DECIMAL(38,18) = NULL,
    @naz_gr  NVARCHAR(MAX) = NULL,
    @naz_rus NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @prkey INT;

    BEGIN TRANSACTION;

        EXEC dbo.SP122_ValidateRange @prkey = NULL, @ng = @ng, @vg = @vg;
        EXEC dbo.SP122_ValidateValues @ng, @kol, @ves, @udl, @dm, @rod, @utv, @prg, @spec, @negab, @n_slujb;

        INSERT INTO dbo.[SP-122]
               (ng, vg, kol, ves, udl, dm, prg, utv, rod, spec, negab, n_slujb, naz_gr, naz_rus)
        VALUES (@ng, @vg,
                NULLIF(LTRIM(RTRIM(@kol)), N''),
                @ves,
                NULLIF(LTRIM(RTRIM(@udl)), N''),
                NULLIF(LTRIM(RTRIM(@dm)),  N''),
                NULLIF(LTRIM(RTRIM(@prg)), N''),
                NULLIF(LTRIM(RTRIM(@utv)), N''),
                NULLIF(LTRIM(RTRIM(@rod)), N''),
                @spec, @negab, @n_slujb,
                NULLIF(LTRIM(RTRIM(LEFT(LTRIM(RTRIM(@naz_gr)) COLLATE Latin1_General_100_CI_AS_SC, 70))), N''),
                NULLIF(LTRIM(RTRIM(LEFT(LTRIM(RTRIM(@naz_rus)) COLLATE Latin1_General_100_CI_AS_SC, 70))), N''));

        SET @prkey = SCOPE_IDENTITY();

    COMMIT TRANSACTION;

    EXEC dbo.SP122_GetById @prkey = @prkey;
END
GO

/* ---------------------------------------------------------------------
   რედაქტირება — აბრუნებს განახლებულ ჩანაწერს
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.SP122_Update
    @prkey   INT,
    @ng      INT,
    @vg      INT,
    @kol     NVARCHAR(MAX)  = NULL,
    @ves     DECIMAL(38,18) = NULL,
    @udl     NVARCHAR(MAX)  = NULL,
    @dm      NVARCHAR(MAX)  = NULL,
    @prg     NVARCHAR(MAX)  = NULL,
    @utv     NVARCHAR(MAX)  = NULL,
    @rod     NVARCHAR(MAX)  = NULL,
    @spec    DECIMAL(38,18) = NULL,
    @negab   DECIMAL(38,18) = NULL,
    @n_slujb DECIMAL(38,18) = NULL,
    @naz_gr  NVARCHAR(MAX) = NULL,
    @naz_rus NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.[SP-122] WITH (UPDLOCK) WHERE prkey = @prkey)
        BEGIN
            THROW 50004, N'ჩანაწერი ვერ მოიძებნა', 1;
        END

        EXEC dbo.SP122_ValidateRange @prkey = @prkey, @ng = @ng, @vg = @vg;
        EXEC dbo.SP122_ValidateValues @ng, @kol, @ves, @udl, @dm, @rod, @utv, @prg, @spec, @negab, @n_slujb;

        UPDATE dbo.[SP-122]
        SET    ng      = @ng,
               vg      = @vg,
               kol     = NULLIF(LTRIM(RTRIM(@kol)), N''),
               ves     = @ves,
               udl     = NULLIF(LTRIM(RTRIM(@udl)), N''),
               dm      = NULLIF(LTRIM(RTRIM(@dm)),  N''),
               prg     = NULLIF(LTRIM(RTRIM(@prg)), N''),
               utv     = NULLIF(LTRIM(RTRIM(@utv)), N''),
               rod     = NULLIF(LTRIM(RTRIM(@rod)), N''),
               spec    = @spec,
               negab   = @negab,
               n_slujb = @n_slujb,
               naz_gr  = NULLIF(LTRIM(RTRIM(LEFT(LTRIM(RTRIM(@naz_gr)) COLLATE Latin1_General_100_CI_AS_SC, 70))), N''),
               naz_rus = NULLIF(LTRIM(RTRIM(LEFT(LTRIM(RTRIM(@naz_rus)) COLLATE Latin1_General_100_CI_AS_SC, 70))), N'')
        WHERE  prkey = @prkey;

    COMMIT TRANSACTION;

    EXEC dbo.SP122_GetById @prkey = @prkey;
END
GO

/* ---------------------------------------------------------------------
   წაშლა
   --------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.SP122_Delete
    @prkey INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM dbo.[SP-122] WHERE prkey = @prkey;

    IF @@ROWCOUNT = 0
    BEGIN
        THROW 50004, N'ჩანაწერი ვერ მოიძებნა', 1;
    END
END
GO

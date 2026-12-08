using System.ComponentModel.DataAnnotations;
using System.Globalization;
using System.Text.RegularExpressions;
using System.Text;

namespace NsiManager.Api.Dtos;

public class Sp122Request : IValidatableObject
{
    [Required(ErrorMessage = "ვაგონის ნომრის ქვედა ზღვარი სავალდებულოა")]
    [Range(10000000, 99999999, ErrorMessage = "ვაგონის ნომერი უნდა იყოს 8-ნიშნა")]
    public int? Ng { get; set; }

    [Required(ErrorMessage = "ვაგონის ნომრის ზედა ზღვარი სავალდებულოა")]
    [Range(10000000, 99999999, ErrorMessage = "ვაგონის ნომერი უნდა იყოს 8-ნიშნა")]
    public int? Vg { get; set; }

    [StringLength(10, ErrorMessage = "{0}: მაქსიმუმ {1} სიმბოლო")] public string? Kol { get; set; }
    public decimal? Ves { get; set; }
    [StringLength(10, ErrorMessage = "{0}: მაქსიმუმ {1} სიმბოლო")] public string? Udl { get; set; }
    [StringLength(10, ErrorMessage = "{0}: მაქსიმუმ {1} სიმბოლო")] public string? Dm { get; set; }
    [StringLength(10, ErrorMessage = "{0}: მაქსიმუმ {1} სიმბოლო")] public string? Prg { get; set; }
    [StringLength(10, ErrorMessage = "{0}: მაქსიმუმ {1} სიმბოლო")] public string? Utv { get; set; }
    [StringLength(10, ErrorMessage = "{0}: მაქსიმუმ {1} სიმბოლო")] public string? Rod { get; set; }
    public decimal? Spec { get; set; }
    public decimal? Negab { get; set; }
    public decimal? NSlujb { get; set; }
    private string? nazGr;
    public string? NazGr { get => TrimName(nazGr); set => nazGr = value; }
    private string? nazRus;
    public string? NazRus { get => TrimName(nazRus); set => nazRus = value; }
    private static string? TrimName(string? value)
    {
        var trimmed = value?.Trim();
        return trimmed is null ? null : string.Concat(trimmed.EnumerateRunes().Take(70).Select(rune => rune.ToString())).Trim();
    }

    private static bool IsDescriptionValid(string? value, string alphabet)
    {
        foreach (var rune in (value?.Trim() ?? "").EnumerateRunes())
        {
            if (Regex.IsMatch(rune.ToString(), alphabet) || rune.Value is >= '0' and <= '9')
                continue;
            if (Rune.GetUnicodeCategory(rune) is UnicodeCategory.SpaceSeparator or
                UnicodeCategory.ConnectorPunctuation or UnicodeCategory.DashPunctuation or
                UnicodeCategory.OpenPunctuation or UnicodeCategory.ClosePunctuation or
                UnicodeCategory.InitialQuotePunctuation or UnicodeCategory.FinalQuotePunctuation or
                UnicodeCategory.OtherPunctuation)
                continue;
            return false;
        }
        return true;
    }

    private static bool TryNumber(string? value, out decimal number)
    {
        number = 0;
        return value is not null && Regex.IsMatch(value, @"\A-?[0-9]+([.,][0-9]+)?\z")
            && decimal.TryParse(value.Replace(',', '.'), NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint,
                CultureInfo.InvariantCulture, out number);
    }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (!IsDescriptionValid(nazGr, @"[\u10d0-\u10fa\u10fd-\u10ff\u1c90-\u1cba\u1cbd-\u1cbf]"))
            yield return new ValidationResult("გამოიყენეთ მხოლოდ ქართული ასოები", [nameof(NazGr)]);
        if (!IsDescriptionValid(nazRus, "[А-Яа-яЁё]"))
            yield return new ValidationResult("გამოიყენეთ მხოლოდ რუსული ასოები", [nameof(NazRus)]);

        if (Ng.HasValue && Ng.Value % 10 != 0)
            yield return new ValidationResult("ქვედა ზღვარი უნდა მთავრდებოდეს 0-ით", [nameof(Ng)]);
        if (Vg.HasValue && Vg.Value % 10 != 9)
            yield return new ValidationResult("ზედა ზღვარი უნდა მთავრდებოდეს 9-ით", [nameof(Vg)]);
        if (Ng.HasValue && Vg.HasValue && Ng >= Vg)
            yield return new ValidationResult("ზედა ზღვარი უნდა აღემატებოდეს ქვედას", [nameof(Vg)]);

        foreach (var (name, value, maxDigits) in new[]
        {
            (nameof(Kol), Kol, 2),
            (nameof(Udl), Udl, 3),
            (nameof(Dm), Dm, 5),
            (nameof(Rod), Rod, 2)
        })
        {
            if (!TryNumber(value, out var number) || number == 0)
                yield return new ValidationResult("შეიყვანეთ ნულისგან განსხვავებული რიცხვი", [name]);
            else if (value!.TrimStart('-').Split('.', ',')[0].Length > maxDigits)
                yield return new ValidationResult($"მთელ ნაწილში მაქსიმუმ {maxDigits} ციფრი", [name]);
        }
        if (!Ves.HasValue || Ves.Value == 0)
            yield return new ValidationResult("შეიყვანეთ ნულისგან განსხვავებული წონა", [nameof(Ves)]);

        else if (Ves.Value <= -10000 || Ves.Value >= 10000 || decimal.Round(Ves.Value, 2) != Ves.Value)
            yield return new ValidationResult("წონა: მაქსიმუმ 4 ციფრი მთელ ნაწილში და 2 ათწილადი", [nameof(Ves)]);

        if (!string.IsNullOrEmpty(Prg) && !Regex.IsMatch(Prg, @"\A[0-9]{1,4}\z"))
            yield return new ValidationResult("ტვირთამწეობის ზღვარი: მაქსიმუმ 4 ციფრი", [nameof(Prg)]);

        foreach (var (name, value, maximum) in new[]
        {
            (nameof(Spec), Spec, 999),
            (nameof(Negab), Negab, 99),
            (nameof(NSlujb), NSlujb, 9999)
        })
        {
            if (value is decimal number && (number < 0 || number > maximum || decimal.Truncate(number) != number))
                yield return new ValidationResult($"შეიყვანეთ მთელი რიცხვი 0-დან {maximum}-მდე", [name]);
        }

        if (!TryNumber(Utv, out var code) || code == 0)
            yield return new ValidationResult("შეიყვანეთ ნულისგან განსხვავებული რიცხვი", [nameof(Utv)]);
        else if (Ng.HasValue)
        {
            var length = Ng.Value is >= 39000000 and <= 39999999 or >= 50000000 and <= 59999999 ? 4 : 3;
            var normalized = decimal.Round(code, 0, MidpointRounding.AwayFromZero).ToString("0", CultureInfo.InvariantCulture);
            if (normalized.Length != length)
                yield return new ValidationResult($"ტიპის კოდი ამ ნომრისთვის უნდა იყოს {length}-ნიშნა", [nameof(Utv)]);
        }
    }
}

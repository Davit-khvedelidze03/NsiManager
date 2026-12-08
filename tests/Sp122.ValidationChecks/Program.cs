using System.ComponentModel.DataAnnotations;
using NsiManager.Api.Dtos;

static Sp122Request Valid() => new() { Ng = 20000000, Vg = 20999999, Kol = "4", Ves = 22, Udl = "12.5", Dm = "12000", Rod = "6", Utv = "123" };
static bool IsValid(Sp122Request model) => Validator.TryValidateObject(model, new ValidationContext(model), new List<ValidationResult>(), true);
var count = 0;
void Check(bool condition, string name) { if (!condition) throw new Exception(name); count++; }
Check(IsValid(Valid()), "valid model");
foreach (var ng in new[] { 20000001, 2000000 }) { var m = Valid(); m.Ng = ng; Check(!IsValid(m), "lower format/ending"); }
foreach (var vg in new[] { 20999998, 20000000, 19999999 }) { var m = Valid(); m.Vg = vg; Check(!IsValid(m), "upper ending/order"); }
foreach (var name in new[] { "Kol", "Ves", "Udl", "Dm", "Rod", "Utv" }) {
    var property = typeof(Sp122Request).GetProperty(name)!;
    foreach (var value in new object?[] { null, name == "Ves" ? 0m : "0" }) {
        var m = Valid(); property.SetValue(m, value); Check(!IsValid(m), "required nonzero " + name);
    }
}
foreach (var ng in new[] { 39000000, 39999999, 50000000, 59999999 }) {
    var m = Valid(); m.Ng = ng; m.Vg = 99999999; m.Utv = "1234";
    Check(!m.Validate(new ValidationContext(m)).Any(e => e.MemberNames.Contains("Utv")), "special interval endpoint"); m.Utv = "123"; Check(m.Validate(new ValidationContext(m)).Any(e => e.MemberNames.Contains("Utv")), "special length");
}
foreach (var ng in new[] { 38999990, 40000000, 49999990, 60000000 }) {
    var m = Valid(); m.Ng = ng; m.Vg = 99999999; Check(IsValid(m), "ordinary interval");
}
foreach (var code in new[] { "00123", "99.5", "-12" }) { var m = Valid(); m.Utv = code; Check(IsValid(m), "numeric STR semantics"); }
{ var m = Valid(); m.Utv = "012"; Check(!IsValid(m), "leading zeros ignored"); }
{ var m = Valid(); m.Kol = "-4"; m.Ves = -22; m.Udl = "-12.5"; m.Dm = "-12000"; m.Rod = "-6"; Check(IsValid(m), "no extra positivity rule"); }
{ var m = Valid(); m.Ng = 20009000; m.Vg = 20010009; Check(IsValid(m), "no digit ordering rule"); }
{ var m = Valid(); m.NazGr = "  " + new string('ა', 69) + "🚂ბ  "; Check(m.NazGr == new string('ა', 69) + "🚂", "Unicode truncation"); }
{ var m = Valid(); m.NazRus = "  " + new string('я', 1000); Check(m.NazRus == new string('я', 70), "silent truncation"); }
foreach (var (name, valid, invalid) in new (string, object, object)[]
{
    ("Kol", "-99.5", "100"), ("Udl", "999.5", "1000"), ("Dm", "99999", "100000"),
    ("Rod", "99", "100"), ("Ves", -9999.99m, 10000m), ("Ves", 0.01m, 0.001m),
    ("Prg", "9999", "10000"), ("Prg", "0", "abc"), ("Spec", 999m, 1000m),
    ("Negab", 99m, 100m), ("NSlujb", 9999m, 10000m), ("Spec", 0m, 1.5m)
})
{
    var property = typeof(Sp122Request).GetProperty(name)!;
    var model = Valid();
    property.SetValue(model, valid);
    Check(IsValid(model), "valid at limit: " + name);
    property.SetValue(model, invalid);
    Check(!IsValid(model), "invalid beyond limit: " + name);
}
{
    var model = Valid();
    model.NazGr = "4-ღერძიანი ცისტერნა (ᲒᲐᲖᲘ)";
    model.NazRus = "4-осные цистерны, объём 20";
    Check(IsValid(model), "valid description alphabets with numbers and punctuation");

    model.NazGr = new string('ა', 70) + "А";
    model.NazRus = "цистерна A";
    var errors = model.Validate(new ValidationContext(model)).SelectMany(e => e.MemberNames).ToArray();
    Check(errors.Contains(nameof(Sp122Request.NazGr)), "invalid Georgian description past trim limit");
    Check(errors.Contains(nameof(Sp122Request.NazRus)), "invalid Russian description with Latin letter");
}
Console.WriteLine($"Passed {count} server validation checks.");

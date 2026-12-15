namespace NsiManager.Api.Data;

public static class GeorgianPs
{
    private const string Letters = "აბგდევზჱთიკლმნჲოპჟრსტჳუფქღყშჩცძწჭხჴჯჰჵ";
    private const char FirstCyrillic = 'А';

    public static string? ToUnicode(string? value)
    {
        if (string.IsNullOrEmpty(value))
            return value;

        return string.Create(value.Length, value, static (span, source) =>
        {
            for (var i = 0; i < source.Length; i++)
            {
                var ch = source[i];
                var index = ch - FirstCyrillic;
                span[i] = index >= 0 && index < Letters.Length ? Letters[index]
                    : ch == '\\' ? '/'
                    : ch;
            }
        });
    }

    public static string? ToPs(string? value)
    {
        if (string.IsNullOrEmpty(value))
            return value;

        return string.Create(value.Length, value, static (span, source) =>
        {
            for (var i = 0; i < source.Length; i++)
            {
                var index = Letters.IndexOf(source[i]);
                span[i] = index >= 0 ? (char)(FirstCyrillic + index) : source[i];
            }
        });
    }
}

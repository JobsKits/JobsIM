// Created by Jobs on 2026年12月26日，星期六.
using System.Globalization;
using System.IO;
using System.Text;

namespace JobsIM;

sealed record CallingRegion(string Iso, string Code, string[] Labels)
{
    public static readonly CallingRegion[] All = Load();

    static CallingRegion[] Load()
    {
        using var stream = typeof(CallingRegion).Assembly.GetManifestResourceStream("JobsIM.CallingCodes")
            ?? throw new InvalidDataException("Missing calling code data");
        using var reader = new StreamReader(stream, Encoding.UTF8);
        return reader.ReadToEnd().Split('\n', StringSplitOptions.RemoveEmptyEntries)
            .Select(row => row.TrimEnd('\r').Split('\t'))
            .Select(parts => new CallingRegion(parts[0], parts[1], parts[2..])).ToArray();
    }

    public string Flag => string.Concat(Iso.Select(letter => char.ConvertFromUtf32(0x1F1E6 + letter - 'A')));
    public string Name(int locale) => Labels[locale switch { 1 => 1, 2 => 2, 3 => 3, >= 5 and <= 10 => locale - 1, _ => 0 }];
    public string Prefix => "+" + Code;

    public bool Matches(string input)
    {
        var query = input.Trim();
        return Prefix.Contains(query, StringComparison.Ordinal) || Iso.Contains(query, StringComparison.OrdinalIgnoreCase) ||
            Labels.Any(name => name.Contains(query, StringComparison.OrdinalIgnoreCase));
    }

    public static CallingRegion Default() =>
        All.FirstOrDefault(r => r.Iso == RegionInfo.CurrentRegion.TwoLetterISORegionName) ?? All.First(r => r.Iso == "CN");

    public static string Compact(string value) =>
        new(value.Normalize(NormalizationForm.FormKC).Where(c => !char.IsWhiteSpace(c) && c is not ('-' or '(' or ')' or '.')).ToArray());

    // Keep the user's region when several countries share the same calling code.
    public (CallingRegion Region, string National) Split(string value)
    {
        var digits = Compact(value);
        if (digits.StartsWith("00", StringComparison.Ordinal)) digits = "+" + digits[2..];
        if (!digits.StartsWith('+') || !digits.Skip(1).All(char.IsAsciiDigit)) return (this, value);
        var region = digits.StartsWith(Prefix, StringComparison.Ordinal) ? this :
            All.FirstOrDefault(r => digits.StartsWith(r.Prefix, StringComparison.Ordinal));
        return region == null ? (this, value) : (region, digits[region.Prefix.Length..]);
    }

    public string International(string value)
    {
        var digits = Compact(value);
        if (digits.Length == 0) return "";
        if (digits.StartsWith("00", StringComparison.Ordinal)) digits = "+" + digits[2..];
        return digits.StartsWith('+') ? digits : Prefix + digits;
    }
}

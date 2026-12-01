using ClosedXML.Excel;
using NsiManager.Api.Models;

namespace NsiManager.Api.Exports;

internal static class Sp122Workbook
{
    public static byte[] Create(IReadOnlyList<Sp122> rows)
    {
        using var workbook = new XLWorkbook();
        var sheet = workbook.Worksheets.Add("SP-122");
        string[] headers =
        [
            "ვაგონის ნომრის ქვედა ზღვარი", "ვაგონის ნომრის ზედა ზღვარი",
            "ღერძების რაოდენობა", "ტარას წონა", "პირობითი სიგრძე", "ფიზიკური სიგრძე (მმ)",
            "ტვირთამწეობის ზღვარი", "ვაგონის პირობითი ტიპის კოდი", "ვაგონის სახეობა",
            "სპეციალიზაცია", "არაგაბარიტულობა", "მომსახურების ვადა",
            "დამატებითი მახასიათებელი (ქართულად)", "დამატებითი მახასიათებელი (რუსულად)"
        ];

        sheet.Cell(1, 1).InsertData(new[] { headers });
        if (rows.Count > 0)
        {
            sheet.Cell(2, 1).InsertData(rows.Select(row => new object?[]
            {
                row.Ng, row.Vg, row.Kol, row.Ves, row.Udl, row.Dm, row.Prg, row.Utv,
                row.Rod, row.Spec, row.Negab, row.NSlujb, row.NazGr, row.NazRus
            }));
        }

        var header = sheet.Range(1, 1, 1, headers.Length);
        header.Style.Font.Bold = true;
        header.Style.Font.FontColor = XLColor.White;
        header.Style.Fill.BackgroundColor = XLColor.FromHtml("#0F3473");
        header.Style.Alignment.WrapText = true;
        sheet.Row(1).Height = 36;
        sheet.Columns(1, 12).Width = 22;
        sheet.Columns(13, 14).Width = 52;
        sheet.SheetView.FreezeRows(1);
        sheet.Range(1, 1, rows.Count + 1, headers.Length).SetAutoFilter();

        using var stream = new MemoryStream();
        workbook.SaveAs(stream);
        return stream.ToArray();
    }
}

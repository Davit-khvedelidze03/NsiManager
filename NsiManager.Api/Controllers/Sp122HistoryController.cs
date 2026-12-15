using System.Data;
using Dapper;
using System.Text.Json.Nodes;
using Microsoft.AspNetCore.Mvc;
using NsiManager.Api.Data;

namespace NsiManager.Api.Controllers;

[ApiController]
[Route("api/sp122/history")]
public class Sp122HistoryController(Connections connections, DapperActions dapper) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult> Get(
        [FromQuery] int page = 1,
        [FromQuery] int? recordId = null,
        [FromQuery] DateTimeOffset? from = null,
        [FromQuery] DateTimeOffset? until = null,
        [FromQuery] string? recordIdPrefix = null)
    {
        const int pageSize = 20;
        page = Math.Max(1, page);

        if (from.HasValue != until.HasValue || from >= until)
            return BadRequest(new { message = "მიუთითეთ ძებნის თარიღის მოქმედი დიაპაზონი." });

        if (recordIdPrefix is not null &&
            (recordIdPrefix.Length is < 1 or > 10 || recordIdPrefix.Any(character => !char.IsAsciiDigit(character))))
            return BadRequest(new { message = "ჩანაწერის ID-ის საწყისი ნაწილი უნდა შეიცავდეს 1-დან 10-მდე ციფრს." });

        var parameters = new DynamicParameters();
        parameters.Add("Page", page);
        parameters.Add("PageSize", pageSize);
        parameters.Add("RecordId", recordId, DbType.Int32);
        parameters.Add("RecordIdPrefix", recordIdPrefix, DbType.AnsiString, size: 10);
        parameters.Add("FromUtc", from?.UtcDateTime, DbType.DateTime2);
        parameters.Add("UntilUtc", until?.UtcDateTime, DbType.DateTime2);
        parameters.Add("TotalCount", dbType: DbType.Int64, direction: ParameterDirection.Output);

        var rows = (await dapper.QueryAsync<AuditRow>(
            connections.Nsi, "dbo.SP122_GetHistory", parameters)).ToArray();

        var totalCount = parameters.Get<long>("TotalCount");
        var totalPages = (totalCount + pageSize - 1) / pageSize;
        var activePage = Math.Min(page, Math.Max(1, totalPages));

        return Ok(new
        {
            page = activePage,
            totalPages,
            hasNext = activePage < totalPages,
            items = rows.Select(row => new
            {
                auditId = row.AuditId.ToString(System.Globalization.CultureInfo.InvariantCulture),
                row.Prkey,
                row.Operation,
                changedAtUtc = DateTime.SpecifyKind(row.ChangedAtUtc, DateTimeKind.Utc),
                row.SqlLogin,
                before = ReadSnapshot(row.BeforeJson),
                after = ReadSnapshot(row.AfterJson)
            })
        });
    }

    private static JsonNode? ReadSnapshot(string? json)
    {
        if (json is null)
            return null;

        var node = JsonNode.Parse(json);
        if (node is JsonObject snapshot && snapshot["nazGr"] is JsonValue value && value.TryGetValue<string>(out var nazGr))
            snapshot["nazGr"] = GeorgianPs.ToUnicode(nazGr);
        return node;
    }

    private sealed record AuditRow(
        long AuditId, int Prkey, string Operation, DateTime ChangedAtUtc, string SqlLogin,
        string? BeforeJson, string? AfterJson);
}

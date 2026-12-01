using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using NsiManager.Api.Data;

namespace NsiManager.Api.Controllers;

[ApiController]
[Route("api/sp122/history")]
public class Sp122HistoryController(Connections connections, DapperActions dapper) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult> Get([FromQuery] int page = 1)
    {
        const int pageSize = 20;
        page = Math.Max(1, page);

        var rows = (await dapper.QueryAsync<AuditRow>(
            connections.Nsi, "dbo.SP122_GetHistory", new { Page = page, PageSize = pageSize })).ToArray();

        return Ok(new
        {
            page,
            hasNext = rows.Length > pageSize,
            items = rows.Take(pageSize).Select(row => new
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

    private static JsonElement? ReadSnapshot(string? json) =>
        json is null ? null : JsonSerializer.Deserialize<JsonElement>(json);

    private sealed record AuditRow(
        long AuditId, int Prkey, string Operation, DateTime ChangedAtUtc, string SqlLogin,
        string? BeforeJson, string? AfterJson);
}

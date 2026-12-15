using Dapper;
using Microsoft.AspNetCore.Mvc;
using NsiManager.Api.Data;
using NsiManager.Api.Dtos;
using NsiManager.Api.Middleware;
using NsiManager.Api.Repositories;
using NsiManager.Api.Repositories.Interfaces;

DefaultTypeMap.MatchNamesWithUnderscores = true;

var builder = WebApplication.CreateBuilder(args);

builder.Services
    .AddControllers()
    .ConfigureApiBehaviorOptions(options =>
    {
        // ვალიდაციის შეცდომებიც იმავე ფორმატით: { "message": "..." }
        options.InvalidModelStateResponseFactory = context =>
        {
            var messages = context.ModelState.Values
                .SelectMany(v => v.Errors)
                .Select(e => e.ErrorMessage)
                .Where(m => !string.IsNullOrWhiteSpace(m))
                .Distinct();

            return new BadRequestObjectResult(new ApiError(string.Join("; ", messages)));
        };
    });

builder.Services.AddOpenApi();

// ბაზა
builder.Services.AddSingleton<Connections>();
builder.Services.AddSingleton<DapperActions>();

// ცნობარები — ყოველი ახალი ცნობარის repository აქ რეგისტრირდება
builder.Services.AddScoped<ISp122Repository, Sp122Repository>();

var corsOrigins = builder.Configuration.GetSection("Cors:Origins").Get<string[]>() ?? [];
builder.Services.AddCors(options => options.AddDefaultPolicy(policy => policy
    .WithOrigins(corsOrigins)
    .AllowAnyHeader()
    .AllowAnyMethod()
    .WithExposedHeaders("Content-Disposition")));

var app = builder.Build();

app.UseCors();
app.UseMiddleware<ErrorHandlingMiddleware>();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseDefaultFiles();
app.UseStaticFiles();

app.UseAuthorization();
app.MapControllers();

app.MapFallbackToFile("index.html");

app.Run();

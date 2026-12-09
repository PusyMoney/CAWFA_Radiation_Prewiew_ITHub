using System.Net;
using System.Text.Json;

var builder = WebApplication.CreateBuilder(args);
foreach (var name in new[] { "doses", "commands" })
{
    var address = new Uri(builder.Configuration[$"Services:{name}"] ?? $"http://{name}:8080");
    builder.Services.AddHttpClient(name, client =>
    {
        client.BaseAddress = address;
        client.Timeout = TimeSpan.FromSeconds(5);
    });
}

var app = builder.Build();
app.Use(async (context, next) =>
{
    try { await next(); }
    catch (HttpRequestException) { context.Response.StatusCode = 502; }
    catch (TaskCanceledException) { context.Response.StatusCode = 504; }
});

app.MapGet("/health", () => Results.Ok(new { service = "dayz-radiation-admin", status = "ok" }));

app.MapGet("/players/{id:long:min(1)}", async (long id, IHttpClientFactory clients) =>
{
    var doses = clients.CreateClient("doses");
    using var dose = await doses.GetAsync($"players/{id}/dose");
    if (dose.StatusCode == HttpStatusCode.NotFound) return Results.NotFound();
    dose.EnsureSuccessStatusCode();
    var pending = await clients.CreateClient("commands").GetFromJsonAsync<JsonElement>($"players/{id}/pending");
    var snapshot = await dose.Content.ReadFromJsonAsync<JsonElement>();
    return Results.Ok(new { playerId = id, dose = snapshot.GetProperty("value"), pendingCommandId = pending.GetProperty("commandId") });
});

app.MapPost("/players/{id:long:min(1)}/reset", async (long id, IHttpClientFactory clients) =>
{
    using var dose = await clients.CreateClient("doses").GetAsync($"players/{id}/dose");
    if (dose.StatusCode == HttpStatusCode.NotFound) return Results.NotFound();
    dose.EnsureSuccessStatusCode();
    using var response = await clients.CreateClient("commands").PostAsync($"players/{id}/reset", null);
    response.EnsureSuccessStatusCode();
    return Results.Ok(await response.Content.ReadFromJsonAsync<JsonElement>());
});

app.Run();

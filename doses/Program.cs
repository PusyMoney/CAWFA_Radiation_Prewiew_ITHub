using Npgsql;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();
await using var db = NpgsqlDataSource.Create(builder.Configuration.GetConnectionString("Store")!);

app.MapPost("/players/{id:long:min(1)}/dose", async (long id, Dose body) =>
{
    if (body.Value < 0) return Results.BadRequest();
    await using var cmd = db.CreateCommand("""
        INSERT INTO doses.snapshots(player_id, value) VALUES ($1, $2)
        ON CONFLICT (player_id) DO NOTHING
        """);
    cmd.Parameters.AddWithValue(id);
    cmd.Parameters.AddWithValue(body.Value);
    return await cmd.ExecuteNonQueryAsync() == 1
        ? Results.Json(body, statusCode: StatusCodes.Status201Created)
        : Results.Conflict();
});

app.MapPut("/players/{id:long:min(1)}/dose", async (long id, Dose body) =>
{
    if (body.Value < 0) return Results.BadRequest();
    await using var cmd = db.CreateCommand("""
        INSERT INTO doses.snapshots(player_id, value) VALUES ($1, $2)
        ON CONFLICT (player_id) DO UPDATE SET value = EXCLUDED.value
        """);
    cmd.Parameters.AddWithValue(id);
    cmd.Parameters.AddWithValue(body.Value);
    await cmd.ExecuteNonQueryAsync();
    return Results.Ok(body);
});

app.MapGet("/players/{id:long:min(1)}/dose", async (long id) =>
{
    await using var cmd = db.CreateCommand("SELECT value FROM doses.snapshots WHERE player_id = $1");
    cmd.Parameters.AddWithValue(id);
    return await cmd.ExecuteScalarAsync() is decimal value ? Results.Ok(new Dose(value)) : Results.NotFound();
});

app.MapDelete("/players/{id:long:min(1)}/dose", async (long id) =>
{
    await using var cmd = db.CreateCommand("DELETE FROM doses.snapshots WHERE player_id = $1");
    cmd.Parameters.AddWithValue(id);
    return await cmd.ExecuteNonQueryAsync() == 1 ? Results.NoContent() : Results.NotFound();
});

app.Run();
record Dose(decimal Value);

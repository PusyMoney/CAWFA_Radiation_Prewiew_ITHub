using Npgsql;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();
await using var db = NpgsqlDataSource.Create(builder.Configuration.GetConnectionString("Store")!);

app.MapPost("/players/{id:long:min(1)}/reset", async (long id) =>
{
    await using var cmd = db.CreateCommand("""
        INSERT INTO commands.resets(player_id) VALUES ($1)
        ON CONFLICT (player_id) WHERE pending DO UPDATE SET player_id = EXCLUDED.player_id
        RETURNING id
        """);
    cmd.Parameters.AddWithValue(id);
    var commandId = (long)(await cmd.ExecuteScalarAsync())!;
    return Results.Ok(new { commandId, playerId = id, action = "reset_radiation" });
});

app.MapGet("/players/{id:long:min(1)}/pending", async (long id) =>
{
    await using var cmd = db.CreateCommand("SELECT id FROM commands.resets WHERE player_id = $1 AND pending");
    cmd.Parameters.AddWithValue(id);
    var result = await cmd.ExecuteScalarAsync();
    return Results.Ok(new { commandId = result as long?, playerId = id });
});

app.MapPost("/commands/{id:long:min(1)}/ack", async (long id) =>
{
    await using var cmd = db.CreateCommand("UPDATE commands.resets SET pending = false WHERE id = $1");
    cmd.Parameters.AddWithValue(id);
    return await cmd.ExecuteNonQueryAsync() == 1 ? Results.NoContent() : Results.NotFound();
});

app.Run();

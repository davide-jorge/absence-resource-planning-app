using Infrastructure;
using LinqToDB;
using LinqToDB.Data;

var builder = WebApplication.CreateBuilder(args);

var connectionString = builder.Configuration["DB"]
                       ?? throw new InvalidOperationException("Missing DB configuration value");

builder.Services.AddSingleton(
    new DataOptions<ExamDatabase>(new DataOptions().UsePostgreSQL(connectionString)));
builder.Services.AddScoped<ExamDatabase>();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddOpenApiDocument();

var app = builder.Build();

app.UseOpenApi();
app.UseSwaggerUi();

app.MapGet("/health", async (ExamDatabase db) =>
{
    var one = await db.ExecuteAsync<int>("select 1");
    return Results.Ok(new { database = one == 1 ? "up" : "down" });
});

app.Run();

// Make Program visible to the integration tests
public partial class Program { }

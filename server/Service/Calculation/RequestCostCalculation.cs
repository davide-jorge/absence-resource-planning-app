namespace Service.Calculation;

public sealed record WeekSchedule(
    decimal Mon, decimal Tue, decimal Wed, decimal Thu, decimal Fri,
    decimal Sat = 0, decimal Sun = 0)
{
    public static readonly WeekSchedule Case = new(7.5m, 7.5m, 7.5m, 7.5m, 7m);

    public decimal WeeklyHours => Mon + Tue + Wed + Thu + Fri + Sat + Sun;

    public decimal HoursOn(DayOfWeek day) => day switch
    {
        DayOfWeek.Monday => Mon,
        DayOfWeek.Tuesday => Tue,
        DayOfWeek.Wednesday => Wed,
        DayOfWeek.Thursday => Thu,
        DayOfWeek.Friday => Fri,
        DayOfWeek.Saturday => Sat,
        _ => Sun
    };
}

public sealed record ScheduleVersion(DateOnly EffectiveFrom, WeekSchedule Schedule);

public sealed class ScheduleHistory(IEnumerable<ScheduleVersion> versions)
{
    private readonly ScheduleVersion[] _versions =
        versions.OrderBy(v => v.EffectiveFrom).ToArray();

    public WeekSchedule On(DateOnly date) =>
        _versions.LastOrDefault(v => v.EffectiveFrom <= date)?.Schedule
        ?? throw new InvalidOperationException($"No schedule effective on {date}");
}

public sealed record RequestCost(int Days, decimal Hours);

public interface IRequestCostCalculator
{
    RequestCost Calculate(DateOnly from, DateOnly to, ScheduleHistory history,
        IReadOnlySet<DateOnly> nonWorkingDays);
}

public sealed class RequestCostCalculator : IRequestCostCalculator
{
    public RequestCost Calculate(DateOnly from, DateOnly to, ScheduleHistory history,
        IReadOnlySet<DateOnly> nonWorkingDays)
    {
        var days = 0;
        var hours = 0m;
        for (var day = from; day <= to; day = day.AddDays(1))
        {
            if (nonWorkingDays.Contains(day)) continue;
            var scheduled = history.On(day).HoursOn(day.DayOfWeek);
            if (scheduled == 0) continue;
            days++;
            hours += scheduled;
        }
        return new RequestCost(days, hours);
    }
}

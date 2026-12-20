using Service.Calculation;

public class RequestCostCalculatorTests
{
    private readonly RequestCostCalculator _sut = new();
    private static readonly ScheduleHistory CaseHistory =
        new([new ScheduleVersion(new DateOnly(2020, 9, 1), WeekSchedule.Case)]);
    private static readonly IReadOnlySet<DateOnly> NoHolidays = new HashSet<DateOnly>();

    [Theory]
    [InlineData("2027-03-02", 7.5)] // Tuesday
    [InlineData("2027-03-05", 7.0)] // Friday
    public void Single_day_costs_the_hours_of_that_weekday(string date, double expected)
    {
        var day = DateOnly.Parse(date);
        var cost = _sut.Calculate(day, day, CaseHistory, NoHolidays);
        Assert.Equal((decimal)expected, cost.Hours);
        Assert.Equal(1, cost.Days);
    }

    [Fact]
    public void Monday_to_Friday_costs_37_hours()
    {
        var cost = _sut.Calculate(new(2027, 3, 1), new(2027, 3, 5), CaseHistory, NoHolidays);
        Assert.Equal(37m, cost.Hours);
        Assert.Equal(5, cost.Days);
    }

    [Fact]
    public void Weekend_and_public_holidays_are_not_counted()
    {
        var holidays = new HashSet<DateOnly> { new(2027, 3, 25), new(2027, 3, 26) };
        var cost = _sut.Calculate(new(2027, 3, 22), new(2027, 3, 28), CaseHistory, holidays);
        Assert.Equal(22.5m, cost.Hours); // Mon, Tue, Wed only
        Assert.Equal(3, cost.Days);
    }

    [Fact]
    public void A_schedule_change_only_affects_days_from_its_effective_date()
    {
        var longerFriday = new WeekSchedule(7.5m, 7.5m, 7.5m, 7.5m, 8m);
        var history = new ScheduleHistory([
            new ScheduleVersion(new DateOnly(2020, 9, 1), WeekSchedule.Case),
            new ScheduleVersion(new DateOnly(2027, 3, 5), longerFriday)]);

        var before = _sut.Calculate(new(2027, 3, 4), new(2027, 3, 4), history, NoHolidays);
        var after = _sut.Calculate(new(2027, 3, 5), new(2027, 3, 5), history, NoHolidays);

        Assert.Equal(7.5m, before.Hours);
        Assert.Equal(8m, after.Hours);
    }
}

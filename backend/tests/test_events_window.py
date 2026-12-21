from datetime import date, datetime, timezone

from app.dates import subtract_one_calendar_month


def test_subtract_one_calendar_month_examples():
    today = date(2026, 12, 21)
    cutoff = subtract_one_calendar_month(today)
    assert cutoff == date(2026, 11, 21)

    assert datetime(2026, 11, 20, 12, tzinfo=timezone.utc).date() < cutoff
    assert datetime(2026, 11, 21, 0, tzinfo=timezone.utc).date() >= cutoff
    assert datetime(2026, 12, 21, 0, tzinfo=timezone.utc).date() >= cutoff
    assert datetime(2027, 1, 1, 0, tzinfo=timezone.utc).date() >= cutoff
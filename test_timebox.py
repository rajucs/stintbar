import datetime as dt
import unittest

import timebox as tb

D = dt.datetime


def at(h, m=0):
    return D(2026, 12, 24, h, m)


class CountedMinutes(unittest.TestCase):
    def test_no_events(self):
        self.assertEqual(tb.counted_minutes([], at(12)), 0)

    def test_one_block(self):
        self.assertEqual(tb.counted_minutes([at(9), at(9, 20), at(9, 50)], at(15)), 50)

    def test_gap_longer_than_30_is_not_counted(self):
        ev = [at(9), at(9, 20), at(10, 0), at(10, 10)]   # 20 min, 40 min pause, 10 min
        self.assertEqual(tb.counted_minutes(ev, at(15)), 30)

    def test_gap_of_exactly_30_stays_in_the_block(self):
        self.assertEqual(tb.counted_minutes([at(9), at(9, 30)], at(15)), 30)

    def test_running_block_counts_up_to_now(self):
        self.assertEqual(tb.counted_minutes([at(9), at(9, 10)], at(9, 25)), 25)

    def test_cold_session_is_not_stretched_to_now(self):
        self.assertEqual(tb.counted_minutes([at(9), at(9, 10)], at(12)), 10)

    def test_order_does_not_matter(self):
        self.assertEqual(tb.counted_minutes([at(9, 40), at(9), at(9, 20)], at(15)), 40)


class Reminders(unittest.TestCase):
    cfg = dict(tb.DEFAULTS)

    def test_nothing_before_the_first_threshold(self):
        self.assertEqual(tb.due_reminders(59, self.cfg, []), (None, []))

    def test_first_crossing(self):
        self.assertEqual(tb.due_reminders(61, self.cfg, []), (60, [60]))

    def test_not_repeated(self):
        self.assertEqual(tb.due_reminders(65, self.cfg, [60]), (None, []))

    def test_skipped_thresholds_send_one_reminder_for_the_highest(self):
        top, keys = tb.due_reminders(185, self.cfg, [])
        self.assertEqual(top, 180)
        self.assertEqual(keys, [60, 120, 180])

    def test_limit_reached(self):
        self.assertEqual(tb.due_reminders(241, self.cfg, [60, 120, 180, 210])[0], 240)

    def test_overtime_reminders_every_30_minutes(self):
        done = [60, 120, 180, 210, 240]
        self.assertIsNone(tb.due_reminders(265, self.cfg, done)[0])
        self.assertEqual(tb.due_reminders(271, self.cfg, done)[0], 270)
        self.assertIsNone(tb.due_reminders(280, self.cfg, done + [270])[0])
        self.assertEqual(tb.due_reminders(301, self.cfg, done + [270])[0], 300)


class Text(unittest.TestCase):
    def test_fmt(self):
        self.assertEqual(tb.fmt(133), "2h 13m")
        self.assertEqual(tb.fmt(240), "4h 00m")

    def test_summary(self):
        self.assertEqual(tb.summary(133, 240), "Today 2h 13m of 4h 00m. 1h 47m left.")
        self.assertEqual(tb.summary(250, 240), "Today 4h 10m of 4h 00m. Over by 0h 10m.")


if __name__ == "__main__":
    unittest.main()

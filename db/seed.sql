-- =====================================================================
-- Seed: rule parameters + calendar days. Run AFTER schema.sql.
-- Users are NOT seeded here: password hashes must come from the app's
-- Argon2id hasher (a dev-only seeder in the Api, issue #8).
-- All values are admin-editable later; a new value gets a new
-- effective_from and never rewrites history.
-- =====================================================================
insert into policy_parameters (key, value, effective_from) values
                                                               -- general
                                                               ('full_time.weekly_hours',            '37',                       '2020-09-01'),
                                                               ('email.domain',                      'businessesbjerg.com',      '2020-09-01'),
                                                               -- weeks 1-5 (Ferieloven)
                                                               ('w15.accrual_days_per_month',        '2.08',                     '2020-09-01'),
                                                               ('w15.entitlement_days_per_year',     '25',                       '2020-09-01'),
                                                               ('w15.working_days_per_week',         '5',                        '2020-09-01'),
                                                               ('w15.earning_start_mmdd',            '09-01',                    '2020-09-01'),
                                                               ('w15.earning_end_mmdd',              '08-31',                    '2020-09-01'),
                                                               ('w15.usage_end_mmdd',                '12-31',                    '2020-09-01'),
                                                               ('w15.transfer_deadline_mmdd',        '12-31',                    '2020-09-01'),
                                                               -- week 6 (KL agreement 05.11)
                                                               ('w6.enabled',                        'true',                     '2020-09-01'),
                                                               ('w6.entitlement_hours_per_year',     '37',                       '2020-09-01'),
                                                               ('w6.earning_start_mmdd',             '01-01',                    '2020-09-01'),
                                                               ('w6.earning_end_mmdd',               '12-31',                    '2020-09-01'),
                                                               ('w6.usage_start_mmdd',               '05-01',                    '2020-09-01'),
                                                               ('w6.usage_end_mmdd',                 '04-30',                    '2020-09-01'),
                                                               ('w6.transfer_deadline_mmdd',         '09-30',                    '2020-09-01'),
                                                               -- requests
                                                               ('request.unit',                      'whole_days',               '2020-09-01'),
                                                               ('main_holiday.days',                 '15',                       '2020-09-01'),
                                                               ('main_holiday.window_start_mmdd',    '05-01',                    '2020-09-01'),
                                                               ('main_holiday.window_end_mmdd',      '09-30',                    '2020-09-01'),
                                                               ('notice.main_holiday_months',        '3',                        '2020-09-01'),
                                                               ('notice.other_holiday_months',       '1',                        '2020-09-01'),
                                                               -- money
                                                               ('payout.percent_w15',                '12.5',                     '2020-09-01'),
                                                               ('payout.percent_w6',                 '2.5',                      '2020-09-01'),
                                                               ('supplement.ferieaftalen_percent',   '1.00',                     '2020-09-01'),
                                                               ('supplement.raised_percent',         '0.95',                     '2020-09-01'),
                                                               ('supplement.raised_percent',         '1.48',                     '2024-05-01');

-- Calendar days. Easter-dependent dates differ every year: verify them and
-- let the Admin add further years in the app (issue #35).
insert into holiday_calendar (holiday_date, name, kind) values
                                                            ('2026-12-24', 'Christmas Eve',        'company'),
                                                            ('2026-12-25', 'Christmas Day',        'public'),
                                                            ('2026-12-26', 'Second Christmas Day', 'public'),
                                                            ('2026-12-31', 'New Year''s Eve',      'company'),
                                                            ('2027-01-01', 'New Year''s Day',      'public'),
                                                            ('2027-03-25', 'Maundy Thursday',      'public'),
                                                            ('2027-03-26', 'Good Friday',          'public'),
                                                            ('2027-03-28', 'Easter Sunday',        'public'),
                                                            ('2027-03-29', 'Easter Monday',        'public'),
                                                            ('2027-05-06', 'Ascension Day',        'public'),
                                                            ('2027-05-16', 'Whit Sunday',          'public'),
                                                            ('2027-05-17', 'Whit Monday',          'public'),
                                                            ('2027-12-24', 'Christmas Eve',        'company'),
                                                            ('2027-12-25', 'Christmas Day',        'public'),
                                                            ('2027-12-26', 'Second Christmas Day', 'public'),
                                                            ('2027-12-31', 'New Year''s Eve',      'company');

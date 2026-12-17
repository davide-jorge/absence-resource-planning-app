-- =====================================================================
-- Absence Resource Planning App (Business Esbjerg) - SOURCE OF TRUTH
-- Workflow: edit this file -> run it against the database -> run the
-- linq2db scaffold. Never create or alter schema from C#.
-- Then run seed.sql for parameters and holidays.
--
-- History rules (event sourcing, time series):
--   * No hard deletes anywhere: set is_deleted = true (trigger enforces it).
--   * ledger_entries and domain_events are append-only (triggers enforce it).
--   * Every change to business data appends a row to domain_events in the
--     same transaction; current-state tables are projections of those events.
--
-- WARNING: the next two lines destroy everything. Use on dev/test
-- databases only (Testcontainers runs this file on every fresh container).
-- =====================================================================
drop schema if exists public cascade;
create schema if not exists public;

-- Needed for the "no overlapping leave requests" exclusion constraint.
create extension if not exists btree_gist;

-- ---------------------------------------------------------------------
-- employees: one row per real person (soft delete, never hard delete)
-- ---------------------------------------------------------------------
create table employees (
                           id          uuid        primary key default gen_random_uuid(),
                           full_name   text        not null,
                           start_date  date        not null,
                           end_date    date,
                           is_deleted  boolean     not null default false,
                           created_at  timestamptz not null default now(),
                           constraint ck_employees_dates check (end_date is null or end_date >= start_date)
);

-- ---------------------------------------------------------------------
-- users: logins. Every person has an Employee login. The single Admin and
-- the single Accountant login point at the employee record of the person
-- who holds that role (so self-approval can compare employee_id).
-- ---------------------------------------------------------------------
create table users (
                       id             uuid        primary key default gen_random_uuid(),
                       email          text        not null,
                       password_hash  text        not null,
                       role           text        not null,
                       employee_id    uuid        not null references employees (id),
                       is_deleted     boolean     not null default false,
                       created_at     timestamptz not null default now(),
                       constraint ck_users_role check (role in ('Admin', 'Accountant', 'Employee'))
);
create unique index ux_users_email         on users (lower(email)) where not is_deleted;
-- exactly one Admin and one Accountant login:
create unique index ux_users_one_admin      on users (role) where role = 'Admin'      and not is_deleted;
create unique index ux_users_one_accountant on users (role) where role = 'Accountant' and not is_deleted;
-- one Employee login per person:
create unique index ux_users_one_employee_login on users (employee_id) where role = 'Employee' and not is_deleted;

-- ---------------------------------------------------------------------
-- schedule_versions: hours per weekday, new row per change (never update)
-- ---------------------------------------------------------------------
create table schedule_versions (
                                   id              uuid         primary key default gen_random_uuid(),
                                   employee_id     uuid         not null references employees (id),
                                   effective_from  date         not null,
                                   mon             numeric(5,2) not null default 0,
                                   tue             numeric(5,2) not null default 0,
                                   wed             numeric(5,2) not null default 0,
                                   thu             numeric(5,2) not null default 0,
                                   fri             numeric(5,2) not null default 0,
                                   sat             numeric(5,2) not null default 0,
                                   sun             numeric(5,2) not null default 0,
                                   weekly_hours    numeric(6,2) generated always as (mon + tue + wed + thu + fri + sat + sun) stored,
                                   is_deleted      boolean      not null default false,
                                   created_by      uuid         references users (id),
                                   created_at      timestamptz  not null default now(),
                                   constraint ck_schedule_hours check (
                                       mon between 0 and 24 and tue between 0 and 24 and wed between 0 and 24 and
                                       thu between 0 and 24 and fri between 0 and 24 and sat between 0 and 24 and
                                       sun between 0 and 24)
);
create unique index ux_schedule_employee_from on schedule_versions (employee_id, effective_from) where not is_deleted;

-- ---------------------------------------------------------------------
-- policy_parameters: every rule value is admin-editable with a start date
-- ---------------------------------------------------------------------
create table policy_parameters (
                                   id              uuid        primary key default gen_random_uuid(),
                                   key             text        not null,
                                   value           text        not null,
                                   effective_from  date        not null,
                                   is_deleted      boolean     not null default false,
                                   created_by      uuid        references users (id),
                                   created_at      timestamptz not null default now()
);
create unique index ux_policy_key_from on policy_parameters (key, effective_from) where not is_deleted;

-- ---------------------------------------------------------------------
-- holiday_calendar: global days defined by Admin (public and company)
-- ---------------------------------------------------------------------
create table holiday_calendar (
                                  id            uuid        primary key default gen_random_uuid(),
                                  holiday_date  date        not null,
                                  name          text        not null,
                                  kind          text        not null,
                                  source        text        not null default 'manual',
                                  external_slug text,
                                  is_deleted    boolean     not null default false,
                                  created_by    uuid        references users (id),
                                  created_at    timestamptz not null default now(),
                                  constraint ck_holiday_kind   check (kind in ('public', 'company')),
                                  constraint ck_holiday_source check (source in ('manual', 'erderferie'))
);
create unique index ux_holiday_date on holiday_calendar (holiday_date) where not is_deleted;

-- ---------------------------------------------------------------------
-- leave_requests: whole days, cost in hours stored at request time
-- ---------------------------------------------------------------------
create table leave_requests (
                                id               uuid          primary key default gen_random_uuid(),
                                employee_id      uuid          not null references employees (id),
                                account          text          not null,
                                from_date        date          not null,
                                to_date          date          not null,
                                day_count        integer       not null,
                                cost_hours       numeric(18,8) not null,
                                status           text          not null default 'Pending',
                                decided_by       uuid          references users (id),
                                decided_at       timestamptz,
                                decision_reason  text,
                                is_deleted       boolean       not null default false,
                                created_at       timestamptz   not null default now(),
                                constraint ck_request_account check (account in ('WEEKS_1_5', 'WEEK_6')),
                                constraint ck_request_status  check (status in ('Pending', 'Approved', 'Declined', 'Cancelled')),
                                constraint ck_request_dates   check (to_date >= from_date),
                                constraint ck_request_cost    check (day_count > 0 and cost_hours > 0),
    -- the database itself refuses overlapping live requests for one employee
                                constraint ex_request_no_overlap exclude using gist (
        employee_id with =,
        daterange(from_date, to_date, '[]') with &&
    ) where (status in ('Pending', 'Approved') and not is_deleted)
);
create index ix_requests_status   on leave_requests (status) where not is_deleted;
create index ix_requests_employee on leave_requests (employee_id, from_date);

-- ---------------------------------------------------------------------
-- ledger_entries: APPEND-ONLY. balance = SUM(amount_hours).
-- Corrections are new REVERSAL entries that point at the original.
-- ---------------------------------------------------------------------
create table ledger_entries (
                                id                   uuid          primary key default gen_random_uuid(),
                                employee_id          uuid          not null references employees (id),
                                account              text          not null,
                                entry_type           text          not null,
                                amount_hours         numeric(18,8) not null,
                                effective_date       date          not null,
                                period_key           text,
                                request_id           uuid          references leave_requests (id),
                                reverses_entry_id    uuid          references ledger_entries (id),
                                reason               text,
                                schedule_version_id  uuid          references schedule_versions (id),
                                policy_snapshot      jsonb,
                                created_by           uuid          references users (id),
                                created_at           timestamptz   not null default now(),
                                constraint ck_ledger_account check (account in ('WEEKS_1_5', 'WEEK_6')),
                                constraint ck_ledger_type check (entry_type in (
                                                                                'ACCRUAL', 'USAGE', 'YEAR_END_TRUEUP', 'TRANSFER_OUT',
                                                                                'TRANSFER_IN', 'PAYOUT', 'REVERSAL', 'ADJUSTMENT')),
                                constraint ck_ledger_sign check (
                                    (entry_type in ('USAGE', 'TRANSFER_OUT', 'PAYOUT') and amount_hours < 0) or
                                    (entry_type in ('ACCRUAL', 'TRANSFER_IN')          and amount_hours > 0) or
                                    entry_type in ('YEAR_END_TRUEUP', 'REVERSAL', 'ADJUSTMENT')),
                                constraint ck_ledger_reversal check (entry_type <> 'REVERSAL' or reverses_entry_id is not null),
                                constraint ck_ledger_reason check (entry_type not in ('REVERSAL', 'ADJUSTMENT') or reason is not null)
);
-- idempotent accrual and true-up: the same period can only be posted once
create unique index ux_ledger_period
    on ledger_entries (employee_id, account, entry_type, period_key)
    where period_key is not null;
create index ix_ledger_balance on ledger_entries (employee_id, account, effective_date);

create function trg_ledger_append_only() returns trigger
    language plpgsql as $$
begin
    raise exception 'ledger_entries is append-only: post a REVERSAL entry instead';
end;
$$;
create trigger ledger_no_update_delete
    before update or delete on ledger_entries
    for each row execute function trg_ledger_append_only();

-- ---------------------------------------------------------------------
-- recorded_events: Admin records, Accountant approves/declines.
-- On approval the service posts the ledger entries in one transaction.
-- ---------------------------------------------------------------------
create table recorded_events (
                                 id               uuid          primary key default gen_random_uuid(),
                                 employee_id      uuid          not null references employees (id),
                                 event_type       text          not null,
                                 account          text,
                                 amount_hours     numeric(18,8),
                                 effective_date   date          not null,
                                 reason           text          not null,
                                 details          jsonb,
                                 status           text          not null default 'Recorded',
                                 recorded_by      uuid          not null references users (id),
                                 recorded_at      timestamptz   not null default now(),
                                 decided_by       uuid          references users (id),
                                 decided_at       timestamptz,
                                 decision_reason  text,
                                 is_deleted       boolean       not null default false,
                                 constraint ck_event_type check (event_type in (
                                                                                'TRANSFER', 'PAYOUT', 'ILLNESS', 'EMPLOYER_CANCELLATION', 'CORRECTION')),
                                 constraint ck_event_account check (account is null or account in ('WEEKS_1_5', 'WEEK_6')),
                                 constraint ck_event_status check (status in ('Recorded', 'Approved', 'Declined')),
    -- separation of duties inside the database
                                 constraint ck_event_separation check (decided_by is null or decided_by <> recorded_by)
);
create index ix_events_status on recorded_events (status) where not is_deleted;

-- ---------------------------------------------------------------------
-- salary_records: monthly holiday-qualifying salary for the DKK liability
-- ---------------------------------------------------------------------
create table salary_records (
                                id                          uuid          primary key default gen_random_uuid(),
                                employee_id                 uuid          not null references employees (id),
                                month                       date          not null,
                                holiday_qualifying_salary   numeric(18,2) not null,
                                is_deleted                  boolean       not null default false,
                                created_at                  timestamptz   not null default now(),
                                constraint ck_salary_first_of_month check (extract(day from month) = 1)
);
create unique index ux_salary_month on salary_records (employee_id, month) where not is_deleted;

-- ---------------------------------------------------------------------
-- domain_events: the event store (time series). Who did what and when,
-- per stream (a user, a leave request, a recorded event, ...). Append-only.
-- (stream_type, stream_id, version) is unique => optimistic concurrency.
-- ---------------------------------------------------------------------
create table domain_events (
                               id             uuid        primary key default gen_random_uuid(),
                               stream_type    text        not null,
                               stream_id      uuid        not null,
                               version        integer     not null,
                               event_type     text        not null,
                               payload        jsonb       not null,
                               actor_user_id  uuid        references users (id),
                               occurred_at    timestamptz not null default now(),
                               constraint ck_event_version check (version >= 1),
                               constraint uq_event_stream_version unique (stream_type, stream_id, version)
);
create index ix_domain_events_time  on domain_events (occurred_at);
create index ix_domain_events_actor on domain_events (actor_user_id);

create function trg_events_append_only() returns trigger
    language plpgsql as $$
begin
    raise exception 'domain_events is append-only: append a new event instead';
end;
$$;
create trigger domain_events_no_update_delete
    before update or delete on domain_events
    for each row execute function trg_events_append_only();

-- ---------------------------------------------------------------------
-- Soft deletes only: block DELETE on every other table.
-- (ledger_entries and domain_events already block UPDATE and DELETE.)
-- ---------------------------------------------------------------------
create function trg_no_hard_delete() returns trigger
    language plpgsql as $$
begin
    raise exception 'Hard delete on % is not allowed: set is_deleted = true', tg_table_name;
end;
$$;

do $$
declare t text;
begin
for t in
select tablename from pg_tables
where schemaname = 'public'
  and tablename not in ('ledger_entries', 'domain_events')
    loop
        execute format(
            'create trigger no_hard_delete before delete on %I for each row execute function trg_no_hard_delete()', t);
end loop;
end;
$$;

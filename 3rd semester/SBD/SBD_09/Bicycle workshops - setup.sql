-- CycleCare setup for PostgreSQL (SBD, anonymous blocks).
-- Works in the schema public. It does NOT create a schema and does NOT create a database:
-- run it in the database you already work in.
-- Drops the CycleCare tables if they exist, creates them again and fills them with the starting data.
-- Safe to run many times. Each run restores the original data.
--
-- psql:    psql -X -d <your_database> -v ON_ERROR_STOP=1 -f setup_cyclecare_lab.sql
-- pgAdmin: open the Query Tool on your database, load this file, run it once (F5).
-- Warning: tables in public with the same names (customers, payments, ...) are dropped.

BEGIN;

DROP TABLE IF EXISTS public.payments;
DROP TABLE IF EXISTS public.part_lines;
DROP TABLE IF EXISTS public.labor_lines;
DROP TABLE IF EXISTS public.work_orders;
DROP TABLE IF EXISTS public.workshop_stock;
DROP TABLE IF EXISTS public.parts;
DROP TABLE IF EXISTS public.service_types;
DROP TABLE IF EXISTS public.workshops;
DROP TABLE IF EXISTS public.bicycles;
DROP TABLE IF EXISTS public.customers;

CREATE TABLE public.customers (
    customer_id integer PRIMARY KEY,
    full_name text NOT NULL,
    email text NOT NULL UNIQUE
);

CREATE TABLE public.bicycles (
    bicycle_id integer PRIMARY KEY,
    customer_id integer NOT NULL REFERENCES public.customers (customer_id),
    model text NOT NULL,
    frame_number text NOT NULL UNIQUE
);

CREATE TABLE public.workshops (
    workshop_id integer PRIMARY KEY,
    name text NOT NULL UNIQUE,
    daily_capacity integer NOT NULL CHECK (daily_capacity >= 0)
);

CREATE TABLE public.service_types (
    service_type_id integer PRIMARY KEY,
    code text NOT NULL UNIQUE,
    name text NOT NULL,
    is_specialist boolean NOT NULL DEFAULT false
);

CREATE TABLE public.parts (
    part_id integer PRIMARY KEY,
    sku text NOT NULL UNIQUE,
    name text NOT NULL
);

CREATE TABLE public.workshop_stock (
    workshop_id integer NOT NULL REFERENCES public.workshops (workshop_id),
    part_id integer NOT NULL REFERENCES public.parts (part_id),
    quantity integer NOT NULL CHECK (quantity >= 0),
    PRIMARY KEY (workshop_id, part_id)
);

CREATE TABLE public.work_orders (
    work_order_id integer PRIMARY KEY,
    bicycle_id integer NOT NULL REFERENCES public.bicycles (bicycle_id),
    workshop_id integer NOT NULL REFERENCES public.workshops (workshop_id),
    received_at timestamp NOT NULL,
    status text NOT NULL
        CHECK (status IN ('received', 'in_progress', 'ready', 'closed', 'cancelled'))
);

CREATE TABLE public.labor_lines (
    work_order_id integer NOT NULL REFERENCES public.work_orders (work_order_id),
    line_no integer NOT NULL CHECK (line_no > 0),
    service_type_id integer NOT NULL REFERENCES public.service_types (service_type_id),
    hours numeric(5, 2) NOT NULL CHECK (hours > 0),
    hourly_rate numeric(8, 2) NOT NULL CHECK (hourly_rate >= 0),
    PRIMARY KEY (work_order_id, line_no)
);

CREATE TABLE public.part_lines (
    work_order_id integer NOT NULL REFERENCES public.work_orders (work_order_id),
    line_no integer NOT NULL CHECK (line_no > 0),
    part_id integer NOT NULL REFERENCES public.parts (part_id),
    quantity integer NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (work_order_id, line_no)
);

CREATE TABLE public.payments (
    payment_id integer PRIMARY KEY,
    work_order_id integer NOT NULL REFERENCES public.work_orders (work_order_id),
    recorded_at timestamp NOT NULL,
    method text NOT NULL CHECK (method IN ('cash', 'card', 'bank_transfer')),
    status text NOT NULL CHECK (status IN ('accepted', 'declined', 'refunded')),
    amount numeric(10, 2) NOT NULL CHECK (amount > 0)
);

CREATE INDEX ON public.bicycles (customer_id);
CREATE INDEX ON public.workshop_stock (part_id);
CREATE INDEX ON public.work_orders (bicycle_id);
CREATE INDEX ON public.work_orders (workshop_id);
CREATE INDEX ON public.labor_lines (service_type_id);
CREATE INDEX ON public.part_lines (part_id);
CREATE INDEX ON public.payments (work_order_id, recorded_at, payment_id);

INSERT INTO public.customers (customer_id, full_name, email) VALUES
    (1, 'Avery Brooks', 'avery.brooks@example.test'),
    (2, 'Robin Taylor', 'robin.taylor@example.test'),
    (3, 'Morgan Ellis', 'morgan.ellis@example.test'),
    (4, 'Jordan Lane', 'jordan.lane@example.test'),
    (5, 'Casey Miller', 'casey.miller@example.test');

INSERT INTO public.bicycles (bicycle_id, customer_id, model, frame_number) VALUES
    (11, 1, 'Townline 3', 'FRAME-011'),
    (12, 1, 'Ridge 20', 'FRAME-012'),
    (13, 2, 'Metro Electric', 'FRAME-013'),
    (14, 3, 'Greenway 2', 'FRAME-014'),
    (15, 4, 'Crosstown', 'FRAME-015'),
    (16, 5, 'Coast Electric', 'FRAME-016');

INSERT INTO public.workshops (workshop_id, name, daily_capacity) VALUES
    (1, 'Riverside', 3),
    (2, 'Central', 2),
    (3, 'Harbor', 4);

INSERT INTO public.service_types (service_type_id, code, name, is_specialist) VALUES
    (1, 'SAFE', 'Safety inspection', false),
    (2, 'BRAKE', 'Brake service', false),
    (3, 'EBIKE', 'Electric system diagnostics', true),
    (4, 'TUNE', 'General tune-up', false),
    (5, 'WHEEL', 'Wheel truing', false);

INSERT INTO public.parts (part_id, sku, name) VALUES
    (1, 'PAD-01', 'Brake pad'),
    (2, 'CBL-01', 'Brake cable'),
    (3, 'TUB-01', 'Inner tube'),
    (4, 'CHN-01', 'Chain'),
    (5, 'FUS-01', 'Fuse'),
    (6, 'RIM-01', 'Rim tape');

INSERT INTO public.workshop_stock (workshop_id, part_id, quantity) VALUES
    (1, 1, 3), (1, 2, 8), (1, 3, 4), (1, 4, 1), (1, 6, 0),
    (2, 1, 5), (2, 2, 0), (2, 3, 2), (2, 5, 4),
    (3, 1, 1), (3, 2, 2), (3, 3, 3), (3, 6, 1);

INSERT INTO public.work_orders
    (work_order_id, bicycle_id, workshop_id, received_at, status)
VALUES
    (201, 13, 1, '2026-11-09 10:25', 'in_progress'),
    (202, 16, 1, '2026-11-09 11:10', 'ready'),
    (203, 14, 2, '2026-11-10 08:05', 'received'),
    (204, 12, 2, '2026-11-09 13:40', 'cancelled'),
    (205, 15, 2, '2026-11-07 09:10', 'closed'),
    (206, 13, 2, '2026-11-10 08:10', 'in_progress'),
    (207, 11, 3, '2026-11-09 15:00', 'ready');

-- The gaps in line numbers and the fractional specialist line are intentional.
INSERT INTO public.labor_lines
    (work_order_id, line_no, service_type_id, hours, hourly_rate)
VALUES
    (201, 1, 1, 1.00, 60.00),
    (201, 3, 2, 1.50, 80.00),
    (201, 7, 3, 0.50, 150.00),
    (202, 1, 4, 2.00, 80.00),
    (202, 4, 3, 0.25, 110.55),
    (204, 1, 4, 1.00, 80.00),
    (205, 1, 5, 2.50, 100.00),
    (206, 1, 1, 0.25, 60.00),
    (206, 2, 3, 0.50, 150.00),
    (207, 1, 1, 0.50, 60.00);

-- Order 201 requests the same part on two different lines.
INSERT INTO public.part_lines
    (work_order_id, line_no, part_id, quantity)
VALUES
    (201, 1, 1, 2), (201, 3, 1, 3), (201, 4, 2, 2), (201, 6, 5, 2),
    (202, 1, 3, 4), (202, 2, 4, 1),
    (204, 1, 4, 2), (205, 1, 5, 5),
    (206, 1, 5, 5), (207, 1, 2, 1);

-- All payment timestamps are recorded in local business time.
INSERT INTO public.payments
    (payment_id, work_order_id, recorded_at, method, status, amount)
VALUES
    (1, 201, '2026-11-10 00:00', 'cash', 'accepted', 100.00),
    (2, 201, '2026-11-10 09:15', 'card', 'accepted', 40.00),
    (3, 202, '2026-11-10 09:20', 'card', 'declined', 25.00),
    (4, 201, '2026-11-10 13:00', 'cash', 'refunded', 20.00),
    (5, 202, '2026-11-10 23:59', 'cash', 'accepted', 35.00),
    (6, 202, '2026-11-11 00:00', 'cash', 'accepted', 60.00),
    (7, 204, '2026-11-10 09:00', 'cash', 'refunded', 50.00),
    (8, 206, '2026-11-10 09:00', 'cash', 'accepted', 120.00),
    (9, 204, '2026-11-09 14:00', 'cash', 'accepted', 50.00),
    (10, 201, '2026-11-10 14:05', 'cash', 'declined', 15.00),
    (11, 201, '2026-11-10 15:00', 'card', 'refunded', 10.00);

COMMIT;

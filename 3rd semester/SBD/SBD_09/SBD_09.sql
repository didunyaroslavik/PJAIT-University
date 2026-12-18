-- EXAMPLE

DO $$
DECLARE
    v_order_id integer := 201;
    v_total    integer := 0;
    v_lines    integer := 0;
    r          record;
BEGIN
    -- GUARD: does the repair exist?
    IF NOT EXISTS (SELECT 1 FROM work_orders WHERE work_order_id = v_order_id) THEN
        RAISE NOTICE 'Order % does not exist', v_order_id;
        RETURN;
    END IF;

    -- WORK: the conveyor belt
    FOR r IN SELECT pl.line_no, p.name, pl.quantity
             FROM part_lines pl
             JOIN parts p ON p.part_id = pl.part_id
             WHERE pl.work_order_id = v_order_id
             ORDER BY pl.line_no
    LOOP
        RAISE NOTICE 'Line %: % x %', r.line_no, r.name, r.quantity;
        v_total := v_total + r.quantity;
        v_lines := v_lines + 1;
    END LOOP;

    -- END LINE
    IF v_lines = 0 THEN
        RAISE NOTICE 'Order % has no parts', v_order_id;
    ELSE
        RAISE NOTICE 'Units: %', v_total;
    END IF;
END $$;






-- TASK 2
DO $$
DECLARE
    v_workshop_id integer := 1;
    v_part_id integer := 5;
    v_requested integer := 2;
    v_quantity integer;
BEGIN

    SELECT quantity INTO v_quantity
    FROM workshop_stock
    WHERE workshop_id = v_workshop_id AND part_id = v_part_id;

    IF NOT FOUND THEN
        v_quantity := 0;
    end if;

    IF v_quantity >= v_requested THEN
        RAISE NOTICE 'Enough stock';
    ELSE
        RAISE NOTICE 'Missing units: %', v_requested - v_quantity;
    end if;

END $$;




-- TASK 3

DO $$
DECLARE
    v_workshop_id integer := 2;
    v_waiting integer := 5;
    v_capacity integer;
    v_days integer := 0;
BEGIN

    SELECT daily_capacity INTO v_capacity
    FROM workshops
    WHERE workshop_id = v_workshop_id;

    IF v_capacity = 0 AND v_waiting > 0 THEN
        RAISE NOTICE 'No repair slots available';
        RETURN;
    end if;

    WHILE v_waiting > 0 LOOP
        v_waiting := v_waiting - v_capacity;
        IF v_waiting < 0 THEN
            v_waiting := 0;
        end if;
        v_days := v_days + 1;
    end loop;

    RAISE NOTICE 'Days needed: %', v_days;

end $$;






-- TASK 3 practice

DO $$
DECLARE
    v_workshop_id integer := 1;
    v_part_id integer := 2;
    v_per_day integer := 3;
    v_units integer;
    v_days integer := 0;
BEGIN

    SELECT quantity INTO v_units
    FROM workshop_stock
    WHERE workshop_id = v_workshop_id AND part_id = v_part_id;

    IF NOT FOUND THEN
        v_units := 0;
    end if;

    IF v_per_day = 0 AND v_units > 0 THEN
        RAISE NOTICE 'Stock never runs out';
        RETURN;
    end if;

    WHILE v_units > 0 LOOP
        v_units := v_units - v_per_day;

        IF v_units < 0 THEN
            v_units := 0;
        end if;

        v_days := v_days + 1;

        RAISE NOTICE 'Day %: % left', v_days, v_units;
    end loop;

    RAISE NOTICE 'Stock lasts % days', v_days;

END $$;





-- TASK 5

DO $$
DECLARE
    v_order_id integer := 201;
    v_received numeric := 0;
    v_refunded numeric := 0;
    r record;
BEGIN

    FOR r IN SELECT status, amount
             FROM payments
             WHERE method = 'cash' AND work_order_id = v_order_id
    LOOP
        IF r.status = 'accepted' THEN
            v_received := v_received + r.amount;
        ELSIF r.status = 'refunded' THEN
            v_refunded := v_refunded + r.amount;
        end if;
    end loop;

    RAISE NOTICE 'Cash received: % PLN', round(v_received, 2);
    RAISE NOTICE 'Cash refunded: % PLN', round(v_refunded, 2);
    RAISE NOTICE 'Cash remaining: % PLN', round(v_received - v_refunded, 2);

end $$;



-- PRACTICE

DO $$
DECLARE
    v_order_id integer := 201;
    v_normal numeric := 0;
    v_specialist numeric := 0;
    r record;
BEGIN

    FOR r IN SELECT ll.hours, st.is_specialist
             FROM labor_lines ll
             JOIN service_types st ON st.service_type_id = ll.service_type_id
             WHERE ll.work_order_id = v_order_id
    LOOP
        IF r.is_specialist IS TRUE THEN
            v_specialist = v_specialist + r.hours;
        ELSE
            v_normal = v_normal + r.hours;
        end if;
    end loop;

    RAISE NOTICE 'Normal hours: %', round(v_normal, 2);
    RAISE NOTICE 'Specialist hours: %', round(v_specialist, 2);
    RAISE NOTICE 'Total hours: %', round(v_normal + v_specialist, 2);

end $$;

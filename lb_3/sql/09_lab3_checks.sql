\set ON_ERROR_STOP on

BEGIN;

INSERT INTO offices (office_id, city, address, phone)
VALUES (-3001, 'ЛР3', 'Контрольный офис', 'LAB3-OFFICE');
INSERT INTO car_categories (category_id, name, daily_rate)
VALUES (-3001, 'ЛР3', 100);
INSERT INTO clients (client_id, full_name, passport, phone, license_number, birth_date)
VALUES (-3001, 'Клиент ЛР3', 'LAB3-1', 'LAB3-CLIENT-1', 'LAB3-1', DATE '1990-01-01'),
       (-3002, 'Клиент без начислений', 'LAB3-2', 'LAB3-CLIENT-2', 'LAB3-2', DATE '1990-01-01');
INSERT INTO employees (employee_id, office_id, full_name, position, phone)
VALUES (-3001, -3001, 'Сотрудник ЛР3', 'Менеджер', 'LAB3-EMPLOYEE');
INSERT INTO cars (car_id, category_id, office_id, brand, model, plate_number, vin, year, color)
VALUES (-3003, -3001, -3001, 'ЛР3', 'А', 'LAB3-A', '00000000000003003', 2020, 'белый'),
       (-3002, -3001, -3001, 'ЛР3', 'Б', 'LAB3-B', '00000000000003002', 2020, 'белый'),
       (-3001, -3001, -3001, 'ЛР3', 'В', 'LAB3-C', '00000000000003001', 2020, 'белый');
INSERT INTO rentals (rental_id, client_id, car_id, employee_id,
                     start_date, end_date, actual_return_date, total_cost, status)
VALUES (-3004, -3001, -3003, -3001, '2026-01-01', '2026-01-03', '2026-01-03', 100, 'completed'),
       (-3003, -3001, -3002, -3001, '2026-01-01', '2026-01-04', '2026-01-04', 300, 'completed'),
       (-3002, -3002, -3001, -3001, '2026-01-08', '2026-01-09', NULL, 0, 'active'),
       (-3001, -3001, -3001, -3001, '2026-01-02', '2026-01-04', NULL, 500, 'cancelled'),
       (-3005, -3001, -3003, -3001, '2026-01-06', '2026-01-07', NULL, 50, 'active');

\echo '1.1. Места 1, 1, 3. Число завершённых аренд 1, 1, 0.'
SELECT plate_number, completed_rentals, place
FROM car_category_ranking WHERE category_id = -3001 ORDER BY place, car_id;

\echo '1.2. Интервалы клиента в днях: NULL, 0, 5.'
SELECT rental_id, start_date, previous_rental_id, previous_start_date, days_since_previous_start
FROM client_rental_sequence WHERE client_id = -3001 ORDER BY start_date, rental_id;

\echo '1.3. Доли 25 и 75 процентов при общей стоимости 400.'
SELECT rental_id, total_cost, client_total_cost, contribution_pct
FROM client_rental_contributions WHERE client_id = -3001 ORDER BY rental_id;

DO $$
BEGIN
    IF (SELECT array_agg(place ORDER BY car_id)
        FROM car_category_ranking WHERE category_id = -3001)
       IS DISTINCT FROM ARRAY[1, 1, 3]::bigint[]
       OR (SELECT array_agg(completed_rentals ORDER BY car_id)
           FROM car_category_ranking WHERE category_id = -3001)
          IS DISTINCT FROM ARRAY[1, 1, 0]::bigint[] THEN
        RAISE EXCEPTION 'Неверный рейтинг автомобилей';
    END IF;

    IF (SELECT array_agg(previous_rental_id ORDER BY start_date, rental_id)
        FROM client_rental_sequence WHERE client_id = -3001)
       IS DISTINCT FROM ARRAY[NULL, -3004, -3003]::integer[]
       OR (SELECT array_agg(days_since_previous_start ORDER BY start_date, rental_id)
           FROM client_rental_sequence WHERE client_id = -3001)
          IS DISTINCT FROM ARRAY[NULL, 0, 5]::integer[] THEN
        RAISE EXCEPTION 'Неверная последовательность договоров';
    END IF;

    IF (SELECT array_agg(contribution_pct ORDER BY rental_id)
        FROM client_rental_contributions WHERE client_id = -3001)
       IS DISTINCT FROM ARRAY[25, 75]::numeric[]
       OR (SELECT array_agg(client_total_cost ORDER BY rental_id)
           FROM client_rental_contributions WHERE client_id = -3001)
          IS DISTINCT FROM ARRAY[400, 400]::numeric[] THEN
        RAISE EXCEPTION 'Неверные суммы или доли договоров';
    END IF;
END
$$;

\echo '2.2. Лидеры контрольной категории.'
SELECT plate_number, completed_rentals
FROM car_category_ranking WHERE category_id = -3001 AND place = 1 ORDER BY car_id;

\echo '2.3. Изменение пробега через представление.'
UPDATE available_cars SET mileage = 125 WHERE car_id = -3001;
SELECT plate_number, mileage, status FROM cars WHERE car_id = -3001;

DO $$
BEGIN
    IF (SELECT mileage FROM cars WHERE car_id = -3001) IS DISTINCT FROM 125 THEN
        RAISE EXCEPTION 'Пробег не изменился в базовой таблице';
    END IF;

    BEGIN
        UPDATE available_cars SET status = 'maintenance' WHERE car_id = -3001;
        RAISE EXCEPTION 'UPDATE должен был нарушить WITH CHECK OPTION';
    EXCEPTION WHEN WITH_CHECK_OPTION_VIOLATION THEN
        RAISE NOTICE 'WITH CHECK OPTION отклонил UPDATE (SQLSTATE %)', SQLSTATE;
    END;
END
$$;

\echo '2.1. Карточка договора до завершения.'
SELECT rental_id, client_name, plate_number, city, status, actual_return_date
FROM rental_details WHERE rental_id = -3002;

REFRESH MATERIALIZED VIEW office_monthly_returns;

UPDATE rentals SET status = 'completed', actual_return_date = DATE '2026-01-09'
WHERE rental_id = -3002;

\echo '2.1. Карточка договора сразу после завершения.'
SELECT rental_id, client_name, plate_number, city, status, actual_return_date
FROM rental_details WHERE rental_id = -3002;

\echo '1.3. При нулевой общей стоимости доля равна NULL.'
SELECT rental_id, total_cost, client_total_cost, contribution_pct
FROM client_rental_contributions WHERE client_id = -3002;

\echo '3–4. Сводка до обновления.'
SELECT * FROM office_monthly_returns WHERE office_id = -3001;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM rental_details WHERE rental_id = -3002
                   AND status = 'completed' AND actual_return_date = DATE '2026-01-09')
       OR NOT EXISTS (SELECT 1 FROM client_rental_contributions WHERE rental_id = -3002
                      AND client_total_cost = 0 AND contribution_pct IS NULL) THEN
        RAISE EXCEPTION 'Обычное представление не показало ожидаемые данные';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM office_monthly_returns
                   WHERE office_id = -3001 AND return_month = DATE '2026-01-01'
                     AND completed_rentals = 2 AND rental_days = 5 AND total_contract_amount = 400) THEN
        RAISE EXCEPTION 'Сводка должна сохранять данные до обновления';
    END IF;
END
$$;

REFRESH MATERIALIZED VIEW office_monthly_returns;

\echo '3–4. Сводка после обновления.'
SELECT * FROM office_monthly_returns WHERE office_id = -3001;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM office_monthly_returns
                   WHERE office_id = -3001 AND return_month = DATE '2026-01-01'
                     AND completed_rentals = 3 AND rental_days = 6 AND total_contract_amount = 400) THEN
        RAISE EXCEPTION 'Сводка не пересчиталась после REFRESH';
    END IF;
END
$$;

ROLLBACK;
\echo 'Контрольные проверки ЛР3 пройдены.'

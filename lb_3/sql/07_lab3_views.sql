\set ON_ERROR_STOP on

BEGIN;

-- 2.1. Карточка договора для сотрудника проката.
CREATE OR REPLACE VIEW rental_details AS
SELECT r.rental_id, r.client_id, cl.full_name AS client_name,
       r.car_id, c.plate_number, c.brand, c.model,
       o.office_id, o.city, e.full_name AS employee_name,
       r.start_date, r.end_date, r.actual_return_date, r.total_cost, r.status
FROM rentals r
JOIN clients cl ON cl.client_id = r.client_id
JOIN cars c ON c.car_id = r.car_id
JOIN offices o ON o.office_id = c.office_id
JOIN employees e ON e.employee_id = r.employee_id;

-- 1.1 и 2.2. Место автомобиля в своей категории по числу завершённых аренд.
CREATE OR REPLACE VIEW car_category_ranking AS
WITH car_totals AS (
    SELECT c.car_id, c.plate_number, c.category_id, cat.name AS category_name,
           count(r.rental_id) AS completed_rentals
    FROM cars c
    JOIN car_categories cat ON cat.category_id = c.category_id
    LEFT JOIN rentals r ON r.car_id = c.car_id AND r.status = 'completed'
    GROUP BY c.car_id, cat.category_id
)
SELECT car_totals.*,
       rank() OVER (PARTITION BY category_id ORDER BY completed_rentals DESC) AS place
FROM car_totals;

-- 2.3. Редактирование автомобилей, допущенных к эксплуатации.
CREATE OR REPLACE VIEW available_cars AS
SELECT *
FROM cars
WHERE status = 'available'
WITH LOCAL CHECK OPTION;

-- 3. Сводка по офисам за календарный месяц фактического возврата.
CREATE MATERIALIZED VIEW IF NOT EXISTS office_monthly_returns AS
SELECT c.office_id, date_trunc('month', r.actual_return_date::timestamp)::date AS return_month,
       count(*) AS completed_rentals,
       sum(r.actual_return_date - r.start_date) AS rental_days,
       sum(r.total_cost) AS total_contract_amount
FROM rentals r
JOIN cars c ON c.car_id = r.car_id
WHERE r.status = 'completed'
GROUP BY c.office_id, date_trunc('month', r.actual_return_date::timestamp)::date;

CREATE UNIQUE INDEX IF NOT EXISTS office_monthly_returns_office_month_idx
    ON office_monthly_returns (office_id, return_month);

COMMIT;

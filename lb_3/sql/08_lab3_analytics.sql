\set ON_ERROR_STOP on

-- 1.1. Рейтинг машин внутри категории, в том числе машин без завершённых аренд.
SELECT *
FROM car_category_ranking
ORDER BY category_id, place, car_id;

-- 1.2. Интервал между датами начала последовательных неотменённых договоров клиента.
CREATE OR REPLACE TEMP VIEW client_rental_sequence AS
SELECT rental_id, client_id, start_date, previous_rental_id, previous_start_date,
       start_date - previous_start_date AS days_since_previous_start
FROM (
    SELECT rental_id, client_id, start_date,
           lag(rental_id) OVER client_history AS previous_rental_id,
           lag(start_date) OVER client_history AS previous_start_date
    FROM rentals
    WHERE status <> 'cancelled'
    WINDOW client_history AS (PARTITION BY client_id ORDER BY start_date, rental_id)
) AS history;

SELECT *
FROM client_rental_sequence
ORDER BY client_id, start_date, rental_id;

-- 1.3. Доля договора в общей стоимости завершённых договоров клиента.
CREATE OR REPLACE TEMP VIEW client_rental_contributions AS
SELECT rental_id, client_id, total_cost, client_total_cost,
       round(100 * total_cost / nullif(client_total_cost, 0), 2) AS contribution_pct
FROM (
    SELECT rental_id, client_id, total_cost,
           sum(total_cost) OVER (PARTITION BY client_id) AS client_total_cost
    FROM rentals
    WHERE status = 'completed'
) AS totals;

SELECT *
FROM client_rental_contributions
ORDER BY client_id, rental_id;

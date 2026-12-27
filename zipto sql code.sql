
DROP TABLE IF EXISTS public.cleaned_delivered_orders;

CREATE TABLE public.cleaned_delivered_orders (
    order_id VARCHAR(50),
    customer_id VARCHAR(50),
    store_id VARCHAR(50),
    rider_id VARCHAR(50),
    city VARCHAR(50),
    created_at TIMESTAMP,
    source_system VARCHAR(50),
    status VARCHAR(30),
    gmv NUMERIC(12,2),
    discount NUMERIC(12,2),
    delivery_fee NUMERIC(12,2),
    promo_code VARCHAR(100),
    promised_minutes INTEGER,
    delivered_minutes INTEGER,
    is_test BOOLEAN,
    created_at_ist TIMESTAMP,
    original_order_id VARCHAR(50),
    refunded_gmv NUMERIC(12,2),
    refund_count INTEGER,
    net_gmv NUMERIC(12,2),
    hour_x INTEGER,
    day_period VARCHAR(20),
    on_time BOOLEAN,
    delivery_hour INTEGER,
    hour_y INTEGER,
    rider_cost_per_order NUMERIC(12,2),
    net_revenue NUMERIC(12,2),
    cm_before_store NUMERIC(12,2)
);

SELECT COUNT(*) AS column_count
FROM information_schema.columns
WHERE table_schema = 'public'
AND table_name = 'cleaned_delivered_orders';

ALTER TABLE public.cleaned_delivered_orders
ALTER COLUMN delivered_minutes TYPE NUMERIC
USING delivered_minutes::NUMERIC;

ALTER TABLE public.cleaned_delivered_orders
ALTER COLUMN promised_minutes TYPE NUMERIC
USING promised_minutes::NUMERIC;

SELECT COUNT(*)
FROM public.cleaned_delivered_orders;

SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_name = 'cleaned_delivered_orders'
ORDER BY ordinal_position;

SELECT
    city,
    COUNT(*) AS delivered_orders,
    ROUND(SUM(gmv), 2) AS total_gmv,
    ROUND(SUM(net_gmv), 2) AS net_gmv
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
GROUP BY city
ORDER BY net_gmv DESC;

SELECT
    COUNT(*) AS total_orders,

    SUM(
        CASE
            WHEN EXTRACT(HOUR FROM created_at_ist) BETWEEN 0 AND 3
            THEN 1
            ELSE 0
        END
    ) AS night_orders,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN EXTRACT(HOUR FROM created_at_ist) BETWEEN 0 AND 3
                THEN 1
                ELSE 0
            END
        ) / COUNT(*),
        2
    ) AS night_order_share_percent

FROM public.cleaned_delivered_orders

WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00';

SELECT
    day_period,
    COUNT(*) AS total_orders,
    ROUND(AVG(gmv), 2) AS average_gmv,
    ROUND(AVG(net_gmv), 2) AS average_net_gmv

FROM public.cleaned_delivered_orders

WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'

GROUP BY day_period

ORDER BY day_period;

SELECT
    day_period,
    COUNT(*) AS total_orders,

    SUM(
        CASE
            WHEN on_time = TRUE THEN 1
            ELSE 0
        END
    ) AS on_time_orders,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN on_time = TRUE THEN 1
                ELSE 0
            END
        ) / COUNT(*),
        2
    ) AS on_time_percentage

FROM public.cleaned_delivered_orders

WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'

GROUP BY day_period
ORDER BY day_period;


SELECT
    day_period,
    COUNT(*) AS total_orders,

    ROUND(SUM(cm_before_store), 2)
        AS contribution_before_store_cost,

    CASE
        WHEN day_period = 'Night' THEN 2097600
        ELSE 0
    END AS night_store_fixed_cost,

    ROUND(
        SUM(cm_before_store)
        - CASE
            WHEN day_period = 'Night' THEN 2097600
            ELSE 0
          END,
        2
    ) AS final_contribution_margin,

    ROUND(
        (
            SUM(cm_before_store)
            - CASE
                WHEN day_period = 'Night' THEN 2097600
                ELSE 0
              END
        ) / COUNT(*),
        2
    ) AS contribution_margin_per_order

FROM public.cleaned_delivered_orders

WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'

GROUP BY day_period
ORDER BY day_period;


SELECT
    ROUND(SUM(cm_before_store), 2) AS stored_contribution,
    ROUND(SUM(net_revenue - rider_cost_per_order - 7), 2) AS recalculated_contribution,
    ROUND(
        SUM(cm_before_store - (net_revenue - rider_cost_per_order - 7)),
        2
    ) AS difference
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
  AND day_period = 'Night';


  SELECT
    ROUND(SUM(net_revenue), 2) AS total_net_revenue,
    ROUND(SUM(rider_cost_per_order), 2) AS total_rider_cost,
    COUNT(*) * 7 AS total_packaging_cost,
    ROUND(
        SUM(0.22 * (net_gmv - discount) + delivery_fee), 2
    ) AS recalculated_net_revenue,
    ROUND(SUM(cm_before_store), 2) AS stored_contribution,
    ROUND(
        SUM(net_revenue - (0.22 * (net_gmv - discount) + delivery_fee)), 2
    ) AS revenue_difference
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
  AND day_period = 'Night';


SELECT
    order_id,
    net_gmv,
    discount,
    delivery_fee,
    net_revenue,
    ROUND(
        0.22 * (net_gmv - discount) + delivery_fee, 2
    ) AS expected_net_revenue,
    cm_before_store,
    ROUND(
        net_revenue - rider_cost_per_order - 7, 2
    ) AS expected_contribution
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
  AND day_period = 'Night'
  AND (
      ABS(net_revenue -
          (0.22 * (net_gmv - discount) + delivery_fee)) > 0.001
      OR
      ABS(cm_before_store -
          (net_revenue - rider_cost_per_order - 7)) > 0.001
  )
ORDER BY order_id
LIMIT 20;



SELECT
    COUNT(*) AS total_night_orders,

    COUNT(*) FILTER (
        WHERE ABS(
            net_revenue -
            (0.22 * (net_gmv - discount) + delivery_fee)
        ) > 0.001
    ) AS revenue_mismatch_orders,

    COUNT(*) FILTER (
        WHERE ABS(
            cm_before_store -
            (net_revenue - rider_cost_per_order - 7)
        ) > 0.001
    ) AS contribution_mismatch_orders,

    ROUND(
        SUM(net_revenue -
            (0.22 * (net_gmv - discount) + delivery_fee)), 2
    ) AS total_revenue_difference,

    ROUND(
        SUM(cm_before_store -
            (net_revenue - rider_cost_per_order - 7)), 2
    ) AS total_contribution_difference

FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
  AND day_period = 'Night';



  SELECT
    order_id,
    net_gmv,
    discount,
    delivery_fee,
    net_revenue,
    0.22 * (net_gmv - discount) + delivery_fee
        AS exact_expected_revenue,
    net_revenue -
        (0.22 * (net_gmv - discount) + delivery_fee)
        AS exact_revenue_difference,
    cm_before_store,
    net_revenue - rider_cost_per_order - 7
        AS exact_expected_contribution
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
  AND day_period = 'Night'
  AND ABS(
      net_revenue -
      (0.22 * (net_gmv - discount) + delivery_fee)
  ) > 0.001
LIMIT 5;


SELECT
    day_period,
    COUNT(*) AS total_orders,
    ROUND(SUM(cm_before_store), 2) AS contribution_before_store,
    CASE
        WHEN day_period = 'Night' THEN 2097600
        ELSE 0
    END AS night_store_fixed_cost,
    ROUND(
        SUM(cm_before_store) -
        CASE WHEN day_period = 'Night' THEN 2097600 ELSE 0 END,
        2
    ) AS final_contribution_margin,
    ROUND(
        (
            SUM(cm_before_store) -
            CASE WHEN day_period = 'Night' THEN 2097600 ELSE 0 END
        ) / COUNT(*),
        2
    ) AS contribution_margin_per_order
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
GROUP BY day_period
ORDER BY day_period;


SELECT
    city,
    COUNT(*) AS night_orders,
    ROUND(SUM(cm_before_store), 2) AS contribution_before_store,
    524400 AS city_store_fixed_cost,
    ROUND(SUM(cm_before_store) - 524400, 2) AS final_contribution,
    ROUND(
        (SUM(cm_before_store) - 524400) / COUNT(*), 2
    ) AS contribution_margin_per_order
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
  AND day_period = 'Night'
GROUP BY city
ORDER BY contribution_margin_per_order ASC;



WITH customer_night_orders AS (
    SELECT
        customer_id,
        COUNT(*) AS night_order_count
    FROM public.cleaned_delivered_orders
    WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
      AND day_period = 'Night'
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS total_night_customers,
    COUNT(*) FILTER (
        WHERE night_order_count >= 2
    ) AS repeat_night_customers,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE night_order_count >= 2
        ) / COUNT(*),
        2
    ) AS night_repeat_rate_percentage
FROM customer_night_orders;




SELECT
    day_period,
    ROUND(SUM(gmv), 2) AS total_gmv,
    ROUND(ABS(SUM(refunded_gmv)), 2) AS refunded_gmv,
    ROUND(
        100.0 * ABS(SUM(refunded_gmv)) / NULLIF(SUM(gmv), 0),
        2
    ) AS refund_rate_percentage
FROM public.cleaned_delivered_orders
WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
GROUP BY day_period
ORDER BY day_period;



CREATE TABLE public.experiment_assignment (
    customer_id VARCHAR(50),
    experiment_group VARCHAR(50),
    assigned_at TIMESTAMP
);

SELECT COUNT(*) AS total_rows
FROM public.experiment_assignment;


SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'experiment_assignment'
ORDER BY ordinal_position;


SELECT COUNT(*) AS total_rows
FROM public.experiment_assignment;

SELECT
    experiment_group,
    COUNT(*) AS assigned_users
FROM public.experiment_assignment
GROUP BY experiment_group
ORDER BY experiment_group;


WITH night_orders AS (
    SELECT
        customer_id,
        COUNT(*) AS night_order_count
    FROM public.cleaned_delivered_orders
    WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
      AND day_period = 'Night'
    GROUP BY customer_id
),
group_results AS (
    SELECT
        ea.experiment_group,
        COUNT(*) AS assigned_users,
        SUM(COALESCE(no.night_order_count, 0)) AS total_night_orders
    FROM public.experiment_assignment ea
    LEFT JOIN night_orders no
        ON ea.customer_id = no.customer_id
    GROUP BY ea.experiment_group
)
SELECT
    experiment_group,
    assigned_users,
    total_night_orders,
    ROUND(
        total_night_orders::numeric / assigned_users,
        4
    ) AS night_orders_per_assigned_user
FROM group_results
ORDER BY experiment_group;




WITH night_orders AS (
    SELECT customer_id, COUNT(*) AS night_order_count
    FROM public.cleaned_delivered_orders
    WHERE created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
      AND day_period = 'Night'
    GROUP BY customer_id
),
group_results AS (
    SELECT
        ea.experiment_group,
        COUNT(*) AS assigned_users,
        SUM(COALESCE(no.night_order_count, 0)) AS total_night_orders
    FROM public.experiment_assignment ea
    LEFT JOIN night_orders no
        ON ea.customer_id = no.customer_id
    GROUP BY ea.experiment_group
),
rates AS (
    SELECT
        MAX(CASE WHEN experiment_group = 'control'
            THEN total_night_orders::numeric / assigned_users END) AS control_rate,
        MAX(CASE WHEN experiment_group = 'free_delivery'
            THEN total_night_orders::numeric / assigned_users END) AS free_delivery_rate
    FROM group_results
)
SELECT
    ROUND(control_rate, 4) AS control_orders_per_user,
    ROUND(free_delivery_rate, 4) AS free_delivery_orders_per_user,
    ROUND(
        100 * (free_delivery_rate - control_rate)
        / NULLIF(control_rate, 0), 2
    ) AS lift_percentage
FROM rates;
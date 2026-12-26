USE RestaurantOperations;
GO

-- ================================================
-- Simple Queries / Data Exploration & Overview
-- ================================================

-- 1. View all restaurants and branches
SELECT
    r.name AS restaurant_name,
    b.branch_name,
    b.city,
    b.province,
    b.opened_date
FROM restaurants r
JOIN branches b
    ON r.restaurant_id = b.restaurant_id
ORDER BY
    r.name,
    b.branch_name;

-- 2. Orders simulated across 6 months
SELECT
    FORMAT(order_date, 'MM-yyyy') AS order_month,
    COUNT(*) AS total_orders,
    SUM(gross_amount) AS total_gross_sales
FROM orders
GROUP BY
    FORMAT(order_date, 'MM-yyyy')
ORDER BY
    order_month;

-- 3. Total sales by platform
SELECT
    p.platform_name,
    COUNT(o.order_id) AS total_orders,
    SUM(o.gross_amount) AS total_sales
FROM orders o
JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id
JOIN platforms p
    ON bpa.platform_id = p.platform_id
GROUP BY
    p.platform_name
ORDER BY
    total_sales DESC;

-- 4. Completed vs cancelled vs refunded orders
SELECT
    order_status,
    COUNT(*) AS number_of_orders,
    SUM(gross_amount) AS total_amount
FROM orders
GROUP BY
    order_status
ORDER BY
    number_of_orders DESC;

-- =====================================================
-- Intermediate Queries / Business Analysis & Insights
-- =====================================================

-- 1. Monthly sales by restaurant
SELECT
    r.name AS restaurant_name,
    FORMAT(o.order_date, 'MM-yyyy') AS order_month,
    COUNT(o.order_id) AS total_orders,
    SUM(o.gross_amount) AS gross_sales,
    AVG(o.gross_amount) AS average_order_value
FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN branches b
    ON bpa.branch_id = b.branch_id

JOIN restaurants r
    ON b.restaurant_id = r.restaurant_id

GROUP BY
    r.name,
    FORMAT(o.order_date, 'MM-yyyy')

ORDER BY
    r.name,
    order_month;

-- 2. Calculate expected commission
SELECT
    p.platform_name,

    COUNT(o.order_id) AS total_orders,

    SUM(o.gross_amount) AS gross_sales,

    bpa.commission_rate,

    SUM(o.gross_amount * bpa.commission_rate)
        AS expected_commission

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN platforms p
    ON bpa.platform_id = p.platform_id

GROUP BY
    p.platform_name,
    bpa.commission_rate

ORDER BY
    expected_commission DESC;

-- 3. Calculate expected net payout
SELECT

    o.order_id,

    p.platform_name,

    o.gross_amount,

    bpa.commission_rate,

    bpa.marketing_fee_rate,

    o.gross_amount * bpa.commission_rate
        AS expected_commission,

    o.gross_amount * bpa.marketing_fee_rate
        AS expected_marketing_fee,

    o.gross_amount

        -
        (
            o.gross_amount * bpa.commission_rate
        )

        -
        (
            o.gross_amount * bpa.marketing_fee_rate
        )

        AS expected_net_payout

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN platforms p
    ON bpa.platform_id = p.platform_id

ORDER BY
    o.order_id;

-- 4. Find duplicate orders
SELECT
    platform_order_ref,
    COUNT(*) AS duplicate_count,
    MIN(order_date) AS first_order_date,
    MAX(order_date) AS last_order_date,
    SUM(gross_amount) AS total_duplicate_value
FROM orders
GROUP BY
    platform_order_ref
HAVING COUNT(*) > 1
ORDER BY
    duplicate_count DESC;

-- 5. Find orders with no payout
SELECT

    o.order_id,

    o.platform_order_ref,

    o.order_date,

    o.gross_amount,

    p.platform_name

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN platforms p
    ON bpa.platform_id = p.platform_id

LEFT JOIN payout_order_lines pol
    ON o.order_id = pol.order_id

WHERE pol.order_id IS NULL

AND o.order_status = 'Completed'

ORDER BY
    o.order_date;

-- =================================================================
-- Complex Queries / Advanced Reconciliation & Variance Analysis
-- =================================================================

-- 1. Full order level reconciliation
WITH OrderReconciliation AS
(
    SELECT

        o.order_id,

        o.platform_order_ref,

        o.order_date,

        o.order_status,

        p.platform_name,

        r.name AS restaurant_name,

        b.branch_name,

        o.gross_amount,

        bpa.commission_rate,

        bpa.marketing_fee_rate,

        o.gross_amount
            * bpa.commission_rate
            AS expected_commission,

        o.gross_amount
            * bpa.marketing_fee_rate
            AS expected_marketing_fee,

        o.gross_amount
            -
            (
                o.gross_amount * bpa.commission_rate
            )
            -
            (
                o.gross_amount * bpa.marketing_fee_rate 
            )
            AS expected_payout,

        pol.line_amount AS actual_payout

    FROM orders o

    JOIN branch_platform_accounts bpa
        ON o.account_id = bpa.account_id

    JOIN platforms p
        ON bpa.platform_id = p.platform_id

    JOIN branches b
        ON bpa.branch_id = b.branch_id

    JOIN restaurants r
        ON b.restaurant_id = r.restaurant_id

    LEFT JOIN payout_order_lines pol
        ON o.order_id = pol.order_id
)

SELECT

    order_id,

    platform_order_ref,

    order_date,

    restaurant_name,

    branch_name,

    platform_name,

    gross_amount,

    expected_commission,

    expected_marketing_fee,

    expected_payout,

    actual_payout,

    expected_payout
        -
        ISNULL(actual_payout, 0)
        AS variance,

    CASE

        WHEN actual_payout IS NULL
            THEN 'Missing Payout'

        WHEN ABS(
            expected_payout
            - actual_payout
        ) > 0.01
            THEN 'Variance Detected'

        ELSE 'Matched'

    END AS reconciliation_status

FROM OrderReconciliation

ORDER BY
    ABS(
        expected_payout
        - ISNULL(actual_payout, 0)
    ) DESC;

-- 2. Flag all four discrepancy types
WITH DuplicateOrders AS
(
    SELECT
        platform_order_ref
    FROM orders
    GROUP BY
        platform_order_ref
    HAVING COUNT(*) > 1
),

Reconciliation AS
(
    SELECT

        o.order_id,

        o.platform_order_ref,

        o.order_status,

        o.gross_amount,

        bpa.commission_rate,

        bpa.marketing_fee_rate,

        o.gross_amount * bpa.commission_rate
            AS expected_commission,

        o.gross_amount
            -
            (
                o.gross_amount * bpa.commission_rate
            )
            -
            ( 
                o.gross_amount * bpa.marketing_fee_rate
            )
            AS expected_payout,

        pol.line_amount AS actual_payout,

        pr.pos_captured_amount

    FROM orders o

    JOIN branch_platform_accounts bpa
        ON o.account_id = bpa.account_id

    LEFT JOIN payout_order_lines pol
        ON o.order_id = pol.order_id

    LEFT JOIN pos_records pr
        ON o.order_id = pr.order_id
)

SELECT

    order_id,

    platform_order_ref,

    gross_amount,

    expected_commission,

    expected_payout,

    actual_payout,

    CASE

        /* 1. DUPLICATE */

        WHEN platform_order_ref IN
        (
            SELECT platform_order_ref
            FROM DuplicateOrders
        )
        THEN 'Duplicate Detection'


        /* 2. MISSING PAYOUT */

        WHEN actual_payout IS NULL
             AND order_status = 'Completed'
        THEN 'Missing Payout'


        /* 3. REFUND MISMATCH */

        WHEN order_status = 'Refunded'
             AND ABS(
                 ISNULL(pos_captured_amount, 0)
                 - ISNULL(actual_payout, 0)
             ) > 0.01
        THEN 'Refund Mismatch'


        /* 4. OTHER PAYOUT VARIANCE */

        WHEN ABS(
            expected_payout
            - ISNULL(actual_payout, 0)
        ) > 0.01
        THEN 'Payout Variance'


        ELSE 'No Discrepancy'

    END AS discrepancy_type,

    CASE

        WHEN actual_payout IS NULL
            THEN expected_payout

        ELSE
            expected_payout - actual_payout

    END AS variance_amount

FROM Reconciliation

WHERE

    platform_order_ref IN
    (
        SELECT platform_order_ref
        FROM DuplicateOrders
    )

    OR
    actual_payout IS NULL

    OR
    order_status = 'Refunded'

    OR
    ABS(
        expected_payout
        - ISNULL(actual_payout, 0)
    ) > 0.01

ORDER BY
    ABS(
        expected_payout
        - ISNULL(actual_payout, 0)
    ) DESC;

-- 3. Total variance identified
WITH Reconciliation AS
(
    SELECT

        o.order_id,

        o.gross_amount,

        bpa.commission_rate,

        bpa.marketing_fee_rate,

        o.gross_amount
            -
            (
                o.gross_amount * bpa.commission_rate
            )
            -
            (
                o.gross_amount * bpa.marketing_fee_rate
            )
            AS expected_payout,

        pol.line_amount AS actual_payout

    FROM orders o

    JOIN branch_platform_accounts bpa
        ON o.account_id = bpa.account_id

    LEFT JOIN payout_order_lines pol
        ON o.order_id = pol.order_id
),

VarianceCalculation AS
(
    SELECT

        order_id,

        expected_payout,

        actual_payout,

        expected_payout
            -
            ISNULL(actual_payout, 0)
            AS variance

    FROM Reconciliation
)

SELECT

    COUNT(*) AS orders_reviewed,

    SUM(
        CASE
            WHEN ABS(variance) > 0.01
            THEN 1
            ELSE 0
        END
    ) AS orders_with_variance,

    SUM(
        ABS(variance)
    ) AS total_variance_identified,

    AVG(
        ABS(variance)
    ) AS average_variance,

    MAX(
        ABS(variance)
    ) AS largest_variance

FROM VarianceCalculation;

-- 4. Variance by month
WITH MonthlyReconciliation AS
(
    SELECT

        FORMAT(o.order_date, 'MM-yyyy') AS order_month,

        o.order_id,

        o.gross_amount,

        o.gross_amount
            -
            (
                o.gross_amount * bpa.commission_rate
            )
            -
            (
                o.gross_amount * bpa.marketing_fee_rate
            )
            AS expected_payout,

        pol.line_amount AS actual_payout

    FROM orders o

    JOIN branch_platform_accounts bpa
        ON o.account_id = bpa.account_id

    LEFT JOIN payout_order_lines pol
        ON o.order_id = pol.order_id
)

SELECT

    order_month,

    COUNT(order_id) AS total_orders,

    SUM(gross_amount) AS gross_sales,

    SUM(
        expected_payout
    ) AS expected_payout,

    SUM(
        ISNULL(actual_payout, 0)
    ) AS actual_payout,

    SUM(
        expected_payout
        - ISNULL(actual_payout, 0)
    ) AS total_variance,

    SUM(
        CASE
            WHEN ABS(
                expected_payout
                - ISNULL(actual_payout, 0)
            ) > 0.01
            THEN 1
            ELSE 0
        END
    ) AS orders_with_variance

FROM MonthlyReconciliation

GROUP BY
    order_month

ORDER BY
    order_month;

-- 5. Discrepancy summary
SELECT

    discrepancy_type,

    COUNT(*) AS number_of_discrepancies,

    SUM(
        ABS(variance_amount)
    ) AS total_variance,

    AVG(
        ABS(variance_amount)
    ) AS average_variance,

    MAX(
        ABS(variance_amount)
    ) AS largest_variance

FROM discrepancies

GROUP BY
    discrepancy_type

ORDER BY
    total_variance DESC;

-- 6. Executive reconciliation dashboard query
SELECT

    COUNT(DISTINCT o.order_id)
        AS total_orders,

    COUNT(
        DISTINCT CASE
            WHEN o.order_status = 'Completed'
            THEN o.order_id
        END
    )
        AS completed_orders,

    COUNT(
        DISTINCT CASE
            WHEN o.order_status = 'Refunded'
            THEN o.order_id
        END
    )
        AS refunded_orders,

    SUM(o.gross_amount)
        AS total_gross_sales,

    AVG(o.gross_amount)
        AS average_order_value,

    COUNT(DISTINCT d.discrepancy_id)
        AS total_discrepancies,

    SUM(
        ABS(d.variance_amount)
    )
        AS total_variance_identified

FROM orders o

LEFT JOIN discrepancies d
    ON o.order_id = d.order_id;
-- ==================================
-- First Step: Create the database
-- ==================================
CREATE DATABASE RestaurantOperations;
GO

USE RestaurantOperations;
GO

-- ================================
-- Second Step: Create the tables
-- ================================
-- 1. PARENT TABLES
CREATE TABLE restaurants (
    restaurant_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    registration_no VARCHAR(50),
    contact_email VARCHAR(100),
    contact_phone VARCHAR(50)
);

CREATE TABLE platforms (
    platform_id INT PRIMARY KEY,
    platform_name VARCHAR(100) NOT NULL,
    base_commission_rate DECIMAL(5, 4),
    marketing_fee_rate DECIMAL(5, 4)
);

-- 2. BRANCH & MENU TABLES (1:M from Restaurants)
CREATE TABLE branches (
    branch_id INT PRIMARY KEY,
    restaurant_id INT NOT NULL,
    branch_name VARCHAR(100) NOT NULL,
    address VARCHAR(255),
    city VARCHAR(100),
    province VARCHAR(100),
    opened_date DATE,
    CONSTRAINT FK_branches_restaurants FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id)
);

CREATE TABLE menu_items (
    menu_item_id INT PRIMARY KEY,
    restaurant_id INT NOT NULL,
    item_name VARCHAR(100) NOT NULL,
    category VARCHAR(50),
    base_price DECIMAL(10, 2),
    CONSTRAINT FK_menu_items_restaurants FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id)
);

-- 3. 1:1 POS SYSTEMS & M:M BRIDGING TABLE (Branches <-> Platforms)
CREATE TABLE pos_systems (
    pos_system_id INT PRIMARY KEY,
    branch_id INT NOT NULL UNIQUE, -- Unique constraint guarantees 1:1 relationship
    pos_provider VARCHAR(50),
    terminal_id VARCHAR(50),
    installed_date DATE,
    CONSTRAINT FK_pos_systems_branches FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
);

CREATE TABLE branch_platform_accounts (
    account_id INT PRIMARY KEY,
    branch_id INT NOT NULL,
    platform_id INT NOT NULL,
    merchant_account_no VARCHAR(50),
    commission_rate DECIMAL(5, 4),
    marketing_fee_rate DECIMAL(5, 4),
    signup_date DATE,
    CONSTRAINT FK_bpa_branches FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    CONSTRAINT FK_bpa_platforms FOREIGN KEY (platform_id) REFERENCES platforms(platform_id)
);

-- 4. CORE TRANSACTIONS
CREATE TABLE orders (
    order_id INT PRIMARY KEY,
    account_id INT NOT NULL,
    platform_order_ref VARCHAR(50),
    order_date DATETIME,
    order_status VARCHAR(50),
    gross_amount DECIMAL(10, 2),
    customer_type VARCHAR(50),
    CONSTRAINT FK_orders_bpa FOREIGN KEY (account_id) REFERENCES branch_platform_accounts(account_id)
);

CREATE TABLE invoices (
    invoice_id INT PRIMARY KEY,
    account_id INT NOT NULL,
    invoice_number VARCHAR(50),
    invoice_date DATE,
    period_start DATE,
    period_end DATE,
    invoice_total DECIMAL(10, 2),
    CONSTRAINT FK_invoices_bpa FOREIGN KEY (account_id) REFERENCES branch_platform_accounts(account_id)
);

CREATE TABLE payout_statements (
    payout_statement_id INT PRIMARY KEY,
    account_id INT NOT NULL,
    period_start DATE,
    period_end DATE,
    payout_date DATE,
    gross_sales DECIMAL(10, 2),
    total_commission DECIMAL(10, 2),
    total_marketing_fee DECIMAL(10, 2),
    total_adjustments DECIMAL(10, 2),
    net_payout DECIMAL(10, 2),
    bank_deposit_amount DECIMAL(10, 2),
    CONSTRAINT FK_payout_statements_bpa FOREIGN KEY (account_id) REFERENCES branch_platform_accounts(account_id)
);

-- 5. TRANSACTION DETAILS & RECONCILIATION
CREATE TABLE pos_records (
    pos_record_id INT PRIMARY KEY,
    order_id INT NOT NULL UNIQUE, -- Unique constraint guarantees 1:1 relationship with orders
    pos_transaction_id VARCHAR(50),
    pos_captured_amount DECIMAL(10, 2),
    pos_timestamp DATETIME,
    CONSTRAINT FK_pos_records_orders FOREIGN KEY (order_id) REFERENCES orders(order_id)
);

-- Bridging Table for Orders <-> Menu Items (M:M)
CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY,
    order_id INT NOT NULL,
    menu_item_id INT NOT NULL,
    quantity INT,
    unit_price DECIMAL(10, 2),
    line_total DECIMAL(10, 2),
    CONSTRAINT FK_order_items_orders FOREIGN KEY (order_id) REFERENCES orders(order_id),
    CONSTRAINT FK_order_items_menu_items FOREIGN KEY (menu_item_id) REFERENCES menu_items(menu_item_id)
);

CREATE TABLE invoice_line_items (
    invoice_line_item_id INT PRIMARY KEY,
    invoice_id INT NOT NULL,
    expense_type VARCHAR(50),
    description VARCHAR(255),
    amount DECIMAL(10, 2),
    CONSTRAINT FK_invoice_line_items_invoices FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id)
);

CREATE TABLE payout_order_lines (
    payout_order_line_id INT PRIMARY KEY,
    payout_statement_id INT NOT NULL,
    order_id INT NOT NULL,
    line_amount DECIMAL(10, 2),
    line_type VARCHAR(50),
    notes VARCHAR(255) NULL,
    CONSTRAINT FK_payout_order_lines_statements FOREIGN KEY (payout_statement_id) REFERENCES payout_statements(payout_statement_id),
    CONSTRAINT FK_payout_order_lines_orders FOREIGN KEY (order_id) REFERENCES orders(order_id)
);

CREATE TABLE discrepancies (
    discrepancy_id INT PRIMARY KEY,
    order_id INT NOT NULL,
    payout_statement_id INT NOT NULL,
    discrepancy_type VARCHAR(50),
    expected_amount DECIMAL(10, 2),
    actual_amount DECIMAL(10, 2),
    variance_amount DECIMAL(10, 2),
    status VARCHAR(50),
    notes VARCHAR(MAX),
    CONSTRAINT FK_discrepancies_orders FOREIGN KEY (order_id) REFERENCES orders(order_id),
    CONSTRAINT FK_discrepancies_payout_statements FOREIGN KEY (payout_statement_id) REFERENCES payout_statements(payout_statement_id)
);

-- =========================================
-- Third Step: Insert values in the tables
-- =========================================
/* =========================================================
   RESTAURANT PLATFORM RECONCILIATION PROJECT
   MS SQL SERVER - TEST DATA GENERATION
   =========================================================

   DATA PERIOD:
   01 January 2026 - 30 June 2026

   DISCREPANCIES:
   1. Overcharged Commission
   2. Missing Payout
   3. Refund Mismatch
   4. Duplicate Detection

   ========================================================= */


/* =========================================================
   1. RESTAURANTS
   ========================================================= */

INSERT INTO restaurants
(
    restaurant_id,
    name,
    registration_no,
    contact_email,
    contact_phone
)
VALUES
(
    1,
    'Urban Grill',
    'REG-UG-001',
    'accounts@urbangrill.co.za',
    '011-555-1001'
),
(
    2,
    'Spice Route Kitchen',
    'REG-SR-002',
    'finance@spiceroute.co.za',
    '011-555-1002'
),
(
    3,
    'The Pasta House',
    'REG-PH-003',
    'accounts@pastahouse.co.za',
    '011-555-1003'
),
(
    4,
    'Burger Junction',
    'REG-BJ-004',
    'finance@burgerjunction.co.za',
    '011-555-1004'
),
(
    5,
    'Cafe Aroma',
    'REG-CA-005',
    'accounts@cafearoma.co.za',
    '011-555-1005'
);


/* =========================================================
   2. PLATFORMS
   ========================================================= */

INSERT INTO platforms
(
    platform_id,
    platform_name,
    base_commission_rate,
    marketing_fee_rate
)
VALUES
(
    1,
    'Uber Eats',
    0.3000,
    0.0500
),
(
    2,
    'Mr D Food',
    0.2500,
    0.0400
),
(
    3,
    'Bolt Food',
    0.2800,
    0.0300
);


/* =========================================================
   3. BRANCHES
   ========================================================= */

INSERT INTO branches
(
    branch_id,
    restaurant_id,
    branch_name,
    address,
    city,
    province,
    opened_date
)
VALUES
(1, 1, 'Urban Grill Sandton',
 '45 Rivonia Road',
 'Johannesburg',
 'Gauteng',
 '2023-03-15'),

(2, 1, 'Urban Grill Rosebank',
 '12 Oxford Road',
 'Johannesburg',
 'Gauteng',
 '2023-08-01'),

(3, 2, 'Spice Route Sandton',
 '78 Grayston Drive',
 'Johannesburg',
 'Gauteng',
 '2022-06-10'),

(4, 2, 'Spice Route Midrand',
 '21 New Road',
 'Midrand',
 'Gauteng',
 '2024-01-20'),

(5, 3, 'Pasta House Fourways',
 '33 William Nicol Drive',
 'Johannesburg',
 'Gauteng',
 '2022-09-12'),

(6, 3, 'Pasta House Bedfordview',
 '9 Van Buuren Road',
 'Johannesburg',
 'Gauteng',
 '2023-05-05'),

(7, 4, 'Burger Junction Sandton',
 '101 Sandton Drive',
 'Johannesburg',
 'Gauteng',
 '2024-02-14'),

(8, 4, 'Burger Junction Randburg',
 '56 Republic Road',
 'Johannesburg',
 'Gauteng',
 '2024-04-18'),

(9, 5, 'Cafe Aroma Rosebank',
 '25 Tyrwhitt Avenue',
 'Johannesburg',
 'Gauteng',
 '2021-11-01'),

(10, 5, 'Cafe Aroma Melrose',
 '14 Corlett Drive',
 'Johannesburg',
 'Gauteng',
 '2022-02-15');


/* =========================================================
   4. MENU ITEMS
   ========================================================= */

INSERT INTO menu_items
(
    menu_item_id,
    restaurant_id,
    item_name,
    category,
    base_price
)
VALUES
(1, 1, 'Classic Beef Burger', 'Burgers', 95.00),
(2, 1, 'Chicken Burger', 'Burgers', 89.00),
(3, 1, 'Rump Steak', 'Mains', 165.00),
(4, 1, 'Chicken Wings', 'Starters', 85.00),
(5, 1, 'Chips', 'Sides', 35.00),
(6, 1, 'Chocolate Brownie', 'Dessert', 45.00),

(7, 2, 'Butter Chicken', 'Curry', 125.00),
(8, 2, 'Chicken Biryani', 'Rice', 110.00),
(9, 2, 'Lamb Curry', 'Curry', 145.00),
(10, 2, 'Paneer Tikka', 'Vegetarian', 105.00),
(11, 2, 'Garlic Naan', 'Sides', 32.00),
(12, 2, 'Gulab Jamun', 'Dessert', 40.00),

(13, 3, 'Chicken Alfredo', 'Pasta', 120.00),
(14, 3, 'Spaghetti Bolognese', 'Pasta', 115.00),
(15, 3, 'Penne Arrabbiata', 'Pasta', 100.00),
(16, 3, 'Lasagne', 'Pasta', 130.00),
(17, 3, 'Garlic Bread', 'Sides', 38.00),
(18, 3, 'Tiramisu', 'Dessert', 55.00),

(19, 4, 'Junction Burger', 'Burgers', 105.00),
(20, 4, 'Double Cheeseburger', 'Burgers', 135.00),
(21, 4, 'Crispy Chicken Burger', 'Burgers', 99.00),
(22, 4, 'Loaded Fries', 'Sides', 65.00),
(23, 4, 'Chicken Nuggets', 'Sides', 70.00),
(24, 4, 'Milkshake', 'Drinks', 55.00),

(25, 5, 'Cappuccino', 'Coffee', 38.00),
(26, 5, 'Latte', 'Coffee', 42.00),
(27, 5, 'Chicken Sandwich', 'Sandwiches', 75.00),
(28, 5, 'Avocado Toast', 'Breakfast', 68.00),
(29, 5, 'Blueberry Muffin', 'Bakery', 35.00),
(30, 5, 'Cheesecake', 'Dessert', 55.00);


/* =========================================================
   5. POS SYSTEMS
   ========================================================= */

INSERT INTO pos_systems
(
    pos_system_id,
    branch_id,
    pos_provider,
    terminal_id,
    installed_date
)
VALUES
(1, 1, 'Aloha', 'ALO-UGS-001', '2023-03-20'),
(2, 2, 'Aloha', 'ALO-UGR-002', '2023-08-05'),
(3, 3, 'Lightspeed', 'LS-SRS-003', '2022-06-15'),
(4, 4, 'Lightspeed', 'LS-SRM-004', '2024-01-25'),
(5, 5, 'Oracle MICROS', 'MIC-PHF-005', '2022-09-17'),
(6, 6, 'Oracle MICROS', 'MIC-PHB-006', '2023-05-10'),
(7, 7, 'Toast', 'TOA-BJS-007', '2024-02-20'),
(8, 8, 'Toast', 'TOA-BJR-008', '2024-04-22'),
(9, 9, 'Square', 'SQR-CAR-009', '2021-11-05'),
(10, 10, 'Square', 'SQR-CAM-010', '2022-02-20');


/* =========================================================
   6. BRANCH PLATFORM ACCOUNTS
   ========================================================= */

INSERT INTO branch_platform_accounts
(
    account_id,
    branch_id,
    platform_id,
    merchant_account_no,
    commission_rate,
    marketing_fee_rate,
    signup_date
)
VALUES
(1, 1, 1, 'UE-UGS-001', 0.3000, 0.0500, '2023-04-01'),
(2, 1, 2, 'MD-UGS-001', 0.2500, 0.0400, '2023-04-15'),

(3, 2, 1, 'UE-UGR-002', 0.3000, 0.0500, '2023-09-01'),
(4, 2, 3, 'BF-UGR-002', 0.2800, 0.0300, '2023-09-15'),

(5, 3, 1, 'UE-SRS-003', 0.3000, 0.0500, '2022-07-01'),
(6, 3, 2, 'MD-SRS-003', 0.2500, 0.0400, '2022-07-15'),

(7, 4, 1, 'UE-SRM-004', 0.3000, 0.0500, '2024-02-01'),
(8, 4, 3, 'BF-SRM-004', 0.2800, 0.0300, '2024-02-15'),

(9, 5, 1, 'UE-PHF-005', 0.3000, 0.0500, '2022-10-01'),
(10, 5, 2, 'MD-PHF-005', 0.2500, 0.0400, '2022-10-15'),

(11, 6, 1, 'UE-PHB-006', 0.3000, 0.0500, '2023-06-01'),
(12, 6, 3, 'BF-PHB-006', 0.2800, 0.0300, '2023-06-15'),

(13, 7, 1, 'UE-BJS-007', 0.3000, 0.0500, '2024-03-01'),
(14, 7, 2, 'MD-BJS-007', 0.2500, 0.0400, '2024-03-15'),

(15, 8, 1, 'UE-BJR-008', 0.3000, 0.0500, '2024-05-01'),
(16, 8, 3, 'BF-BJR-008', 0.2800, 0.0300, '2024-05-15'),

(17, 9, 1, 'UE-CAR-009', 0.3000, 0.0500, '2021-12-01'),
(18, 9, 2, 'MD-CAR-009', 0.2500, 0.0400, '2021-12-15'),

(19, 10, 1, 'UE-CAM-010', 0.3000, 0.0500, '2022-03-01'),
(20, 10, 3, 'BF-CAM-010', 0.2800, 0.0300, '2022-03-15');


/* =========================================================
   7. GENERATE ORDERS
   ========================================================= */
DECLARE @NumberOfOrders INT = 300;
DECLARE @StartDate DATE = '2026-01-01';
DECLARE @EndDate DATE = '2026-06-30';
DECLARE @RefundMismatchOrderID INT = 200;

;WITH Numbers AS
(
    SELECT TOP (@NumberOfOrders)
        ROW_NUMBER() OVER
        (
            ORDER BY (SELECT NULL)
        ) AS n
    FROM sys.objects a
    CROSS JOIN sys.objects b
)
INSERT INTO orders
(
    order_id,
    account_id,
    platform_order_ref,
    order_date,
    order_status,
    gross_amount,
    customer_type
)
SELECT
    n,

    ((n - 1) % 20) + 1,

    CONCAT(
        'ORD-',
        RIGHT(
            '000000' + CAST(n AS VARCHAR(6)),
            6
        )
    ),

    DATEADD
    (
        MINUTE,
        (n * 47) % 1440,

        DATEADD
        (
            DAY,
            (n - 1) %
            (
                DATEDIFF
                (
                    DAY,
                    @StartDate,
                    @EndDate
                ) + 1
            ),

            CAST(@StartDate AS DATETIME)
        )
    ),

    CASE

        WHEN n = @RefundMismatchOrderID
            THEN 'Refunded'

        WHEN n % 37 = 0
            THEN 'Cancelled'

        ELSE 'Completed'

    END,

    CAST
    (
        80 + ((n * 37) % 220)
        AS DECIMAL(10,2)
    ),

    CASE

        WHEN n % 5 = 0
            THEN 'Returning'

        WHEN n % 3 = 0
            THEN 'New'

        ELSE 'Regular'

    END

FROM Numbers;


/* =========================================================
   8. CREATE INTENTIONAL DUPLICATE
   ========================================================= */
DECLARE @DuplicateOrderID1 INT = 250;
DECLARE @DuplicateOrderID2 INT = 251;

UPDATE orders
SET platform_order_ref = 'ORD-DUPLICATE-001'
WHERE order_id IN
(
    @DuplicateOrderID1,
	@DuplicateOrderID2
);


/* =========================================================
   9. POS RECORDS
   ========================================================= */
DECLARE @RefundMismatchOrderID INT = 200;

INSERT INTO pos_records
(
    pos_record_id,
    order_id,
    pos_transaction_id,
    pos_captured_amount,
    pos_timestamp
)
SELECT

    order_id,

    order_id,

    CONCAT(
        'POS-',
        RIGHT(
            '000000' + CAST(order_id AS VARCHAR(6)),
            6
        )
    ),

    CASE

        WHEN order_id = @RefundMismatchOrderID
            THEN gross_amount + 50.00

        ELSE gross_amount

    END,

    order_date

FROM orders;


/* =========================================================
   10. ORDER ITEMS
   ========================================================= */

INSERT INTO order_items
(
    order_item_id,
    order_id,
    menu_item_id,
    quantity,
    unit_price,
    line_total
)
SELECT

    (o.order_id * 2) + 1,

    o.order_id,

    CASE

        WHEN b.restaurant_id = 1
            THEN ((o.order_id + 1) % 6) + 1

        WHEN b.restaurant_id = 2
            THEN ((o.order_id + 1) % 6) + 7

        WHEN b.restaurant_id = 3
            THEN ((o.order_id + 1) % 6) + 13

        WHEN b.restaurant_id = 4
            THEN ((o.order_id + 1) % 6) + 19

        WHEN b.restaurant_id = 5
            THEN ((o.order_id + 1) % 6) + 25

    END,

    1,

    mi.base_price,

    mi.base_price

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN branches b
    ON bpa.branch_id = b.branch_id

JOIN menu_items mi
    ON mi.restaurant_id = b.restaurant_id

    AND mi.menu_item_id =

        CASE

            WHEN b.restaurant_id = 1
                THEN ((o.order_id + 1) % 6) + 1

            WHEN b.restaurant_id = 2
                THEN ((o.order_id + 1) % 6) + 7

            WHEN b.restaurant_id = 3
                THEN ((o.order_id + 1) % 6) + 13

            WHEN b.restaurant_id = 4
                THEN ((o.order_id + 1) % 6) + 19

            WHEN b.restaurant_id = 5
                THEN ((o.order_id + 1) % 6) + 25

        END;


/* =========================================================
   SECOND ITEM FOR EVERY SECOND ORDER
   ========================================================= */

INSERT INTO order_items
(
    order_item_id,
    order_id,
    menu_item_id,
    quantity,
    unit_price,
    line_total
)
SELECT

    (o.order_id * 2) + 2,

    o.order_id,

    CASE

        WHEN b.restaurant_id = 1
            THEN ((o.order_id + 2) % 6) + 1

        WHEN b.restaurant_id = 2
            THEN ((o.order_id + 2) % 6) + 7

        WHEN b.restaurant_id = 3
            THEN ((o.order_id + 2) % 6) + 13

        WHEN b.restaurant_id = 4
            THEN ((o.order_id + 2) % 6) + 19

        WHEN b.restaurant_id = 5
            THEN ((o.order_id + 2) % 6) + 25

    END,

    CASE
        WHEN o.order_id % 2 = 0 THEN 2
        ELSE 1
    END,

    mi.base_price,

    mi.base_price *
    CASE
        WHEN o.order_id % 2 = 0 THEN 2
        ELSE 1
    END

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN branches b
    ON bpa.branch_id = b.branch_id

JOIN menu_items mi
    ON mi.restaurant_id = b.restaurant_id

    AND mi.menu_item_id =

        CASE

            WHEN b.restaurant_id = 1
                THEN ((o.order_id + 2) % 6) + 1

            WHEN b.restaurant_id = 2
                THEN ((o.order_id + 2) % 6) + 7

            WHEN b.restaurant_id = 3
                THEN ((o.order_id + 2) % 6) + 13

            WHEN b.restaurant_id = 4
                THEN ((o.order_id + 2) % 6) + 19

            WHEN b.restaurant_id = 5
                THEN ((o.order_id + 2) % 6) + 25

        END

WHERE o.order_id % 2 = 0;


/* =========================================================
   11. MONTHLY INVOICES
   ========================================================= */
DECLARE @StartDate DATE = '2026-01-01';
DECLARE @EndDate DATE = '2026-06-30';

;WITH Months AS
(
    SELECT
        1 AS month_no,
        DATEADD
        (
            MONTH,
            0,
            @StartDate
        ) AS period_start

    UNION ALL

    SELECT
        month_no + 1,
        DATEADD
        (
            MONTH,
            month_no,
            @StartDate
        )

    FROM Months
    WHERE DATEADD
    (
        MONTH,
        month_no,
        @StartDate
    ) <= @EndDate
)
INSERT INTO invoices
(
    invoice_id,
    account_id,
    invoice_number,
    invoice_date,
    period_start,
    period_end,
    invoice_total
)
SELECT

    ((m.month_no - 1) * 20)
        + bpa.account_id,

    bpa.account_id,

    CONCAT
    (
        'INV-',
        YEAR(m.period_start),
        '-',
        RIGHT
        (
            '00' + CAST(m.month_no AS VARCHAR(2)),
            2
        ),
        '-',
        RIGHT
        (
            '000' + CAST(bpa.account_id AS VARCHAR(3)),
            3
        )
    ),

    DATEADD
    (
        DAY,
        3,
        EOMONTH(m.period_start)
    ),

    m.period_start,

    EOMONTH(m.period_start),

    CAST
    (
        ISNULL(SUM(o.gross_amount), 0)
        *
        (
            bpa.commission_rate
            +
            bpa.marketing_fee_rate
        )

        AS DECIMAL(10,2)
    )

FROM branch_platform_accounts bpa

CROSS JOIN Months m

LEFT JOIN orders o
    ON o.account_id = bpa.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN m.period_start
        AND EOMONTH(m.period_start)

GROUP BY

    bpa.account_id,

    bpa.commission_rate,

    bpa.marketing_fee_rate,

    m.month_no,

    m.period_start;


/* =========================================================
   12. INVOICE LINE ITEMS
   ========================================================= */

INSERT INTO invoice_line_items
(
    invoice_line_item_id,
    invoice_id,
    expense_type,
    description,
    amount
)
SELECT

    (invoice_id * 3) + 1,

    invoice_id,

    'Commission',

    'Platform commission',

    CAST
    (
        invoice_total * 0.75
        AS DECIMAL(10,2)
    )

FROM invoices

UNION ALL

SELECT

    (invoice_id * 3) + 2,

    invoice_id,

    'Marketing',

    'Platform marketing fee',

    CAST
    (
        invoice_total * 0.20
        AS DECIMAL(10,2)
    )

FROM invoices

UNION ALL

SELECT

    (invoice_id * 3) + 3,

    invoice_id,

    'Adjustment',

    'Monthly platform adjustment',

    CAST
    (
        invoice_total * 0.05
        AS DECIMAL(10,2)
    )

FROM invoices;


/* =========================================================
   13. MONTHLY PAYOUT STATEMENTS
   ========================================================= */
DECLARE @StartDate DATE = '2026-01-01';
DECLARE @EndDate DATE = '2026-06-30';

;WITH Months AS
(
    SELECT
        1 AS month_no,
        @StartDate AS period_start

    UNION ALL

    SELECT
        month_no + 1,
        DATEADD
        (
            MONTH,
            month_no,
            @StartDate
        )

    FROM Months

    WHERE DATEADD
    (
        MONTH,
        month_no,
        @StartDate
    ) <= @EndDate
)
INSERT INTO payout_statements
(
    payout_statement_id,
    account_id,
    period_start,
    period_end,
    payout_date,
    gross_sales,
    total_commission,
    total_marketing_fee,
    total_adjustments,
    net_payout,
    bank_deposit_amount
)
SELECT

    ((m.month_no - 1) * 20)
        + bpa.account_id,

    bpa.account_id,

    m.period_start,

    EOMONTH(m.period_start),

    DATEADD
    (
        DAY,
        7,
        EOMONTH(m.period_start)
    ),

    ISNULL
    (
        SUM(o.gross_amount),
        0
    ),

    ISNULL
    (
        SUM(o.gross_amount),
        0
    )
    * bpa.commission_rate,

    ISNULL
    (
        SUM(o.gross_amount),
        0
    )
    * bpa.marketing_fee_rate,

    0.00,

    ISNULL
    (
        SUM(o.gross_amount),
        0
    )
    -
    (
        ISNULL(SUM(o.gross_amount), 0)
        * bpa.commission_rate
    )
    -
    (
        ISNULL(SUM(o.gross_amount), 0)
        * bpa.marketing_fee_rate
    ),

    ISNULL
    (
        SUM(o.gross_amount),
        0
    )
    -
    (
        ISNULL(SUM(o.gross_amount), 0)
        * bpa.commission_rate
    )
    -
    (
        ISNULL(SUM(o.gross_amount), 0)
        * bpa.marketing_fee_rate
    )

FROM branch_platform_accounts bpa

CROSS JOIN Months m

LEFT JOIN orders o
    ON o.account_id = bpa.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN m.period_start
        AND EOMONTH(m.period_start)

GROUP BY

    bpa.account_id,

    bpa.commission_rate,

    bpa.marketing_fee_rate,

    m.month_no,

    m.period_start;


/* =========================================================
   14. PAYOUT ORDER LINES
   ========================================================= */
DECLARE @RefundMismatchOrderID INT = 200;
DECLARE @MissingPayoutOrderID INT = 150;
DECLARE @OverchargedCommissionOrderID INT = 100;

INSERT INTO payout_order_lines
(
    payout_order_line_id,
    payout_statement_id,
    order_id,
    line_amount,
    line_type,
    notes
)
SELECT

    ROW_NUMBER() OVER
    (
        ORDER BY o.order_id
    ),

    ps.payout_statement_id,

    o.order_id,

    CASE

        WHEN o.order_id = @RefundMismatchOrderID
            THEN o.gross_amount - 20.00

        ELSE

            o.gross_amount

            -
            (
                o.gross_amount
                * bpa.commission_rate
            )

            -
            (
                o.gross_amount
                * bpa.marketing_fee_rate
            )

    END,

    CASE

        WHEN o.order_status = 'Refunded'
            THEN 'Refund'

        ELSE 'Sale'

    END,

    CASE

        WHEN o.order_id = @RefundMismatchOrderID
            THEN 'Refund amount does not match expected amount.'

        ELSE NULL

    END

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN payout_statements ps
    ON ps.account_id = o.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN ps.period_start
        AND ps.period_end

WHERE

    /* Deliberately remove this order from payouts */
    o.order_id <> @MissingPayoutOrderID;


/* =========================================================
   15. OVERCHARGED COMMISSION
   ========================================================= */
DECLARE @OverchargedCommissionOrderID INT = 100;

UPDATE payout_statements

SET

    total_commission =
        total_commission + 35.00,

    net_payout =
        net_payout - 35.00,

    bank_deposit_amount =
        bank_deposit_amount - 35.00

WHERE payout_statement_id =

(
    SELECT TOP 1
        ps.payout_statement_id

    FROM orders o

    JOIN payout_statements ps
        ON ps.account_id = o.account_id

        AND CAST(o.order_date AS DATE)
            BETWEEN ps.period_start
            AND ps.period_end

    WHERE o.order_id =
        @OverchargedCommissionOrderID
);


/* =========================================================
   16. DISCREPANCIES
   ========================================================= */
DECLARE @OverchargedCommissionOrderID INT = 100;
DECLARE @MissingPayoutOrderID INT = 150;
DECLARE @RefundMismatchOrderID INT = 200;
DECLARE @DuplicateOrderID2 INT = 251;

INSERT INTO discrepancies
(
    discrepancy_id,
    order_id,
    payout_statement_id,
    discrepancy_type,
    expected_amount,
    actual_amount,
    variance_amount,
    status,
    notes
) 

/* ---------------------------------------------------------
   1. OVERCHARGED COMMISSION
   --------------------------------------------------------- */

SELECT

    1,

    o.order_id,

    ps.payout_statement_id,

    'Overcharged Commission',

    o.gross_amount
        * bpa.commission_rate,

    (
        o.gross_amount
        * bpa.commission_rate
    ) + 35.00,

    35.00,

    'Open',

    'Platform charged commission above agreed commission rate.'

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN payout_statements ps
    ON ps.account_id = o.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN ps.period_start
        AND ps.period_end

WHERE o.order_id =
    @OverchargedCommissionOrderID


UNION ALL


/* ---------------------------------------------------------
   2. MISSING PAYOUT
   --------------------------------------------------------- */

SELECT

    2,

    o.order_id,

    ps.payout_statement_id,

    'Missing Payout',

    o.gross_amount

        -
        (
            o.gross_amount
            * bpa.commission_rate
        )

        -
        (
            o.gross_amount
            * bpa.marketing_fee_rate
        ),

    0.00,

    o.gross_amount

        -
        (
            o.gross_amount
            * bpa.commission_rate
        )

        -
        (
            o.gross_amount
            * bpa.marketing_fee_rate
        ),

    'Open',

    'Completed order exists but no payout order line was found.'

FROM orders o

JOIN branch_platform_accounts bpa
    ON o.account_id = bpa.account_id

JOIN payout_statements ps
    ON ps.account_id = o.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN ps.period_start
        AND ps.period_end

WHERE o.order_id =
    @MissingPayoutOrderID


UNION ALL


/* ---------------------------------------------------------
   3. REFUND MISMATCH
   --------------------------------------------------------- */

SELECT

    3,

    o.order_id,

    ps.payout_statement_id,

    'Refund Mismatch',

    o.gross_amount,

    pol.line_amount,

    o.gross_amount
        - pol.line_amount,

    'Open',

    'Refund recorded in POS does not match payout treatment.'

FROM orders o

JOIN payout_statements ps
    ON ps.account_id = o.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN ps.period_start
        AND ps.period_end

JOIN payout_order_lines pol
    ON pol.order_id = o.order_id

WHERE o.order_id =
    @RefundMismatchOrderID


UNION ALL


/* ---------------------------------------------------------
   4. DUPLICATE DETECTION
   --------------------------------------------------------- */

SELECT

    4,

    o.order_id,

    ps.payout_statement_id,

    'Duplicate Detection',

    0.00,

    o.gross_amount,

    o.gross_amount,

    'Open',

    'Duplicate platform order reference detected.'

FROM orders o

JOIN payout_statements ps
    ON ps.account_id = o.account_id

    AND CAST(o.order_date AS DATE)
        BETWEEN ps.period_start
        AND ps.period_end

WHERE o.order_id =
    @DuplicateOrderID2;
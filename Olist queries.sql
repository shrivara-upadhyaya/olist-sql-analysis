-- Olist E-commerce Analysis (SQL, SQLite)
--DATA: about 99,000 Brazilian online orders, 2016 to 2018
--Key findings:
--1. 99.7% of orders' payments matched the order value. 249 dud not.
--2. Mismathed orders used more instalments (6.3 vs 2.9), likely interest
--3. Late deliveries rose from 5.6% in 2017 to 7.7% in 2018.
--4. far noth sates had the slowest deliveries; Sao Paulo was fastest.

-- Q1: How many orders are in each status?
SELECT order_status, COUNT(*) AS total_orders
FROM olist_orders_dataset
GROUP BY order_status
ORDER BY total_orders DESC;
--Finding: 97% of orders were delivered, 0.6% were csnclled, 0.6% were unavailable, and 1.1% were shipped.

-- Q2: How many orders come in each month?
SELECT strftime('%Y-%m', order_purchase_timestamp) AS month,
COUNT(*) AS total_orders
FROM olist_orders_dataset
GROUP BY month
ORDER BY month;
--Finding: Orders grew strongly through 2017 and peaked in November 2017 (7,544 orders likely Black friday). In 2018, orders stayed steady at around 6,000-7,000 per month. The first and last few months have very little data, so they are ignored.

--Q3: On average, how many days does delivery take?
SELECT ROUND(AVG(julianday(order_delivered_customer_date) - julianday(order_purchase_timestamp)), 1) AS avg_delivery_days
FROM olist_orders_dataset
WHERE order_status = 'delivered';
--Finding: Delivered orders took 12.6 days on avarage, almost two weeks.

-- Q4a: How many delivered orders arrived late?
SELECT COUNT(*) AS late_orders
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND date(order_delivered_customer_date) > date(order_estimated_delivery_date);

-- Q4b:How many orders are delivered in total?
SELECT COUNT(*) AS delivered_orders
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND order_delivered_customer_date IS NOT NULL;
--Finding: 6.8% of delivered orders arrived later than promised,6,534 out of 96,470.

-- Q5: Did late deliveries get better or worse from 2017 to 2018?
SELECT strftime('%Y', order_purchase_timestamp) AS year,
ROUND(AVG(CASE WHEN date(order_delivered_customer_date) > date(order_estimated_delivery_date) THEN 1 ELSE 0 END) * 100, 1) AS late_percent
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND order_delivered_customer_date IS NOT NULL
GROUP BY year;
--Findings: Late deliveries got worse, from 5.6% in 2017 to 7.7% in 2018.

--Q6: How much does shipping cost compared with the product price?
SELECT ROUND(AVG(price), 2) AS avg_price,
ROUND(AVG(freight_value), 2) AS avg_shipping,
ROUND(AVG(freight_value) / AVG(price) * 100, 1) AS shipping_percent 
FROM olist_order_items_dataset;
--Finding: Average product price was R$120.65 and average shipping was R$19.99. So shipping cost about 16.6% of the product price,

-- Q7: Which states get the slowest deliveries?
SELECT c.customer_state,
ROUND(AVG(julianday(o.order_delivered_customer_date) - julianday(o.order_purchase_timestamp)), 1) AS avg_delivery_days,
COUNT(*) AS total_orders
FROM olist_orders_dataset AS o
JOIN olist_customers_dataset AS c
ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY avg_delivery_days DESC;
--Finding: Far north state had slowest deliveries. Roraima (RR) averaged 29.4 days, but had only 41 orders. Sao Paulo (SP) was fastest at 8.8 days, and had most orders by far.

-- Q8a:  Do customer  payments match the order value?


WITH paid AS (
SELECT order_id, SUM(payment_value) AS total_paid
FROM olist_order_payments_dataset
GROUP BY order_id
),
billed AS(
SELECT order_id, SUM(price + freight_value) AS order_value
FROM olist_order_items_dataset
GROUP BY order_id
)
SELECT b.order_id, b.order_value, p.total_paid,
ROUND(p.total_paid - b.order_value, 2) AS difference
FROM billed AS b
JOIN paid AS p ON b.order_id = p.order_id
LIMIT 20;

WITH paid AS (
SELECT order_id, SUM(payment_value) AS total_paid
FROM olist_order_payments_dataset
GROUP BY order_id
),
billed AS(
SELECT order_id, SUM(price + freight_value) AS order_value
FROM olist_order_items_dataset
GROUP BY order_id
)
SELECT COUNT(*) AS total_orders,
SUM(CASE WHEN ABS(p.total_paid - b.order_value) > 1 THEN 1 ELSE 0 END) AS mismatched
FROM billed as b
JOIN paid AS p ON b.order_id = p.order_id;

WITH paid AS (
SELECT order_id, SUM(payment_value) AS total_paid
FROM olist_order_payments_dataset
GROUP BY order_id
),
billed AS(
SELECT order_id, SUM(price + freight_value) AS order_value
FROM olist_order_items_dataset
GROUP BY order_id
)
SELECT b.order_id, b.order_value, p.total_paid,
ROUND(p.total_paid - b.order_value, 2) AS difference
FROM billed AS b
JOIN paid AS p ON b.order_id = p.order_id
WHERE ABS(p.total_paid - b.order_value) > 1
ORDER BY difference DESC;
-- Finding: 249 orders didnt match. Most mismatches were overpaid,232 of them. Only 17 orders were underpaid.

-- Q8b:Do overpaid orders use more instalments?
WITH paid AS (
SELECT order_id, SUM(payment_value) AS total_paid, MAX(payment_installments) AS installments
FROM olist_order_payments_dataset
GROUP BY order_id
),
billed AS(
SELECT order_id, SUM(price + freight_value) AS order_value
FROM olist_order_items_dataset
GROUP BY order_id
)
SELECT CASE WHEN ABS(p.total_paid - b.order_value) > 1 THEN 'mismatch' ELSE 'match' END AS grp,
COUNT(*) AS orders,
ROUND(AVG(p.installments), 1) AS avg_installments
FROM billed AS b
Join paid AS p ON b.order_id = p.order_id
GROUP by grp;
--Finding: Mismatched orders averaged 6.3 instalements, aganist 2.9 for matched orders. The overpayments are likely instalment interest. 

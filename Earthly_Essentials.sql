
CREATE DATABASE Earthly_Essentials;

use Earthly_Essentials;

CREATE TABLE customers ( 
    customer_id INT PRIMARY KEY AUTO_INCREMENT, 
    name VARCHAR(100) NOT NULL, 
    email VARCHAR(100) NOT NULL UNIQUE, 
    phone VARCHAR(15), 
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP 
); 

CREATE TABLE products ( 
    product_id INT PRIMARY KEY AUTO_INCREMENT, 
    name VARCHAR(100) NOT NULL, 
    category VARCHAR(50) NOT NULL, 
    price DECIMAL(10,2) NOT NULL, 
    stock_quantity INT NOT NULL DEFAULT 0, 
    added_on DATETIME DEFAULT CURRENT_TIMESTAMP 
); 

CREATE TABLE orders ( 
    order_id INT PRIMARY KEY AUTO_INCREMENT, 
    customer_id INT, 
    order_date DATETIME DEFAULT CURRENT_TIMESTAMP, 
    status VARCHAR(20) DEFAULT 'Pending', 
    total_amount DECIMAL(10,2), 
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) 
); 
 
CREATE TABLE order_items ( 
    order_item_id INT PRIMARY KEY AUTO_INCREMENT, 
    order_id INT, 
    product_id INT, 
    quantity INT NOT NULL CHECK (quantity > 0), 
    item_price DECIMAL(10,2) NOT NULL, 
    FOREIGN KEY (order_id) REFERENCES orders(order_id), 
    FOREIGN KEY (product_id) REFERENCES products(product_id) 
); 
 
CREATE TABLE payments ( 
    payment_id INT PRIMARY KEY AUTO_INCREMENT, 
    order_id INT, 
    payment_date DATETIME DEFAULT CURRENT_TIMESTAMP, 
    amount_paid DECIMAL(10,2) NOT NULL CHECK (amount_paid > 0), 
    method VARCHAR(20) NOT NULL, 
    FOREIGN KEY (order_id) REFERENCES orders(order_id) 
); 

CREATE TABLE product_reviews ( 
review_id INT PRIMARY KEY AUTO_INCREMENT, 
product_id INT, 
customer_id INT, 
rating INT NOT NULL, 
review_text TEXT, 
review_date DATETIME DEFAULT CURRENT_TIMESTAMP, 
FOREIGN KEY (product_id) REFERENCES products(product_id), 
FOREIGN KEY (customer_id) REFERENCES customers(customer_id) 
);

select * from customers;
select * from products;
select * from order_items;
select * from orders;
select * from payments;
select * from product_reviews;

-- 1. List total payments received per payment method 
SELECT method, SUM(amount_paid) AS Total_payments FROM payments GROUP BY method ORDER BY Total_payments DESC;

-- 2. List all orders with their payment method (INNER JOIN) 
SELECT o.order_id, o.order_date, o.total_amount, o.status, p.method AS payment_method
FROM orders o INNER JOIN payments p
ON o.order_id = p.order_id;

-- 3. Top 5 Customers by Total Spending
SELECT c.customer_id, c.name AS Customer_Name, SUM(o.total_amount) AS Total_Spent, dense_rank() over(order by SUM(o.total_amount) desc) AS Customer_Rank
FROM customers c join orders o
ON c.customer_id = o.customer_id
group by c.customer_id, Customer_Name LIMIT 5;

-- 4. Compare Customer Spending with Overall Average
WITH Customer_spent AS
(	
	SELECT customer_id, sum(total_amount) as spent
    from orders group by customer_id
)
select customer_id, spent, round((SELECT avg(spent) from Customer_spent),2) as Avg_customer_spent
from Customer_spent;

-- 5. Customers Buying from at Least 3 Categories
SELECT o.customer_id, count(distinct p.category) as category_purchased
from orders o join order_items oi ON o.order_id = oi.order_id
join products p ON oi.product_id = p.product_id
group by o.customer_id having count(distinct p.category) >=3;

-- 6. Fetch data for specific customer IDs (e.g., from loyalty program list)
SELECT * FROM customers WHERE customer_id IN (2,5,7,10,13,17,22,30) ORDER BY created_at DESC;

-- 7. Revenue Contribution %
SELECT
    c.name as customer_name,
    ROUND(
        SUM(o.total_amount) * 100 /
        SUM(SUM(o.total_amount)) OVER (),
        2
    ) AS revenue_percent
FROM customers c
JOIN orders o
    ON c.customer_id = o.customer_id
GROUP BY customer_name;

-- 8. Product Revenue Rank within Category
SELECT
    p.category,
    p.name as product_name,
    SUM(oi.quantity * oi.item_price) AS revenue,
    RANK() OVER(
        PARTITION BY p.category
        ORDER BY SUM(oi.quantity * oi.item_price) DESC
    ) AS revenue_rank
FROM products p
JOIN order_items oi
    ON p.product_id = oi.product_id
GROUP BY p.category,product_name;

-- 9. Previous Order Date & Gap
SELECT
    customer_id,
    order_id,
    order_date,
    LAG(order_date) OVER(
        PARTITION BY customer_id
        ORDER BY order_date
    ) AS previous_order,
    DATEDIFF(
        order_date,
        LAG(order_date) OVER(
            PARTITION BY customer_id
            ORDER BY order_date
        )
    ) AS days_gap
FROM orders;

-- 10. Next Order Date
SELECT
    customer_id,
    order_id,
    order_date,
    LEAD(order_date) OVER(
        PARTITION BY customer_id
        ORDER BY order_date
    ) AS next_order_date
FROM orders;

-- 11. Running Monthly Revenue
WITH monthly_revenue AS
(
    SELECT
        DATE_FORMAT(order_date,'%Y-%m') AS month_,
        SUM(total_amount) revenue
    FROM orders
    GROUP BY month_
)

SELECT
    month_,
    revenue,
    SUM(revenue) OVER(
        ORDER BY month_
    ) AS running_total
FROM monthly_revenue;

-- 12. Spending Segments Using NTILE
WITH customer_spend AS
(
    SELECT
        customer_id,
        SUM(total_amount) spend
    FROM orders
    GROUP BY customer_id
)

SELECT
    customer_id,
    spend,
    NTILE(4) OVER(
        ORDER BY spend DESC
    ) AS spending_segment
FROM customer_spend;

-- 13. Highest Revenue Product in Each Category
WITH revenue_cte AS
(
    SELECT
        p.category,
        p.name as product_name,
        SUM(oi.quantity * oi.item_price) revenue,
        RANK() OVER(
            PARTITION BY p.category
            ORDER BY SUM(oi.quantity * oi.item_price) DESC
        ) rnk
    FROM products p
    JOIN order_items oi
        ON p.product_id = oi.product_id
    GROUP BY p.category,product_name
)

SELECT *
FROM revenue_cte
WHERE rnk = 1;

-- 14. Month-over-Month Revenue Growth
WITH revenue AS
(
    SELECT
        DATE_FORMAT(order_date,'%Y-%m') month_,
        SUM(total_amount) revenue
    FROM orders
    GROUP BY month_
)

SELECT
    month_,
    revenue,
    LAG(revenue) OVER(ORDER BY month_) prev_revenue,
    ROUND(
        ((revenue -
          LAG(revenue) OVER(ORDER BY month_))
          /
          LAG(revenue) OVER(ORDER BY month_))
        *100,
        2
    ) growth_pct
FROM revenue;

-- 15. Second Highest Selling Product per Category
WITH cte AS
(
    SELECT
        p.category,
        p.name as product_name,
        SUM(oi.quantity) qty_sold,
        DENSE_RANK() OVER(
            PARTITION BY p.category
            ORDER BY SUM(oi.quantity) DESC
        ) rnk
    FROM products p
    JOIN order_items oi
      ON p.product_id=oi.product_id
    GROUP BY p.category,product_name
)

SELECT *
FROM cte
WHERE rnk = 2;

-- 16. Monthly Average Order Value
SELECT
    DATE_FORMAT(order_date,'%Y-%m') month_,
    ROUND(AVG(total_amount),2) avg_order_value
FROM orders
GROUP BY month_;

-- 17. Customer Activity Classification
SELECT
    customer_id,
    MAX(order_date) last_purchase,
    CASE
        WHEN DATEDIFF(CURDATE(),
             MAX(order_date)) <= 30
             THEN 'Active'

        WHEN DATEDIFF(CURDATE(),
             MAX(order_date)) <= 90
             THEN 'At-Risk'

        ELSE 'Inactive'
    END AS status
FROM orders
GROUP BY customer_id;

-- 18. Customers Above Average Order Value
SELECT
    o.customer_id, c.name as customer_name,
    AVG(o.total_amount) avg_order_value
FROM orders o join customers c on o.customer_id = c.customer_id
GROUP BY o.customer_id
HAVING AVG(o.total_amount)
>
(
    SELECT AVG(total_amount)
    FROM orders
);

-- 19. Top Review Contributors
SELECT
    customer_id,
    COUNT(*) total_reviews,
    ROUND(AVG(rating),2) avg_rating
FROM product_reviews
GROUP BY customer_id
ORDER BY total_reviews DESC;

-- 20. Revenue Dashboard Dataset
SELECT
    (SELECT SUM(total_amount)
     FROM orders) total_revenue,

    (SELECT COUNT(*)
     FROM customers) total_customers,

    (SELECT COUNT(*)
     FROM orders) total_orders,

    (SELECT ROUND(AVG(total_amount),2)
     FROM orders) avg_order_value;


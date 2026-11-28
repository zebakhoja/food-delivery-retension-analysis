/*

SELECT 'orders' AS table_name, COUNT(*) AS row_count 
FROM dbo.retail_orders
UNION ALL SELECT 'order_items', 
COUNT(*) FROM dbo.retail_order_items
UNION ALL SELECT 'customers', COUNT(*) FROM dbo.retail_customers
UNION ALL SELECT 'returns_feed', COUNT(*) FROM dbo.retail_returns_feed;



SELECT order_status, COUNT(*) AS orders
FROM dbo.retail_orders
GROUP BY order_status
ORDER BY orders DESC;




SELECT YEAR(o.order_datetime) AS order_year, 
    SUM(i.quantity * i.unit_price) AS gross_sales, 
    SUM(i.discount_amount) AS discounts, 
    SUM(i.quantity * i.unit_price - i.discount_amount) AS revenue, 
    SUM(i.quantity * i.unit_cost_at_sale) AS cost
FROM dbo.retail_order_items AS i
JOIN dbo.retail_orders 
AS o ON o.order_id = i.order_id
WHERE o.order_status = 'Completed'
GROUP BY YEAR(o.order_datetime)
ORDER BY order_year;



select year(o.order_datetime) as order_year,
    sum(i.quantity * i.unit_price - i.discount_amount) as total_revenue,
    sum(case when c.customer_id is not null then 0
        else i.quantity * i.unit_price - i.discount_amount end) as guest_revenue
from dbo.retail_order_items as i
join dbo.retail_orders as o on o.order_id = i.order_id
left join dbo.retail_customers as c on c.customer_id = o.customer_id
where o.order_status = 'Completed'
group by year(o.order_datetime)
order by order_year;


with yearly as (
    select year(o.order_datetime) as order_year,
        sum(i.quantity * i.unit_price - i.discount_amount) as revenue,
        sum(i.quantity * i.unit_cost_at_sale) as cost
    from dbo.retail_order_items as i
    join dbo.retail_orders as o on o.order_id = i.order_id
    where o.order_status = 'completed'
    group by year(o.order_datetime)
)
select order_year, revenue,
    revenue / lag(revenue) over (order by order_year) - 1 as revenue_growth,
    revenue - cost as margin_before_refunds,
    (revenue - cost) / revenue as margin_pct
from yearly
order by order_year;



select year(o.order_datetime) as order_year,
    case when o.promotion_id is null then 'no promotion' else 'on promotion' end as promo_group,
    count(distinct o.order_id) as orders,
    sum(i.quantity * i.unit_price - i.discount_amount) as revenue
from dbo.retail_order_items as i
join dbo.retail_orders as o on o.order_id = i.order_id
where o.order_status = 'completed'
group by year(o.order_datetime),
    case when o.promotion_id is null then 'no promotion' else 'on promotion' end
order by order_year, promo_group;



select g.region_name, year(o.order_datetime) as order_year,
    datepart(quarter, o.order_datetime) as order_qtr,
    sum(i.discount_amount) / sum(i.quantity * i.unit_price) as discount_pct
from dbo.retail_order_items as i
join dbo.retail_orders as o on o.order_id = i.order_id
join dbo.retail_stores as s on s.store_id = o.store_id
join dbo.retail_regions as g on g.region_id = s.region_id
where o.order_status = 'completed'
group by g.region_name, year(o.order_datetime), datepart(quarter, o.order_datetime)
having sum(i.discount_amount) / sum(i.quantity * i.unit_price) > 0.10
order by order_year, order_qtr, g.region_name;



with store_sales as (
    select g.region_name, s.store_name,
        sum(i.quantity * i.unit_price - i.discount_amount) as revenue
    from dbo.retail_order_items as i
    join dbo.retail_orders as o on o.order_id = i.order_id
    join dbo.retail_stores as s on s.store_id = o.store_id
    join dbo.retail_regions as g on g.region_id = s.region_id
    where o.order_status = 'completed'
    group by g.region_name, s.store_name
), ranked as (
    select *, rank() over (partition by region_name order by revenue desc) as region_rank
    from store_sales
)
select region_name, store_name, revenue
from ranked
where region_rank = 1
order by revenue desc;


with monthly as (
    select datefromparts(year(o.order_datetime), month(o.order_datetime), 1) as order_month,
        sum(i.discount_amount) as discounts,
        sum(i.quantity * i.unit_price) as gross_sales
    from dbo.retail_order_items as i
    join dbo.retail_orders as o on o.order_id = i.order_id
    where o.order_status = 'completed'
    group by datefromparts(year(o.order_datetime), month(o.order_datetime), 1)
)
select top (6) order_month, discounts / gross_sales as discount_pct,
    sum(discounts) over (order by order_month rows 2 preceding)
    / sum(gross_sales) over (order by order_month rows 2 preceding) as rolling_3mo
from monthly 
order by order_month desc;


-- checking for repeats etc before joining --
select count(*) as feed_rows,
    sum(case when return_ref is null then 1 else 0 end) as blank_rows,
    count(distinct upper(ltrim(rtrim(return_ref)))) as unique_refs
from dbo.retail_returns_feed;


-- checking # of rows returned (500 row display limit) -- 
SELECT COUNT(*) AS total_rows
FROM dbo.retail_order_items AS i
JOIN dbo.retail_orders AS o ON o.order_id = i.order_id
JOIN dbo.retail_stores AS s ON s.store_id = o.store_id
JOIN dbo.retail_regions AS g ON g.region_id = s.region_id
JOIN dbo.retail_products AS p ON p.product_id = i.product_id
JOIN dbo.retail_categories AS c ON c.category_id = p.category_id
LEFT JOIN dbo.retail_customers AS cu ON cu.customer_id = o.customer_id
LEFT JOIN dbo.retail_promotions AS pr ON pr.promotion_id = o.promotion_id;
 

-- Extracts 1 for excel & python cleaning --

select o.order_number, cast(o.order_datetime as date) as order_date,
    o.channel, o.order_status, o.payment_method,
    s.store_code, s.store_name, s.store_format, s.city as store_city, g.region_name,
    c.category_name, c.department, p.sku, p.product_name, p.brand, p.list_price,
    cu.customer_code, pr.promo_code, pr.promo_name, pr.promo_type,
    i.quantity, i.unit_price, i.discount_amount, i.unit_cost_at_sale
from dbo.retail_order_items as i
join dbo.retail_orders as o on o.order_id = i.order_id
join dbo.retail_stores as s on s.store_id = o.store_id
join dbo.retail_regions as g on g.region_id = s.region_id
join dbo.retail_products as p on p.product_id = i.product_id
join dbo.retail_categories as c on c.category_id = p.category_id
left join dbo.retail_customers as cu on cu.customer_id = o.customer_id
left join dbo.retail_promotions as pr on pr.promotion_id = o.promotion_id
order by o.order_number, p.sku;

-- Extract 2 --

select return_ref, order_number_text, sku_text, return_date_text,
    quantity_text, return_reason, refund_amount_text, processed_by
from dbo.retail_returns_feed;

*/

-- extract 3 --

select c.customer_code, c.first_name, c.last_name, c.gender, c.birth_date, c.city,
    g.region_name, c.signup_date, c.loyalty_tier, c.email, c.phone
from dbo.retail_customers as c
join dbo.retail_regions as g on g.region_id = c.region_id
order by c.customer_code;























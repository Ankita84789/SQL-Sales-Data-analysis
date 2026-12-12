use DataWarehouseAnalytics
--========================
--Change over time trends
--========================
--Q1 Analyze sales performance over time
select 
year(order_date) months,
sum(sales_amount) sales,
count(distinct customer_key) total_customers
from sales
where datename(month,order_date) is not null
group by year(order_date)

--OR--
SELECT
format(order_date,'yyyy-MMM') as order_date,
sum(sales_amount) sales,
count(distinct customer_key) total_customers
from sales
where order_date is not null
group by format(order_date,'yyyy-MMM')
order by format(order_date,'yyyy-MMM')

--OR--
SELECT
datetrunc(month,order_date) as order_date,
sum(sales_amount) sales,
count(distinct customer_key) total_customers
from sales
where order_date is not null
group by datetrunc(month,order_date)
order by datetrunc(month,order_date)

--======================
--Cummulative Analysis
--======================
--Q2 calculating the total sales per month and the running total of sales over time
select
order_date,
total_sales,
avg_price,
sum(total_sales) over(order by order_date) as running_total,
avg(avg_price) over(order by order_date) as running_avg
FROM (
select
datetrunc(month,order_date) as order_date,
sum(sales_amount) as total_sales,
avg(price) as avg_price
from sales
where order_date is not null
group by datetrunc(month,order_date)
)t

--======================
--Performance analysis
--======================
--Q3 Analyze the yearly performance of products by comparing each other products's
--sales to both its average sales performance and the previous year sales
;with yearly_product_sales as
(
select
year(s.order_date) years,
p.product_name as product_name,
avg(s.sales_amount) avg_price_of_products_per_year,
sum(s.sales_amount) current_sales
from sales as s
left join products as p
on s.product_key=p.product_key 
where year(s.order_date) is not null
group by year(s.order_date),p.product_name
--order by p.product_name,year(s.order_date)
)

select*,
CASE 
        WHEN diff_avg < 0 
            THEN CONCAT('below Avg by ', ABS(diff_avg))
        WHEN diff_avg > 0 
            THEN CONCAT('above Avg by ', ABS(diff_avg))
        ELSE 'Equal to Avg (0)'
    END as target_status,

CASE
    WHEN current_sales - prev_year_sales >0
        then concat('sale exceed by ',abs(current_sales - prev_year_sales))
    WHEN current_sales - prev_year_sales <0
        THEN concat('sale decreased by ', abs(current_sales - prev_year_sales))
        ELSE 'sale remain constant'
END as prev_year_sales_comparision  
from 
(
select 
years,
product_name,
current_sales,
avg(current_sales) over(partition by product_name) as avg_sales,
current_sales-avg(current_sales) over(partition by product_name) as diff_avg,

SUM(current_sales) OVER(
        PARTITION BY product_name 
        ORDER BY years 
        ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING
    ) AS prev_year_sales
    --instesd of this we can also do lag(current_sales) over(partition by product_name order by order_yeear)

from yearly_product_sales 
)t
order by product_name,years;

--=============================
--Part to whole analysis
--=============================
--Q4 Which category contribute to most in overall sales
select
category,
sum(total_sales) over() overall_sales,
total_sales ,
concat(round((cast(total_sales as float)/sum(total_sales) over())*100,2) ,'%') as contribution
from
(
select
p.category as category,
sum(s.sales_amount) as total_sales
from sales as s
left join products as p
on p.product_key=s.product_key
group by p.category
)t
order by contribution desc

--===================
--Data Segmentation 
--===================
--Q 5segment products into cost range and count how many products fall into each category  
;with helper_of_Q5 as(
select
category,
cost,
	case 
		when cost<100 then 'below 100'
		when cost between 100 and 500 then '100-500'
		when cost between 501 and 1000 then '501-1000'
		else 'more then 1000'
	end cost_range
from products
)

select
cost_range ,
count(*) total_products
from helper_of_Q5
group by cost_range

--Q 6 Group customerms into 3 segments based on their spending behavior :
 --vip ,regular ,new
;with helper_of_Q6 as(
select
c.customer_key,
sum(s.sales_amount) as total_spending,
min(s.order_date) first_order,
max(s.order_date) last_order,
DATEDIFF(month,min(s.order_date),max(s.order_date)) lifespan
from customers as c
left join sales as s
on s.customer_key=c.customer_key
group by c.customer_key
)
select
segments ,
count(customer_key) as total_customer
from(
select*,
case 
	when lifespan>=12 and total_spending>5000 then 'vip'
	when lifespan>=12 and total_spending<=5000 then 'regular'
	when lifespan<12 then 'new'
end segments
from helper_of_Q6
)t
group  by segments

   
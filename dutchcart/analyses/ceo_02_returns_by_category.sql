-- CEO question: Where are we losing money? (Leak 1: returns)
--  Returns: products sent back = money refunded
--Late deliveries: unhappy customers
-- Discounts: promo codes
-- Answer: ~€310K returned (~12% of revenue).
--         Fashion (36%) and Shoes (29%) highest return rate: sizing problem.
--         Electronics low rate (6.6%) but biggest loss (€107K): expensive items.
select
    p.category,
    count(*)                                              as items_sold,
    sum(case when i.is_returned then 1 else 0 end)        as items_returned,
    round(100.0 * sum(case when i.is_returned then 1 else 0 end) / count(*), 1) as return_rate_pct,
    round(sum(case when i.is_returned then i.line_revenue else 0 end), 0)       as revenue_returned
from marts.fct_order_items i
join marts.dim_products p
    on i.product_id = p.product_id
group by category
order by revenue_returned desc; 
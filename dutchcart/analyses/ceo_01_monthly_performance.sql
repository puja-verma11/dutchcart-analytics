-- CEO question: How is the business doing month by month?
-- Answer: Revenue grew 11% Jul→Oct (~€500K/month), driven by more orders.
--         AOV slowly falling (€346 → €329): check discounts.
-- Note: June is a partial month (data starts ~3 June).

select
    date_trunc('month', order_date)          as month,
    count(*)                                 as paid_orders,
    round(sum(net_revenue), 0)               as revenue,
    round(sum(net_revenue) / count(*), 2)    as aov
from marts.fct_orders
where is_paid = true
group by month
order by month;
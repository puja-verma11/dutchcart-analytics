-- Ops question: Which carrier delivers late most often, and does it matter?
-- Answer: DPD late 15.9% (vs DHL 8.6%), 1 day slower on average.
--         Late orders get ~2.4 stars vs ~4.2 on time, for every carrier.
--         Action: move volume from DPD to DHL or renegotiate DPD's SLA.

select
    carrier,
    count(*)                                          as shipped_orders,
    sum(case when is_late then 1 else 0 end)          as late_orders,
    round(100.0 * sum(case when is_late then 1 else 0 end) / count(*), 1) as late_pct,
    round(avg(delivery_days), 1)                      as avg_delivery_days
from marts.fct_orders
where is_late is not null
group by carrier
order by late_pct desc;


select 
    carrier,
    is_late,
    count(stars)          as reviews,
    round(avg(stars), 2)  as avg_stars
from marts.fct_orders
where is_late is not null
group by is_late, carrier;
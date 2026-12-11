with events as (
    SELECT * from {{ ref('dutchcart', 'stg_web_events')}}
    ),


sessions as (
    select session_id, 
    min(customer_id) as customer_id, 
    min(channel) as channel, 
    min(device) as device, 
    min(event_at) as session_start_at, 
    max(event_at) as session_end_at,
    count(*) as events,
    max(case when event_name = 'page_view' then 1 else 0 end) as has_page_view, 
    max(case when event_name = 'add_to_cart' then 1 else 0 end) as has_add_to_cart,
    max(case when event_name = 'begin_checkout' then 1 else 0 end) as has_Checkout,
    max(case when event_name = 'purchase' then 1 else 0 end) as has_purchase    
from events 
GROUP BY session_id
)


select * ,
cast(session_start_at as date) as session_Date 
from sessions 
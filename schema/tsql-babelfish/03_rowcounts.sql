\pset format csv
\pset null NULL
select table_name, row_count from (
select 'shop.customers' as table_name, count(*) as row_count from shop.customers
union all
select 'shop.products' as table_name, count(*) as row_count from shop.products
union all
select 'shop.orders' as table_name, count(*) as row_count from shop.orders
union all
select 'shop.order_items' as table_name, count(*) as row_count from shop.order_items
union all
select 'shop.inventory_ledger' as table_name, count(*) as row_count from shop.inventory_ledger
union all
select 'shop.promo_rules' as table_name, count(*) as row_count from shop.promo_rules
union all
select 'shop.blocklist' as table_name, count(*) as row_count from shop.blocklist
union all
select 'shop.order_snapshot_old' as table_name, count(*) as row_count from shop.order_snapshot_old
union all
select 'shop.order_snapshot_new' as table_name, count(*) as row_count from shop.order_snapshot_new
union all
select 'shop.sales_targets' as table_name, count(*) as row_count from shop.sales_targets
union all
select 'booking.rooms' as table_name, count(*) as row_count from booking.rooms
union all
select 'booking.reservations' as table_name, count(*) as row_count from booking.reservations
union all
select 'booking.rate_history' as table_name, count(*) as row_count from booking.rate_history
union all
select 'booking.user_logins' as table_name, count(*) as row_count from booking.user_logins
union all
select 'booking.stock_ticks' as table_name, count(*) as row_count from booking.stock_ticks
union all
select 'booking.job_queue' as table_name, count(*) as row_count from booking.job_queue
union all
select 'hierarchy.employees' as table_name, count(*) as row_count from hierarchy.employees
union all
select 'hierarchy.bom_edges' as table_name, count(*) as row_count from hierarchy.bom_edges
union all
select 'hierarchy.accounts' as table_name, count(*) as row_count from hierarchy.accounts
union all
select 'hierarchy.transfers' as table_name, count(*) as row_count from hierarchy.transfers
union all
select 'hierarchy.suppliers' as table_name, count(*) as row_count from hierarchy.suppliers
union all
select 'hierarchy.supply_links' as table_name, count(*) as row_count from hierarchy.supply_links
union all
select 'events.app_events' as table_name, count(*) as row_count from events.app_events
union all
select 'events.articles' as table_name, count(*) as row_count from events.articles
union all
select 'events.metric_samples' as table_name, count(*) as row_count from events.metric_samples
) x order by table_name;

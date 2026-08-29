begin;

alter table public.vendor_orders
  add column if not exists payment_provider text,
  add column if not exists payment_transaction_ref text,
  add column if not exists payment_url text,
  add column if not exists payment_response_code text,
  add column if not exists payment_response_message text,
  add column if not exists paid_at timestamptz;

alter table public.vendor_orders
  drop constraint if exists vendor_orders_payment_provider_check;

alter table public.vendor_orders
  add constraint vendor_orders_payment_provider_check
  check (
    payment_provider is null
    or payment_provider in ('paytabs')
  );

create unique index if not exists
  vendor_orders_payment_transaction_ref_unique
on public.vendor_orders (
  payment_transaction_ref
)
where payment_transaction_ref is not null;

commit;
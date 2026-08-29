-- Admin bootstrap — promote an existing account to admin
-- Run after core_roles_setup.sql (admin role must exist in profiles constraint)

-- Example: make your account admin (replace email)
-- update profiles set role = 'admin' where email = 'your@email.com';

-- Verify admin users:
-- select email, full_name, role from profiles where role = 'admin';

# BezerBhai backend activation checklist

The public GitHub Pages storefront is static. It cannot safely create accounts, persist orders, approve vendors, or receive payment webhooks by itself.

## Prepared starter
- `backend/supabase/schema.sql`: PostgreSQL tables and initial row-level security policies.
- `privacy.html`, `terms.html`, `shipping-returns.html`: transparent demo-stage policy pages.
- No credentials, personal phone numbers, private email addresses, payment PINs, or API keys are stored in this repository.

## Required owner-side connection
1. Connect the owner's Supabase project to the BezerBhai app builder/backend.
2. Apply and review `backend/supabase/schema.sql` in Supabase SQL Editor.
3. Create a trusted server-side order function that recalculates prices and stock; do not trust browser-submitted totals.
4. Add authentication and admin provisioning. Never allow public users to assign themselves the admin role.
5. Configure a Bangladesh-supported payment gateway in server-side secrets. Verify signed webhooks before marking an order paid. Never collect card PINs, bKash/Nagad PINs, OTPs, or store card details.
6. Add a courier integration only after a business account is approved.
7. Test with sandbox credentials and test orders. Switch to live only after merchant verification and policy/legal review.

## Current public behavior
The GitHub Pages storefront remains a demo. Cart and wishlist are stored locally in the visitor's browser. Checkout does not submit personal data or charge money.

# Crown toll skill

Agents call the Crown quote and paid bundle. Fees settle in USDC to CTR `0xA1aFcb46a64C9173519180458C1cF302179c832a`. ELE is never a fee asset.

## Tools

- `crown_quote` — POST `/v1/quote` with `lane` = swap|bridge|earn|borrow and `gross`.
- `crown_paid_bundle` — GET a paid path. Unpaid requests return HTTP 402.

## Pay

Network Base. Asset USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`. Recipient CTR.

## Law

ELE stays locked. Elephant Stamp may circulate. Internal wallets are not payers.

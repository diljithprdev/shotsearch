# Shotsearch — Design Reference

Extracted from the 9 reference boards (390 x 844) in `reference-designs.html`.
(Reference file headers say "SnapSearch"; the app uses **Shotsearch**.)

## Boards

1. **Welcome** — rotated paper receipt illustration (Tea powder 140.00, Rice 5 kg 320.00, Milk 56.00, Soap 96.00, Total ₹612.00 highlighted yellow, Paid by UPI); headline "Find any screenshot by what it says"; sub "Search receipts, tickets and chats by the words inside them."; info card with lock icon "Your photos never leave this phone. The app has no internet access."; button "Allow photos".
2. **2a Indexing** — header "Shotsearch"; "Indexing 34 of 210..." + "16%"; note "You can already search the ones that are done."; "Reading your screenshots" / "Text is read on this phone, newest first."
3. **2b Empty** — "What do you remember?" / "A shop name, an amount, an order number." / "210 screenshots are ready."; suggestion chips: invoice, OTP, ticket, wifi.
4. **2c Results** — "Shotsearch"; "5 matches"; sort chips "Relevance" / "Newest"; result rows (title + snippet + date):
   - Electricity bill, KSEB — "Consumer no. 115... Total payable ₹1,248 due 24 Dec" — 12 Dec 2026
   - More Supermarket — "Rice 5 kg 320.00 ... Total ₹862.50 paid by UPI" — 8 Dec 2026
   - Order confirmed — "USB-C cable x 2 ... order total ₹598" — 29 Nov 2026
   - Bus ticket, KSRTC — "Vyttila to Vaikom ... total fare ₹74" — 21 Nov 2026
   - Pharmacy receipt — "Invoice 4471 ... net total ₹215" — 3 Nov 2026
5. **2d No results** — "No matches for "passport"" / "Try a shorter word, or include other albums in your search." / button "Open settings".
6. **3 Image detail** — receipt image (MORE SUPERMARKET, 8 Dec 2026, 6:42 pm, items..., Total ₹862.50); section "Text in this image" with extracted text; button "Copy text".
7. **4 Index status** — "Index status"; "187 of 210 screenshots are searchable"; counts Indexed 187 / Pending 20 / Failed 3; "Last scan today at 9:14 am"; button "Scan again".
8. **5 Settings** — "Settings"; "Everything stays on this phone" / "No account, no analytics, no internet permission. Images and their text are never uploaded."; rows: "Include other albums" ("Search photos beyond screenshots"), "Index status" ("187 of 210 searchable >"), "Re-index everything" ("Reads all images again"), "Version 1.0.0 (1)".
9. **Dark results** — same as 2c in dark palette.

## Design tokens

| Token | Light | Dark |
|---|---|---|
| Background | `#F6F8F6` | `#0E1513` |
| Surface / cards | `#FFFFFF` | `#17211E` |
| Surface raised | — | `#1E2D28` |
| Primary (buttons, links) | `#0E5A48` | `#7FD6BC` |
| Tint (info card) | `#E5EFEB` | — |
| Text / ink | `#10201B` | `#E8EFEC` |
| Muted text | `#51615B` | `#A3B4AD` |
| Secondary muted | `#66756F` | — |
| Border | `#DCE4E0` | `#2A3833` |
| Divider / strong border | `#C5CFCB` | — |
| Highlight (matched words, total row) | `#FFE24A` | `#FFE24A` |
| On-primary | `#FFFFFF` | `#10201B` (check contrast) |

## Typography

- Family: **Schibsted Grotesk** (OFL, Google Fonts), weights 400 / 500 / 700. Bundle TTFs in the app (offline).
- Headline: 36 px, line-height 1.1, letter-spacing -0.03em, weight 700 (welcome).
- Body: 15 px, line-height 1.45.
- Sub / lead: 16 px.
- Small / meta: 13-14 px.
- Primary button text: 16 px, weight 700.

## Shape & spacing

- Frame: 390 x 844.
- Screen padding: 20 px sides (top 44, bottom 28 in the board).
- Corner radius: 14 px (cards, buttons, info card).
- Primary button height: 52 px, full width.
- Info card padding: 14 px, icon 22 px.
- Background `#F6F8F6` light, `#0E1513` dark.

## Flutter mapping notes

- Build a `ThemeData` (Material 3) from these tokens; define `ColorScheme` for light + dark.
- Custom theme extension for tokens Material lacks: `tint`, `highlight`, `surfaceRaised`, `dividerStrong`, `muted`.
- Suggested widgets: `PrimaryButton` (52 high, radius 14, primary bg), `InfoCard` (tint bg, lock icon), `ResultRow` (title 15/500, snippet 14 muted with highlight spans on `#FFE24A`, date 13), `SuggestionChip`, `SortChip` (Relevance / Newest), `StatusCounts`.
- Matched words in snippets: yellow `#FFE24A` highlight (with dark text) in both themes.

# TODO

Work on the locale-aware number and unit inputs. Items 32 and 33 come from the Mishka CMS review in `~/Development/localize/mishka-gaps.md`.

## Open

Found in the second independent review of 2026-12-10, against Localize main 25e28186; all block 0.4.0.

* [ ] **Validator refuses numbers of more than 34 digits** — `Decimal.parse/1` stops at 34 digits on Decimal 3.2, so `validate_number` calls the 40-digit number `parse_number/2` returns "not a number", and a bound that long is ignored; `FormatterOptions` steps likewise.

* [ ] **Negative percent with a leading sign** — tr, ku, eu show `%-45` (`% −45`) where CLDR writes `-%45` (`−% 45`): the sign is outside the field and the minus inside. Parses back correctly; decide the display.

## Blocked

* [ ] **Require Localize 1.13.1** — Localize c598662e fixes float digits, `-u-nu-native`/`-traditio`/`-finance` (a negative raised, `en-u-nu-finance` rendered blank) and decimals past 34 digits; once 1.13.1 is on hex, raise the requirement, relock, and add native and finance regression tests (the float tests are in `components_test.exs`). On 1.13.0 the parsers also refuse a number of more than 34 significant digits ("a parseable number string"); 1.13.1 reads them. Also remove the `upstream = [{"luminous-flux", "lumen"}]` exclusion in the picker sweep test (1.13.1 files lumen under "luminous-flux"; the sweep passes without it on Localize main 25e28186).The adversarial "a value that fits renders and parses back" test (700 digits) also needs it. If 1.13.1 also fixes `grouping: :sizes` reading "0.125" as 125 in `de` and its {3,3} fallback for non-own systems (hi-u-nu-arab), add regression tests for both; otherwise they stay open against Localize. Blocked on Localize 1.13.1 reaching hex (1.13.0 is the latest, checked 2026-12-10).

## Done

* [x] **Rendered values the parser refuses** — Localize 2bb03204 bounds only a written exponent and makes `max_number_bytes/0` public; components render blank past the byte cap. 2026-12-10.

* [x] **`validate_unit` accepts units no picker offers** — a unit must be in `Unit.all_unit_names/1`; a unit of another category names it. 2026-12-10.

* [x] **Grouping ignores the number system** — `Symbols` reads grouping from the input system's standard pattern; 5,256 tags agree with the rendered grouping on 1.13.0 and main. 2026-12-10.

* [x] **Preferred unit missing from All units** — `all_unit_names/1` adds the curated units of every system; only `foot-per-second` was missing on 1.13.1, 14 units on 1.13.0. 2026-12-10.

* [x] **Picker options with the same label** — units that are the same quantity are listed once, others told apart by short name or identifier; 28,251 pickers over 657 locales distinct. 2026-12-10.

* [x] **Paste into part of a field rounds** — `fitPastedDecimals` counts the larger of the pasted text's fraction digits and those of the field text with the paste in place. 2026-12-10, v0.4.0.

* [x] **CI and lock** — OTP rows 27.3.4.21, 28.5.0.10, 29.2; `phoenix_live_view` 1.2.16; `json_polyfill` is `only: [:dev, :test]` with a README note for OTP 26 hosts. 2026-12-10, v0.4.0.

* [x] **Documentation** — `include_prefixed` deprecated (All units lists every unit), unreadable validator bounds ignored as documented, `1e6144` example, `:all_units` sort, `FormatterOptionsError` in the CHANGELOG, dead JS removed. 2026-12-10, v0.4.0.

* [x] **Paste blocked by an extension** — the hook catches the browser's `beforeinput` of type `insertFromPaste`, re-sends the paste, and sets the number itself when that is stopped too. 2026-12-10, v0.4.0.

* [x] **Smaller render defects** — a zero renders `0` (no padding or sign), formatter steps are bounded to 1e-308..1e308, and a missing `:category` renders an empty list. 2026-12-09, v0.4.0.

* [x] **Native-digit hook edge cases** — a minus anywhere (full-width, small, trailing) is negative in both paths; pastes are never rounded or cut (AutoNumeric widened to the paste, sync never narrows below the held value). 2026-12-09, v0.4.0.

* [x] **Unit picker focus and Enter** — outside click or Tab closes without refocusing, Enter in the search chooses the first match, the trigger toggles, listeners are released on every close and on destroy, keys only while open. 2026-12-09, v0.4.0.

* [x] **Algorithmic number systems** — `Symbols.input_number_system/1` swaps an algorithmic system for `:latn`; components, `Percent` and the parsers use it. 112 number and 88 percent/unit round trips over 28 locales pass on 1.13.0 and the path dep. 2026-12-09, v0.4.0.

* [x] **Parenthesis as decimal alternative** — `:decimal_character_alternative` also refuses `(`, `)` and the percent signs `%`, `٪`, `﹪`, `％`, which the hook rewrites or drops in a paste (`12%5` pasted as 125 in a percent field). 2026-12-09, v0.4.0.

* [x] **Dropped formatter options stick** — every allow-listed option starts from `AutoNumeric.getDefaultConfig()`, so a patch that drops one resets it; browser-checked on 4.10.10. 2026-12-09, v0.4.0.

* [x] **`unit_picker` renders invalid UTF-8** — `string_or_nil/1` and the selected unit go through `String.replace_invalid/1`; 14 request-sourced positions render valid UTF-8. 2026-12-09, v0.4.0.

* [x] **Blank input inconsistent** — `Parser.blank?/1` (whitespace and bidi controls) backs both parsers, the validators' amount and the unit check. 2026-12-09, v0.4.0.

* [x] **Validators accept infinity** — an infinite value is a `:number` error, "is not a finite number", and skips the bound checks. 2026-12-09, v0.4.0.

* [x] **Non-string unit passes `validate_unit`** — a non-string unit is `"… is not a unit name"`, a blank one is missing, and a long one is cut in the message. 2026-12-09, v0.4.0.

* [x] **Duration units the validator rejects** — `"duration"` offers second to week and a new `"year-duration"` list month to century (Kip chose the split); `Unit.known_categories/0` comes from `known_units_by_category/0`. 2026-12-09, v0.4.0.

* [x] **Dialyzer error** — removed the unreachable catch-all of `Validator.decimal_places/1` (`number_value/1` gives only `nil`, a `Decimal` or an integer); dialyzer 0 errors. 2026-12-09.

* [x] **Tests pinned to Localize 1.13.0 error text** — the NaN and infinity tests match the exception and the value, and cover `∞`; they pass on 1.13.0 and 1.13.1. 2026-12-09.

* [x] **Huge-exponent bound raises** — bounds and `:decimals` render through `Parser.to_canonical/1` (plain form, dropped past 6144 digits); the validator's message falls back to scientific form. 2026-12-09, v0.4.0.

* [x] **`min` blocks typing** — AutoNumeric gets bounds it ignores (`overrideMinMaxLimits: "ignore"`, minimum negative), so nothing typed is refused or changed; `empty_input_behavior` loses `:min` and `:max`. 2026-12-09, v0.4.0.

* [x] **Server parser reads a mistyped decimal as grouping** — the parsers check groups against the locale's sizes (`grouping: nil` for lenient), and `percent_input` groups its figure as the locale writes a percent. 2026-12-09, v0.4.0.

* [x] **Typed group separator divides the number** — the alternative decimal key is unset where it is the group separator, and a pasted alternative is read as a typed one. 2026-12-09, v0.4.0.

* [x] **AutoNumeric teardown after a LiveView patch** — the hook keeps AutoNumeric's form marks across patches, so a field can be removed or switch to a locale with its own digits. 2026-12-09, v0.4.0.

* [x] **Pasted minus signs** — `−45`, `–45` and `(45)` paste as negatives in AutoNumeric fields. 2026-12-09, v0.4.0.

* [x] **Formatter options** — `:formatter_options` on the number, percent and unit inputs, validated by `FormatterOptions` (ex-money/money_input#3). 2026-12-09, v0.4.0.

* [x] **Percent input** — `percent_input/1`, `Parser.parse_percent/2` and `validate_percent`, with the locale's percent sign and an exact `Decimal` fraction (elixir-localize/localize_number_inputs#1). 2026-12-09, v0.4.0.

* [x] **Measurement system follows `-u-ms` and `-u-rg`** — `Unit` uses `Localize.Unit.measurement_system_from_locale/2`, with no `rescue`. 2026-11-29, v0.3.0.

* [x] **`cldr_locale_id` rename** — `Symbols` and `Unit` read `:matched_locale_id`; requires `localize ~> 1.12`. 2026-11-29, v0.3.0.

* [x] **Struct literals** — the seven struct literals (rule 15) are built with `struct!/2` or `ArgumentError.exception/1`. 2026-11-29, v0.3.0.

* [x] **Locale digits** — the `NumberInput` hook formats a locale with digits of its own in those digits and reads Latin, Arabic-Indic and Extended Arabic-Indic as typed; the server renders `data-digits`. 2026-11-28, v0.3.0.

* [x] **Name and value mode** — bare `:name`, `:id` and `:value` in place of `:form` and `:field`, through `Localize.Inputs.Field` in `localize_inputs_core`. 2026-11-28, v0.3.0.

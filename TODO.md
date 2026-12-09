# TODO

Work on the locale-aware number and unit inputs. Items 32 and 33 come from the Mishka CMS review in `~/Development/localize/mishka-gaps.md`.

## Done

* [x] **AutoNumeric teardown after a LiveView patch** — the hook keeps AutoNumeric's form marks across patches, so a field can be removed or switch to a locale with its own digits. 2026-12-09, v0.4.0.

* [x] **Pasted minus signs** — `−45`, `–45` and `(45)` paste as negatives in AutoNumeric fields. 2026-12-09, v0.4.0.

* [x] **Formatter options** — `:formatter_options` on the number, percent and unit inputs, validated by `FormatterOptions` (ex-money/money_input#3). 2026-12-09, v0.4.0.

* [x] **Percent input** — `percent_input/1`, `Parser.parse_percent/2` and `validate_percent`, with the locale's percent sign and an exact `Decimal` fraction (elixir-localize/localize_number_inputs#1). 2026-12-09, v0.4.0.

* [x] **Measurement system follows `-u-ms` and `-u-rg`** — `Unit` uses `Localize.Unit.measurement_system_from_locale/2`, with no `rescue`. 2026-11-29, v0.3.0.

* [x] **`cldr_locale_id` rename** — `Symbols` and `Unit` read `:matched_locale_id`; requires `localize ~> 1.12`. 2026-11-29, v0.3.0.

* [x] **Struct literals** — the seven struct literals (rule 15) are built with `struct!/2` or `ArgumentError.exception/1`. 2026-11-29, v0.3.0.

* [x] **Locale digits** — the `NumberInput` hook formats a locale with digits of its own in those digits and reads Latin, Arabic-Indic and Extended Arabic-Indic as typed; the server renders `data-digits`. 2026-11-28, v0.3.0.

* [x] **Name and value mode** — bare `:name`, `:id` and `:value` in place of `:form` and `:field`, through `Localize.Inputs.Field` in `localize_inputs_core`. 2026-11-28, v0.3.0.

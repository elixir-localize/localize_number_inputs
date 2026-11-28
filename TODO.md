# TODO

Work on the locale-aware number and unit inputs. Items 32 and 33 come from the Mishka CMS review in `~/Development/localize/mishka-gaps.md`.

## Done

* [x] **Locale digits** — the `NumberInput` hook formats a locale with digits of its own in those digits and reads Latin, Arabic-Indic and Extended Arabic-Indic as typed; the server renders `data-digits`. 2026-11-28, unreleased.

* [x] **Name and value mode** — bare `:name`, `:id` and `:value` in place of `:form` and `:field`, through `Localize.Inputs.Field` in `localize_inputs_core`. 2026-11-28, unreleased.

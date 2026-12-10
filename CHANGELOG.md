# Changelog

## [v0.5.1] — Unreleased

### Changed

* With `js={false}`, `unit_picker/1` (and the picker in `unit_input/1`) renders a native `<select>` of the same units and labels; the hooked picker could not change the unit in a form that runs no hooks.

### Fixed

* `unit_input/1` passes `js={false}` on to its unit picker, and `unit_picker/1` takes `:js`; the picker always rendered `phx-hook="UnitPicker"`.

## [v0.5.0] — 2026-12-10

### Added

* `permille_input/1` — the user types the figure and the field shows the locale's per mille sign (`45‰`, `45 ‰`, `‰45`, `۴۵؉`) where its percent pattern puts the sign. `Parser.parse_permille/2` reads `"45"` back as `Decimal.new("0.045")`, exactly.

* `Validator.validate_permille/2` and `Changeset.validate_permille/3` check a per mille with bounds and decimals in per mille figures (`max: 1000`), and `Percent.permille_for_locale/1` gives a locale's per mille sign and its placement.

### Changed

* Requires `localize_inputs_core ~> 0.3 and >= 0.3.1`.

### Fixed

* The unit picker's labels and section headings are translated into its `:locale`; they were English unless the host set `Localize.Inputs.Gettext`'s Gettext locale.

## [v0.4.0] — 2026-12-10

### Breaking changes

* A `"duration"` unit picker offers second to week; month, quarter, year, decade and century are `"year-duration"`, as CLDR files them, since every submitted month or year failed `validate_unit/2`. `Unit.known_categories/0` lists the categories units have, so `"voltage"` is accepted and `"electric"`, which listed no units, is not.

### Added

* `percent_input/1` — the user types the figure and the field shows the locale's CLDR percent sign before or after it (`45 %`, `%45`, `۴۵٪`). The value is the fraction: `Parser.parse_percent/2` reads `"45"` back as `Decimal.new("0.45")`, exactly.

* `Validator.validate_percent/2` and `Changeset.validate_percent/3` check a percent with bounds and decimals in percent figures (`max: 100`), and `Percent.percent_for_locale/1` gives a locale's sign and its placement.

* `:formatter_options` on `number_input/1`, `percent_input/1` and `unit_input/1` sets AutoNumeric options such as `:decimal_character_alternative`, `:allow_decimal_padding` and `:show_warnings` (`false` silences AutoNumeric's console warnings). `FormatterOptions.validate/1` checks them and returns a `FormatterOptionsError` for a bad one; the locale's separators, grouping, minus sign and decimals cannot be overridden.

### Changed

* Requires `localize ~> 1.14`, whose parser reads a percent with `format: :percent`, refuses `de` "0.125" as a grouped number and reads more than 34 digits. Its formatter renders `-u-nu-native` in the locale's digits and keeps every digit of a float.

### Deprecated

* `:include_prefixed` on `unit_input/1`, `unit_picker/1` and `Unit.unit_for_locale/2`, and the second argument of `Unit.all_unit_names/2`, have no effect, since the All-units list now holds every unit.

### Fixed

* The unit picker's All-units list includes prefixed units: the prefix filter hid `kilogram` and `decade` (and on Localize 1.14 `kilometer`, but not `millimeter`).

* The All-units list also holds every unit the preferred lists offer, so `foot-per-second` in a US speed picker is in both.

* `data-grouping` and `Symbols.number_for_locale/1` give the grouping of the number system the input renders in: `te-u-nu-telu` groups in threes, where they said 3,2.

* `Validator.validate_unit/2` accepts only a unit a picker offers for the category; `"meter-and-foot"`, `"100-meter"` and `"1e6-meter"` passed as length units.

* A value whose formatted text is longer than the parser reads (`Localize.Number.Parser.max_number_bytes/0`) renders blank, where an untouched field then failed as not a number.

* The validators read a value or bound of more than 34 digits, which `Decimal.parse/1` refuses: a 40-digit number from `parse_number/2` failed as not a number, and a bound that long was ignored.

* No two units in a picker share a label: a unit that is the same quantity as another (`day-person`, and `foodcalorie` beside `kilocalorie`) is left out, and others gain their short name, as `calorie` and `foodcalorie`, both カロリー in `ja`.

* The validators ignore a `:min` or `:max` they cannot read, as documented; such a bound was compared as zero, so `max: "1O0"` rejected every positive number.

* The hook keeps a paste that a browser extension such as StopTheMadness stops before the page sees it; AutoNumeric fields went blank on blur.

* A zero renders as `0` in every input: `0E+5` wrote `data-amount="000000"` and a negative zero rendered `-0`; `Parser.to_canonical/1` writes `"0"` for both.

* `unit_input/1` and `unit_picker/1` render an empty unit list when `:category` is missing, where they raised `KeyError`.

* The hook no longer rounds a paste, or the number it makes with the field's text, to the field's decimals (AutoNumeric showed `12.5` pasted into an integer field as 13) or reads it in a field with its own digits as `125`; it is kept for the server to report.

* The hook reads a full-width or small minus sign (`－`, `﹣`), a minus after the number, and in a field with its own digits a digit typed before the minus sign, as negative.

* `UnitPicker` no longer takes focus from a field clicked outside it or submits the form on Enter in its search box. A second trigger click closes it instead of leaking listeners.

* In a locale whose number system is algorithmic (`en-u-nu-roman`, `zh-u-nu-hant`, `zh-u-nu-traditio`), the inputs write and the parsers read Latin digits with the locale's `:latn` symbols, where they rendered `−VII` or words that could not be parsed back.

* `unit_picker/1` and `unit_input/1` replace invalid UTF-8 in `current`, `default_unit`, `placeholder` and `category`, so a unit taken from the request (`?unit=%FF`) no longer crashes LiveView's render.

* Whitespace or direction marks alone are blank in both parsers and every validator, so `parse_number("  ")` is `{:ok, nil}` as `parse_percent/2` was, and a blank required value reports `:required`, not `:number`.

* The validators and changeset functions report an infinity (`"Infinity"`, `"inf"`, an infinite `Decimal`) as `"is not a finite number"`; it passed unless a bound caught it.

* `validate_unit/2` reports a unit that is not a string (`:kilogram`, `5`), which passed even with `required: true`, and treats a blank unit as missing rather than unknown.

* A `:min`, `:max` or `:decimals` of more than 6144 digits no longer raises in the components or in a validator's error message, and a float bound is written `100000000000000000000`, not `1.0e20`.

* The hook no longer has AutoNumeric enforce `:min` and `:max`, which refused typing 25 with `min={18}`, cut 150 to 15 under `max={100}` and dropped a minus sign when `:min` was not negative; the validator reports a value outside them.

* `Parser.parse_number/2` and `parse_percent/2` refuse a group separator where the locale does not group, where they read `"12.50"` in `de` as 1250; `grouping: nil` reads groups leniently.

* The hook no longer reads a typed group separator as the decimal separator (in `en` a typed `1,000` was stored as 1), and reads a pasted decimal alternative as a typed one (`12.5` pasted in `fr` was 125).

* The parsers and `number_input/1`, `percent_input/1` and `unit_input/1` no longer raise on a binary that is not valid UTF-8: the parsers return `Localize.InvalidValueError`, and the components show the invalid bytes as U+FFFD.

* `Parser.parse_number/2` and `parse_percent/2` return `Localize.InvalidValueError` for `"NaN"`, `"inf"` and `"Infinity"`, which reached Ecto as a `Decimal` its cast raises on. The inputs show such text as typed, and a NaN or infinite `Decimal` value blank.

* `:decimals` in the validators and `Changeset.validate_number/3` and `validate_percent/3` no longer counts trailing zeros, so `"45.000000"`, as AutoNumeric's `allow_decimal_padding` submits it, passes `decimals: 2`.

* `number_input/1`, `percent_input/1`, `unit_input/1` and `Parser.to_canonical/1` no longer raise on a value of more than 6144 digits, such as `1e6200`: the inputs render it blank and `to_canonical/1` returns `nil`.

* Options that are not a keyword list (`parse_percent("45", :x)`, `validate_percent(value, %{max: 1})`) return `Localize.InvalidValueError` from the parsers, validators and `Unit.unit_for_locale/2` instead of raising, and add an `:options` error in the changeset functions.

* `:formatter_options` accepts as `:decimal_character_alternative` only a punctuation mark or symbol other than a dash or sign (AutoNumeric also splits pastes on it), caps `:allow_decimal_padding` at 6144, and no longer raises on a step too wide to write out.

* The validators and `Changeset.validate_number/3` and `validate_percent/3` report a value that is not a number as `:number`, where they compared it as zero and could pass it.

* A field formatted by AutoNumeric can now be removed, or switched to a locale with digits of its own, after LiveView has patched its form; before, AutoNumeric threw and stayed attached.

* A field whose options or amount AutoNumeric rejected starts AutoNumeric again when a patch brings other ones (an amount back inside `min`/`max`, say); before, it stayed a plain input until remounted.

* A minus sign other than `-` (`−`, `–`, `—`) or parentheses pasted into a field AutoNumeric formats no longer lose the sign: `"−45"` and `"(45)"` paste as `-45`, in the locale's own minus sign.

## [v0.3.0] — 2026-12-07

### Added

* `number_input/1` and `unit_input/1` take a bare `:name`, `:id` and `:value` in place of `:form` and `:field`, for inputs outside a changeset. Requires `localize_inputs_core ~> 0.3`.

* `Localize.Inputs.Number.Symbols` has a `:digits` field, which both inputs render as `data-digits` for the hook.

### Changed

* Requires `localize ~> 1.12`. The `:locale` field of `Symbols` and `Unit` is the language tag's `:matched_locale_id`, which replaces `:cldr_locale_id`.

### Fixed

* `unit_input/1` takes its measurement system from `Localize.Unit.measurement_system_from_locale/2`, so `en-u-ms-metric` offers metric units and `en-u-rg-gbzzzz` UK units.

* In a locale with digits of its own (`fa`, `ar-EG`, `ckb`, `bn`, `mr`, …) the `NumberInput` hook shows and accepts those digits, where AutoNumeric switched the field to Latin digits. It also reads Latin, Arabic-Indic and Extended Arabic-Indic digits as typed.

* `Localize.Inputs.Number.Validator.validate_unit/2` checks a bare `Decimal` amount against `:min`, `:max` and `:decimals`, where it read it as a map with no amount and passed it.

* The validators return `{:error, _}` for a `Decimal` NaN (a `:number` entry) and for `validate_unit/2` without `:category`, and `Unit.unit_for_locale/2` for a missing category, where they raised.

* The components no longer raise on a map given as `:placeholder`, `:category`, `:current`, `:integer`, `:variant` or a class attribute, or on an unknown `:align`; the value is dropped.

* The stylesheet no longer resets `--li-accent-fg` and `--li-row-hover` on `:root`, which undid the dark theme under `[data-theme="dark"]`; it uses logical properties throughout.

## [v0.2.2] — 2026-11-18

### Added

* `<.number_input>` and `<.unit_input>` render the value as a plain decimal in a `data-amount` attribute (`"1234.56"`), which the `NumberInput` hook starts and resyncs AutoNumeric from.

* `Localize.Inputs.Number.Symbols` has a `:grouping` field, which both inputs render as `data-grouping` (`"3,2"`) for the `NumberInput` hook to set AutoNumeric's group spacing from.

* A `package.json`, shipped in the Hex package, so the hooks import as `"localize_number_inputs"` where Phoenix's esbuild config puts `deps` on `NODE_PATH`.

### Changed

* Requires `localize ~> 1.7`, whose parser reads Latin digits written with a locale's own separators, so the 37 locales that write `٫` and `٬` (`ar-EG`, `fa`, `ur-IN` and others) submit amounts it reads.

* `<.number_input>`, `<.unit_input>` and `<.unit_picker>` accept `:locale` as a string, atom or `Localize.LanguageTag` and validate it once per render. An invalid locale formats the value in `en` as well as the separators, where the value rendered blank.

* With AutoNumeric loaded, fields show and accept Latin digits only, in every locale, as the docs now state. Since the direction-mark fix that includes `fa`, `ckb`, `sd` and `ps`, where 0.2.1 left a plain input after AutoNumeric threw.

### Fixed

* The `NumberInput` hook resyncs AutoNumeric after every LiveView update, so a value the server changed or cleared no longer blanks, reverts or comes back when the pointer leaves the field.

* With AutoNumeric loaded, a grouped integer such as `1.234` in `de`, `nl`, `pt` or `da` no longer loads or form-resets as 1.234 (or as 1 with `integer={true}`).

* When AutoNumeric rejects a field's options, or an amount outside `:min` / `:max`, the hook keeps the server's text and falls back to the plain input instead of throwing in `mounted()`.

* Text the server re-renders because it could not parse it is no longer erased when the hook mounts.

* A paste into a field without AutoNumeric reaches `phx-change`, and a padded ` (1,234.56) ` shows as `-1,234.56`. The hook cancels the browser's paste to clean the text, which also cancelled its `input` event.

* `<.unit_input>` shows a bare `Decimal` value instead of a blank amount.

* A value renders with all its fraction digits, where the server rounded to three (`1.23456` showed `1.235` and was submitted so without the hook) and the hook to `:decimals` or six. A value with more digits than `:decimals` is shown for the validator to report.

* `<.unit_input>` live-formats its amount with AutoNumeric. The `NumberInput` hook looked for an input inside the hook element, but `<.unit_input>` puts the hook on the input itself.

* With AutoNumeric loaded, `hi`, `bn`, `gu`, `en-IN` and the other Indian-grouping locales show `12,34,567`, including numbers of 10 digits or more. `tok` groups in twos, so its four-digit values no longer fail to parse.

* With AutoNumeric loaded, fields in `ar`, `he`, `fa`, `ur` and other locales whose CLDR minus sign carries a direction mark get live formatting. The hook strips U+200E, U+200F and U+061C, which AutoNumeric rejects.

* The `Localize.Inputs.Number.Components` setup docs import the hooks from `"localize_number_inputs"`, configure AutoNumeric and register `UnitPicker`; they imported `"localize_inputs"`, which resolves to nothing.

## [v0.2.1] — 2026-08-18

### Changed

* `<.unit_picker>` section headers (**Preferred**, **All units**) render as a filled band with foreground-colour text, so they read as headers rather than as another unit row.

### Fixed

* `<.unit_picker>` search now hides non-matching rows. `.unit-picker-row { display: grid }` overrode the user-agent `[hidden]` rule, so filtering marked rows hidden while they stayed on screen.

## [v0.2.0] — 2026-07-31

### Changed

* Requires `localize ~> 1.0` and `localize_inputs_core ~> 0.2`. The previous requirements excluded Localize 1.0.

## [v0.1.2] — 2026-05-17

### Fixed

* `Localize.Inputs.Number.Parser.parse_number/2` returns `{:error, _}` for non-binary input (atoms, maps, structs, integers) instead of raising `FunctionClauseError`. Previously a `parse_number(42, ...)` from buggy caller code would crash the entire parse pipeline.

* `Localize.Inputs.Number.Validator.validate_number/2` no longer raises when `:min` / `:max` is a map / tuple / struct without `String.Chars`. The error-message formatter falls through to `inspect/1` for un-stringifiable bounds.

* `<.number_input>` / `<.unit_input>` no longer raise when an attr (`:min`, `:max`, `:decimals`) is a value Phoenix can't render as iodata — `value_attr/1` rescues `Protocol.UndefinedError` and drops the attribute.

* `<.unit_input>` / `<.unit_picker>` no longer raise when both the requested locale AND `:en` fallback fail to resolve unit data. The final-fallback `%Unit{}` now has empty lists for `:preferred_units` / `:all_units` so downstream `Enum.map/2` doesn't crash with `Protocol.UndefinedError`.

* Adversarial-input test suite added (`test/adversarial_render_test.exs`) that exercises every public component with a matrix of bad attr values, and an atom-safety guard (`test/atom_safety_test.exs`) that fails the suite if any new `String.to_atom/1` is added to `lib/` outside the allowlist.

## [v0.1.1] — 2026-05-17

### Fixed

* `<.number_input>` and `<.unit_input>` no longer raise on an unknown locale. Locale-data lookup now falls back to `:en`, then to an empty struct, instead of crashing the render path on `{:ok, _} = Symbols.number_for_locale(locale)`.

* `Localize.Inputs.Number.Validator.validate_number/2` no longer raises when `:min` or `:max` is a malformed binary. `Decimal.new/1` replaced with `Decimal.parse/1` plus a `Decimal.new(0)` fallback so the validator returns cleanly instead of crashing the caller.

## [v0.1.0] — 2026-05-17

Extracted from `localize_inputs` 0.3 alongside `localize_datetime_inputs` and `localize_inputs_core`. Carries the number-like form input components — number_input, unit_input, unit_picker — plus their parser, validator, and Ecto Changeset bridge. Does not depend on `calendrical`; date/time inputs live in `localize_datetime_inputs`.


# Localize.Inputs.Number

Locale-aware number and unit-of-measure form inputs for Phoenix LiveView, built on [Localize](https://hex.pm/packages/localize) CLDR data. Values show in the user's locale (separators, grouping, digits and minus sign) and are parsed back on the server in the same locale. For date inputs install [`localize_datetime_inputs`](https://hex.pm/packages/localize_datetime_inputs) alongside.

## Features

* **`<.number_input>`** — a locale-formatted decimal or integer input with live, caret-preserving formatting through [AutoNumeric](https://autonumeric.org/) when it is loaded.

* **`<.percent_input>`** — the user types `45` and the field shows the locale's percent sign beside it, where its CLDR pattern puts it (`45%`, `45 %`, `%45`, `۴۵٪`); the value is the exact fraction, `0.45`.

* **`<.permille_input>`** — the same for a per mille: `45` shows as `45‰`, `45 ‰`, `‰45` or `۴۵؉`, and the value is `0.045`.

* **`<.unit_input>` and `<.unit_picker>`** — a number paired with a searchable unit-of-measure picker (length, mass, volume, …), with the locale's preferred units (metric, US or UK, following `-u-ms` and `-u-rg`) first and CLDR-localized unit names.

* **Locale digits** — in a locale with digits of its own (`fa`, `ar-EG`, `bn`, `mr`, …) the field shows and accepts those digits, and Latin, Arabic-Indic and Extended Arabic-Indic digits as typed.

* **Form mode and name mode** — every input takes a `Phoenix.HTML.Form` and a field, or a bare `name` and `value` for inputs that belong to no changeset, such as a filter bar.

* **Server-side parsing and validation** — [`Localize.Inputs.Number.Parser`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Parser.html), [`Localize.Inputs.Number.Validator`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Validator.html) and the Ecto bridge [`Localize.Inputs.Number.Changeset`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Changeset.html).

* **Render-safe** — the components never raise on a bad locale, value, bound or category; the page always renders.

## Supported Elixir and OTP versions

`localize_number_inputs` supports **Elixir 1.17** and later on **OTP 26** and later.

## Installation

```elixir
def deps do
  [
    {:localize_number_inputs, "~> 0.5"},

    # The HEEx components need all three:
    {:phoenix_html, "~> 4.0"},
    {:phoenix_live_view, "~> 1.0"},
    {:gettext, "~> 1.0"},

    # The Ecto changeset bridge:
    {:ecto, "~> 3.10"}
  ]
end
```

On OTP 26, also add `{:json_polyfill, "~> 0.2 or ~> 1.0"}`: [json_polyfill](https://hex.pm/packages/json_polyfill) provides the OTP 27 `:json` module that Localize and `:formatter_options` use. OTP 27 and later need no extra dependency.

## Quick start

Import the components in your view module with `import Localize.Inputs.Number.Components`, then:

```heex
<.number_input form={@form} field={:quantity} integer={true} min={1} max={999} />
<.number_input form={@form} field={:rating} min={0} max={5} decimals={1} />

<.percent_input form={@form} field={:discount} min={0} max={100} />
<.permille_input form={@form} field={:gradient} min={0} max={1000} />

<.unit_input form={@form} field={:height} category="length" />

<.number_input name="min_price" value={@filters["min_price"]} />
```

A number input submits the text as the user saw it, in their locale. Parse it on the server in the same locale:

```elixir
iex> Localize.Inputs.Number.Parser.parse_number("1.234,56", locale: :de)
{:ok, Decimal.new("1234.56")}

iex> Localize.Inputs.Number.Parser.parse_number("۱٬۲۳۴٫۵", locale: :fa)
{:ok, Decimal.new("1234.5")}

iex> {:error, error} = Localize.Inputs.Number.Validator.validate_number(Decimal.new("15"), max: 10)
iex> error.errors
[max: "must be at most 10"]
```

A percent input submits the figure the user typed. `Localize.Inputs.Number.Parser.parse_percent/2` reads it back as the fraction, dividing by 100 exactly, and reads the locale's sign if the user typed one:

```elixir
iex> Localize.Inputs.Number.Parser.parse_percent("45", locale: :en)
{:ok, Decimal.new("0.45")}

iex> Localize.Inputs.Number.Parser.parse_percent("%12,5", locale: :tr)
{:ok, Decimal.new("0.125")}

iex> {:error, error} = Localize.Inputs.Number.Validator.validate_percent(Decimal.new("1.5"), max: 100)
iex> error.errors
[max: "must be at most 100"]
```

A per mille input works the same way, with `Localize.Inputs.Number.Parser.parse_permille/2` dividing by 1000 and the bounds in per mille figures:

```elixir
iex> Localize.Inputs.Number.Parser.parse_permille("45", locale: :en)
{:ok, Decimal.new("0.045")}

iex> {:error, error} = Localize.Inputs.Number.Validator.validate_permille(Decimal.new("0.045"), max: 40)
iex> error.errors
[max: "must be at most 40"]
```

A unit input submits `%{"amount" => "1.5", "unit" => "meter"}`, which `Localize.Inputs.Number.Validator.validate_unit/2` checks against its category.

## CSS

```css
@import "../../deps/localize_inputs_core/priv/static/localize_inputs_core.css";
@import "../../deps/localize_number_inputs/priv/static/localize_number_inputs.css";
```

The `--li-*` theme tokens are in `localize_inputs_core`; this package adds the component rules.

## JavaScript

```javascript
import AutoNumeric from "autonumeric"
import Hooks from "localize_number_inputs"

Hooks.configure({ AutoNumeric })

new LiveSocket("/live", Socket, {
  hooks: { NumberInput: Hooks.NumberInput, UnitPicker: Hooks.UnitPicker }
})
```

Install AutoNumeric with `npm install autonumeric`. It formats fields in locales that write Latin digits. In a locale with digits of its own the hook formats the field itself in those digits, and the server's parser reads them.

`"localize_number_inputs"` resolves because Phoenix's generated esbuild config puts `deps` on `NODE_PATH`, as it does for `"phoenix_html"`. If your build doesn't, import `"../../deps/localize_number_inputs/priv/static/localize_number_inputs.js"` instead.

Without AutoNumeric the input still works: the server-side parser reads what the user typed on submit, and refuses a group separator where the locale does not group, so `12.50` typed in `de` is an error rather than 1250. Live formatting and caret preservation are off in that fallback, except in a locale with digits of its own, which the hook formats without AutoNumeric.

On a page without LiveView, such as a controller-rendered form, pass `js={false}`: the inputs are then plain fields, and the unit picker is a native `<select>`, since the hooked picker cannot change the unit without its hook.

### Formatter options

The hook configures AutoNumeric from the locale and the component's attributes. To change how the field behaves while the user types, pass `:formatter_options` to `<.number_input>`, `<.percent_input>`, `<.permille_input>` or `<.unit_input>`, a map or keyword list of AutoNumeric options in snake_case:

```heex
<.number_input
  form={@form}
  field={:weight}
  decimals={2}
  formatter_options={%{decimal_character_alternative: nil, allow_decimal_padding: true}}
/>
```

Here the `.` key no longer types the decimal separator in a locale such as `fr` that writes `1 234,50`, and `1` is shown as `1,00` when the field loses focus. The decimal and group separators, the grouping, the minus sign and the number of decimals always come from the locale and the `:decimals` and `:integer` attributes, so the server reads the number back as it wrote it. The field never stops the user typing a value outside `:min` and `:max`, or changes it; the validator reports it.

AutoNumeric writes warnings about its settings to the browser console, one each time a field starts while decimal padding is off, which is the default. Pass `show_warnings: false` to turn them off, for example in production. The hook's own warnings, such as a locale AutoNumeric cannot format, still appear:

```heex
<.number_input form={@form} field={:weight} decimals={2} formatter_options={[show_warnings: false]} />
```

[`Localize.Inputs.Number.FormatterOptions`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.FormatterOptions.html) lists the options; an unknown option or an invalid value is left out, and `Localize.Inputs.Number.FormatterOptions.validate/1` says why.

## Documentation

* **Components** — [`Localize.Inputs.Number.Components`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Components.html) documents every attribute, the hook setup, locale digits and grouping.

* **Percent input** — [`percent_input/1`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Components.html#percent_input/1), [`Parser.parse_percent/2`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Parser.html#parse_percent/2) and [`Changeset.validate_percent/3`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Changeset.html#validate_percent/3).

* **Per mille input** — [`permille_input/1`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Components.html#permille_input/1), [`Parser.parse_permille/2`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Parser.html#parse_permille/2) and [`Changeset.validate_permille/3`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.Changeset.html#validate_permille/3).

* **Formatter options** — [`Localize.Inputs.Number.FormatterOptions`](https://hexdocs.pm/localize_number_inputs/Localize.Inputs.Number.FormatterOptions.html) lists the AutoNumeric options a caller may set.

* **Changelog** — [CHANGELOG](https://hexdocs.pm/localize_number_inputs/changelog.html).

The full documentation is on [HexDocs](https://hexdocs.pm/localize_number_inputs).

## License

Apache License 2.0; see [LICENSE.md](https://github.com/elixir-localize/localize_number_inputs/blob/v0.5.1/LICENSE.md).

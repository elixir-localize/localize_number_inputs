defmodule Localize.Inputs.Number.Validator do
  @moduledoc """
  Server-side validation for parsed number values.

  * `validate_number/2` checks a number against `:min`, `:max`,
    `:decimals` and `:required`.

  * `validate_percent/2` does the same for a percent, with the
    bounds and decimals in percent figures (`max: 100`).

  * `validate_permille/2` does the same for a per mille, in per
    mille figures (`max: 1000`).

  * `validate_unit/2` checks a unit input's amount and that its
    unit is one the picker for the category offers.

  Each returns `:ok` or `{:error, %Localize.Inputs.ValidationError{}}`
  listing every failure. Values are parsed first with
  `Localize.Inputs.Number.Parser`.

  Pure Elixir, no Ecto dependency. The Ecto changeset bridge is
  in `Localize.Inputs.Number.Changeset`.

  """

  alias Localize.Inputs.Number.Parser
  alias Localize.Inputs.Number.Unit
  alias Localize.Inputs.ValidationError

  # A bound the validator cannot read: NaN passes every comparison.
  @no_bound Decimal.new("NaN")

  @doc """
  Validates a parsed number against bounds, precision, and
  required-ness.

  ### Arguments

  * `value` is a parsed number: a `Decimal`, an integer, a float,
    a string in canonical form such as `"15"`, or `nil`. A blank
    string is `nil`. Anything else, such as locale-formatted text
    (`"1,5"`), a binary that is not valid UTF-8 or a map, fails as
    not a number; parse it with
    `Localize.Inputs.Number.Parser.parse_number/2` first.

  * `options` is a keyword list of options.

  ### Options

  * `:required` — when `true`, `nil` is rejected.

  * `:min` — minimum allowed value: an integer, a float, a
    `Decimal` or a period-decimal string. A bound that is none of
    these, or a string that is not a decimal of at most 6144 digits, is
    ignored.

  * `:max` — maximum allowed value, read as `:min` is.

  * `:decimals` — maximum number of fractional digits. Trailing
    zeros are not counted, so `"1.50"` has one.

  ### Returns

  * `:ok` when every check passes.

  * `{:error, %Localize.Inputs.ValidationError{errors: [{atom(),
    String.t()}]}}` with one entry per failing check, in the
    order `:required`, `:number` (NaN, an infinity or a value that
    is not a number, which is not checked further), `:min`,
    `:max`, `:decimals`.
    `Localize.Inputs.Number.Changeset.validate_number/3` unpacks the
    entries into per-field changeset errors.

  * `{:error, %Localize.InvalidValueError{}}` when `options` is not
    a keyword list.

  ### Examples

      iex> Localize.Inputs.Number.Validator.validate_number(Decimal.new("5"), min: 1, max: 10)
      :ok

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_number(Decimal.new("15"), max: 10)
      iex> errors
      [{:max, "must be at most 10"}]

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_number(nil, required: true)
      iex> errors
      [{:required, "is required"}]

  """
  @spec validate_number(term(), Keyword.t()) ::
          :ok | {:error, ValidationError.t() | Localize.InvalidValueError.t()}
  def validate_number(value, options \\ []) do
    with :ok <- Parser.check_options(options) do
      []
      |> check_number(value, options)
      |> Enum.reverse()
      |> to_result()
    end
  end

  @doc """
  Validates a percent value against bounds, precision, and
  required-ness.

  The value is a fraction, as
  `Localize.Inputs.Number.Parser.parse_percent/2` returns it
  (`0.45`), and the options are percent figures, as
  `Localize.Inputs.Number.Components.percent_input/1` takes them:
  `max: 100` is 100%, and `decimals: 1` allows `45.5%`. The value
  is multiplied by 100 by moving its decimal point, so the checks
  are exact.

  ### Arguments

  * `value` is a `Decimal`, an integer, a float, a string in
    canonical form such as `"0.45"`, or `nil`. Anything else fails
    as not a number, as in `validate_number/2`.

  * `options` is a keyword list of options.

  ### Options

  * `:required` — when `true`, `nil` is rejected.

  * `:min` — minimum allowed percent figure.

  * `:max` — maximum allowed percent figure.

  * `:decimals` — maximum number of fractional digits of the
    percent figure. Trailing zeros are not counted, so `"45.000"`
    has none.

  ### Returns

  * `:ok` when every check passes.

  * `{:error, %Localize.Inputs.ValidationError{errors: [{atom(),
    String.t()}]}}` with one entry per failing check, as
    `validate_number/2` returns them, the bounds in the messages
    being percent figures.

  * `{:error, %Localize.InvalidValueError{}}` when `options` is not
    a keyword list.

  ### Examples

      iex> Localize.Inputs.Number.Validator.validate_percent(Decimal.new("0.45"), min: 0, max: 100)
      :ok

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_percent(Decimal.new("1.5"), max: 100)
      iex> errors
      [{:max, "must be at most 100"}]

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_percent(Decimal.new("0.4555"), decimals: 1)
      iex> errors
      [{:decimals, "must have at most 1 fractional digits"}]

  """
  @spec validate_percent(term(), Keyword.t()) ::
          :ok | {:error, ValidationError.t() | Localize.InvalidValueError.t()}
  def validate_percent(value, options \\ []) do
    value
    |> figure(2)
    |> validate_number(options)
  end

  @doc """
  Validates a per mille value against bounds, precision, and
  required-ness.

  The value is a fraction, as
  `Localize.Inputs.Number.Parser.parse_permille/2` returns it
  (`0.045`), and the options are per mille figures, as
  `Localize.Inputs.Number.Components.permille_input/1` takes them:
  `max: 1000` is 1000‰, and `decimals: 1` allows `45.5‰`. The value
  is multiplied by 1000 by moving its decimal point, so the checks
  are exact.

  ### Arguments

  * `value` is a `Decimal`, an integer, a float, a string in
    canonical form such as `"0.045"`, or `nil`. Anything else fails
    as not a number, as in `validate_number/2`.

  * `options` is a keyword list of options.

  ### Options

  * `:required` — when `true`, `nil` is rejected.

  * `:min` — minimum allowed per mille figure.

  * `:max` — maximum allowed per mille figure.

  * `:decimals` — maximum number of fractional digits of the per
    mille figure. Trailing zeros are not counted.

  ### Returns

  * `:ok` when every check passes.

  * `{:error, %Localize.Inputs.ValidationError{errors: [{atom(),
    String.t()}]}}` with one entry per failing check, as
    `validate_number/2` returns them, the bounds in the messages
    being per mille figures.

  * `{:error, %Localize.InvalidValueError{}}` when `options` is not
    a keyword list.

  ### Examples

      iex> Localize.Inputs.Number.Validator.validate_permille(Decimal.new("0.045"), min: 0, max: 1000)
      :ok

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_permille(Decimal.new("0.045"), max: 40)
      iex> errors
      [{:max, "must be at most 40"}]

  """
  @spec validate_permille(term(), Keyword.t()) ::
          :ok | {:error, ValidationError.t() | Localize.InvalidValueError.t()}
  def validate_permille(value, options \\ []) do
    value
    |> figure(3)
    |> validate_number(options)
  end

  @doc """
  Validates a unit-of-measure form submission.

  Accepts the `%{"amount" => ..., "unit" => ...}` map shape that
  `Localize.Inputs.Number.Components.unit_input/1` submits. Checks that
  the amount passes `validate_number/2` and that the unit is one
  a unit picker offers for the given category.

  ### Arguments

  * `value` is a `%{"amount" => amount, "unit" => unit}` map
    (string or atom keys), a bare amount (a `Decimal`, an
    integer or a string), `nil`, or `""`. The amount is checked
    as `validate_number/2` checks a value, so an amount that is
    not a number fails as not a number.

  * `options` is a keyword list of options.

  ### Options

  * `:category` — the unit category as a string (e.g. `"length"`).
    **Required.** The submitted unit must be one a unit picker
    offers for the category, as
    `Localize.Inputs.Number.Unit.all_unit_names/1` lists them;
    another unit of the category that Localize can build, such as
    `"meter-and-foot"`, is an error. Without a category a
    submitted unit is reported as an error.

  * `:required` — when `true`, a missing amount or unit is
    rejected. A blank unit (`""`) is a missing one.

  * `:min`, `:max`, `:decimals` — forwarded to `validate_number/2`.

  ### Returns

  * `:ok` on success.

  * `{:error, ValidationError.t()}` on any failure — combined
    amount-validation errors plus a `{:unit, "..."}` error if
    the unit is missing or not in the category.

  * `{:error, %Localize.InvalidValueError{}}` when `options` is not
    a keyword list.

  ### Examples

      iex> Localize.Inputs.Number.Validator.validate_unit(
      ...>   %{"amount" => Decimal.new("1.75"), "unit" => "meter"},
      ...>   category: "length"
      ...> )
      :ok

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_unit(
      ...>     %{"amount" => Decimal.new("1.75"), "unit" => "bogon"},
      ...>     category: "length"
      ...>   )
      iex> Keyword.get(errors, :unit) =~ "bogon"
      true

      iex> {:error, %Localize.Inputs.ValidationError{errors: errors}} =
      ...>   Localize.Inputs.Number.Validator.validate_unit(
      ...>     %{"amount" => Decimal.new("70"), "unit" => "kilogram"},
      ...>     category: "length"
      ...>   )
      iex> Keyword.get(errors, :unit) =~ "mass"
      true

  """
  @spec validate_unit(term(), Keyword.t()) ::
          :ok | {:error, ValidationError.t() | Localize.InvalidValueError.t()}
  def validate_unit(value, options \\ []) do
    with :ok <- Parser.check_options(options) do
      category = Keyword.get(options, :category)
      {amount, unit} = amount_and_unit(value)

      []
      |> check_number(amount, options)
      |> check_unit(unit, category, options)
      |> Enum.reverse()
      |> to_result()
    end
  end

  # The figure of a fraction, exactly: as a percent (`places` 2) 0.29 is
  # 29, and as a per mille (3) 0.029 is 29. A NaN, an infinity and
  # anything that is not a number are left as they are for
  # `validate_number/2` to report or pass.
  defp figure(%Decimal{coef: coef, exp: exp} = value, places) when is_integer(coef) do
    struct!(value, exp: exp + places)
  end

  defp figure(value, places) when is_integer(value) do
    value
    |> Decimal.new()
    |> figure(places)
  end

  defp figure(value, places) when is_float(value) do
    value
    |> Decimal.from_float()
    |> figure(places)
  end

  defp figure(value, places) when is_binary(value) do
    case Parser.parse_decimal(value) do
      {:ok, decimal} -> figure(decimal, places)
      :error -> value
    end
  end

  defp figure(value, _places) do
    value
  end

  defp to_result([]) do
    :ok
  end

  defp to_result([_ | _] = errors) do
    {:error, ValidationError.exception(errors: errors)}
  end

  # A submitted unit input is a map with "amount" and "unit" keys;
  # anything else is a bare amount. A `Decimal` is a struct, so it
  # is matched before the map clause, which would lose its amount.
  defp amount_and_unit(nil) do
    {nil, nil}
  end

  defp amount_and_unit("") do
    {nil, nil}
  end

  defp amount_and_unit(%Decimal{} = amount) do
    {amount, nil}
  end

  defp amount_and_unit(%{} = map) when not is_struct(map) do
    {Map.get(map, "amount") || Map.get(map, :amount), Map.get(map, "unit") || Map.get(map, :unit)}
  end

  defp amount_and_unit(bare) do
    {bare, nil}
  end

  defp check_unit(errors, nil, _category, options) do
    if Keyword.get(options, :required, false) do
      [{:unit, "unit is required"} | errors]
    else
      errors
    end
  end

  # A blank unit is a missing one, as the blank option of a select
  # submits it: before, it failed an optional input as an unknown
  # unit. A unit that is not a string, such as `:kilogram` or `5`,
  # is an error; before, it passed even with `required: true`.
  defp check_unit(errors, unit, category, options) when is_binary(unit) do
    if Parser.blank?(unit) do
      check_unit(errors, nil, category, options)
    else
      check_unit_name(errors, unit, category)
    end
  end

  defp check_unit(errors, unit, _category, _options) do
    [{:unit, "#{describe_unit(unit)} is not a unit name"} | errors]
  end

  defp check_unit_name(errors, unit, category) when not is_binary(category) do
    [{:unit, "#{describe_unit(unit)} cannot be checked without a unit category"} | errors]
  end

  # The unit must be one a picker for the category offers
  # (`Unit.all_unit_names/1`, which holds every unit of either list).
  # Before, any unit Localize could build in the category passed, so a
  # crafted submit could store `"meter-and-foot"`, `"100-meter"` or
  # `"1e6-meter"`, which no picker offers and an amount cannot mean.
  defp check_unit_name(errors, unit, category) do
    if unit in Unit.all_unit_names(category) do
      errors
    else
      [{:unit, unit_error(unit, Localize.Unit.unit_category(unit), category)} | errors]
    end
  end

  defp unit_error(unit, {:ok, actual}, category) when actual != category do
    "#{describe_unit(unit)} is a #{actual} unit, not #{category}"
  end

  defp unit_error(unit, _category_result, category) do
    "#{describe_unit(unit)} is not a known #{category} unit"
  end

  # A submitted unit is echoed in the message, so a long one is cut:
  # a 100 KB unit made a 4 KB message.
  defp describe_unit(unit) do
    inspect(unit, limit: 5, printable_limit: 60)
  end

  # A value that is not a number, such as text that is not a
  # canonical number or a binary that is not valid UTF-8, fails as
  # not a number. Before, it was compared as zero, so it passed
  # `:max` and failed `:min` with a misleading message. An infinity
  # fails as not finite, as the parsers refuse it and Ecto's
  # `:decimal` cast raises on it; before, it passed unless a bound
  # caught it. Neither is checked against the bounds.
  defp check_number(errors, value, options) do
    case number_value(value) do
      {:ok, %Decimal{coef: :NaN}} ->
        [{:number, "is not a number"} | errors]

      {:ok, %Decimal{coef: :inf}} ->
        [{:number, "is not a finite number"} | errors]

      {:ok, number} ->
        errors
        |> check_required(number, options)
        |> check_range(number, options)
        |> check_decimals(number, options)

      :error ->
        [{:number, "is not a number"} | errors]
    end
  end

  defp number_value(nil) do
    {:ok, nil}
  end

  defp number_value(%Decimal{} = value) do
    {:ok, value}
  end

  defp number_value(value) when is_integer(value) do
    {:ok, value}
  end

  defp number_value(value) when is_float(value) do
    {:ok, Decimal.from_float(value)}
  end

  # A blank string is a missing value, so a required one reports
  # `:required` rather than `:number`.
  defp number_value(value) when is_binary(value) do
    if Parser.blank?(value) do
      {:ok, nil}
    else
      Parser.parse_decimal(value)
    end
  end

  defp number_value(_value) do
    :error
  end

  defp check_required(errors, nil, options) do
    if Keyword.get(options, :required, false) do
      [{:required, "is required"} | errors]
    else
      errors
    end
  end

  defp check_required(errors, _value, _options) do
    errors
  end

  defp check_range(errors, nil, _options) do
    errors
  end

  defp check_range(errors, value, options) do
    errors
    |> maybe_check_min(value, Keyword.get(options, :min))
    |> maybe_check_max(value, Keyword.get(options, :max))
  end

  defp maybe_check_min(errors, _value, nil) do
    errors
  end

  defp maybe_check_min(errors, value, min) do
    if compare(value, min) == :lt do
      [{:min, "must be at least #{describe(min)}"} | errors]
    else
      errors
    end
  end

  defp maybe_check_max(errors, _value, nil) do
    errors
  end

  defp maybe_check_max(errors, value, max) do
    if compare(value, max) == :gt do
      [{:max, "must be at most #{describe(max)}"} | errors]
    else
      errors
    end
  end

  defp check_decimals(errors, nil, _options) do
    errors
  end

  defp check_decimals(errors, value, options) do
    case Keyword.get(options, :decimals) do
      nil ->
        errors

      max_decimals ->
        if decimal_places(value) > max_decimals do
          [{:decimals, "must have at most #{max_decimals} fractional digits"} | errors]
        else
          errors
        end
    end
  end

  defp compare(a, b) when is_integer(a) and is_integer(b) do
    cond do
      a < b -> :lt
      a > b -> :gt
      true -> :eq
    end
  end

  defp compare(a, b) do
    compare_decimals(to_decimal(a), to_decimal(b))
  end

  # NaN has no order, and `Decimal.compare/2` raises for it. A NaN
  # value is reported by `check_number/3`; a NaN bound, and a bound
  # `to_decimal/1` cannot read, is no bound.
  defp compare_decimals(a, b) do
    if Decimal.nan?(a) or Decimal.nan?(b) do
      :eq
    else
      Decimal.compare(a, b)
    end
  end

  defp to_decimal(%Decimal{} = value) do
    value
  end

  defp to_decimal(value) when is_integer(value) do
    Decimal.new(value)
  end

  # A bound comes from the caller's code, but a typo such as
  # `max: "1O0"`, or a string Decimal cannot read (`"1e7000"`), is no
  # bound: it is read as NaN, which every comparison passes, rather
  # than as zero, which rejected every positive value for `:max`.
  defp to_decimal(value) when is_binary(value) do
    case Parser.parse_decimal(value) do
      {:ok, decimal} -> decimal
      :error -> @no_bound
    end
  end

  defp to_decimal(value) when is_float(value) do
    Decimal.from_float(value)
  end

  defp to_decimal(_) do
    @no_bound
  end

  # Render a bound for an error message. A bound that is not a
  # number or a string, such as a typo'd `max: %{}`, is shown with
  # `inspect/1`, so the validator always returns cleanly. A number is
  # written in plain form (a float as `100000000000000000000`, not
  # `1.0e20`), and a `Decimal` too long for it, on which
  # `Decimal.to_string/2` raised, in scientific form.
  defp describe(value) when is_binary(value) do
    value
  end

  defp describe(value) when is_integer(value) do
    Integer.to_string(value)
  end

  defp describe(value) when is_float(value) do
    Localize.Inputs.Number.Parser.to_canonical(value)
  end

  defp describe(%Decimal{} = value) do
    Localize.Inputs.Number.Parser.to_canonical(value) || Decimal.to_string(value, :scientific)
  end

  defp describe(value) do
    inspect(value)
  end

  # Trailing zeros are not counted: "45.000000", as AutoNumeric's
  # `allow_decimal_padding` submits 45, has no fractional digits.
  defp decimal_places(%Decimal{coef: coef, exp: exp}) when is_integer(coef) and exp < 0 do
    significant_places(coef, -exp)
  end

  defp decimal_places(%Decimal{}) do
    0
  end

  defp decimal_places(value) when is_integer(value) do
    0
  end

  # The trailing zeros are counted on the coefficient's digits, in one
  # pass, rather than by dividing a huge coefficient once per zero.
  defp significant_places(0, _places) do
    0
  end

  defp significant_places(coef, places) do
    digits = Integer.to_string(coef)
    trailing_zeros = byte_size(digits) - byte_size(String.trim_trailing(digits, "0"))
    max(places - trailing_zeros, 0)
  end
end

defmodule Localize.Inputs.Number.FormatterOptions do
  @moduledoc """
  Validates the `:formatter_options` that
  `Localize.Inputs.Number.Components.number_input/1`,
  `Localize.Inputs.Number.Components.percent_input/1`,
  `Localize.Inputs.Number.Components.permille_input/1` and
  `Localize.Inputs.Number.Components.unit_input/1` pass to the
  AutoNumeric formatter in the `NumberInput` JS hook.

  The hook builds AutoNumeric's settings from the locale and the
  component's attributes. A caller can change how the field
  behaves while the user types — which key types a decimal
  separator, whether the decimals are padded, what focus selects —
  but not what the field writes: the decimal and group separators,
  the digit grouping, the minus sign and the number of decimals
  always come from the locale and the `:decimals` and `:integer`
  attributes, so the server reads the submitted number back with
  the same locale it wrote it in. AutoNumeric does not enforce
  `:min` and `:max`, which the validator checks. Those settings are
  not formatter options, and naming one is an unknown option.

  A field the hook formats with the locale's own digits, rather
  than with AutoNumeric, ignores the formatter options.

  ### Options

  Each option is the snake_case form of an
  [AutoNumeric option](https://github.com/autoNumeric/autoNumeric#options)
  of the same name.

  * `:decimal_character_alternative` — a key that types the locale's
    decimal separator, as a one-character string, or `nil` or
    `false` for none. The character is a punctuation mark or a
    symbol other than a dash, `+`, `−`, a parenthesis, or a percent
    or per mille sign: a letter, digit, space, combining mark or invisible
    character is not accepted, since AutoNumeric also reads it as
    the decimal separator in pasted text (with `"e"`, a pasted
    `"1e5"` reads as 1.5), and a pasted dash, `+`, `−` or `(45)` is
    read as a sign and a pasted percent or per mille sign is dropped. The default
    is `","` where the decimal separator is `"."`, and `"."`
    everywhere else, unless that character is the locale's group
    separator: in `en` and `de` there is none, so a typed `1,000` or
    `1.000` is a thousand. An alternative equal to the group
    separator is ignored. In pasted text one alternative and no
    decimal separator is the decimal separator; otherwise the
    alternative groups digits and is dropped.

  * `:allow_decimal_padding` — `true` pads the decimals to the
    field's decimal places (with `decimals={2}`, `1` is shown as
    `1.00`; a field without `:decimals` allows six), `false` does
    not, `:floats` pads only a number that has decimals, and a
    positive integer up to 6144 pads to that many decimals. The
    default is `false`.

  * `:always_allow_decimal_character` — `true` lets the user type a
    decimal separator in a field with no decimals. The default is
    `false`.

  * `:caret_position_on_focus` — `:start`, `:end`, `:decimal_left`
    or `:decimal_right`, or `nil` to leave the caret where the
    user clicked. It applies only when `:select_on_focus` is
    `false`. The default is `nil`.

  * `:select_on_focus` — `true` selects the number on focus. The
    default is `false`.

  * `:select_number_only` — `true` selects only the digits when the
    whole field is selected. The default is AutoNumeric's.

  * `:modify_value_on_wheel` — `true` lets the mouse wheel change
    the number. The default is `false`.

  * `:wheel_step` — how much the wheel changes the number: a
    number from `1.0e-308` to `1.0e308`, or `:progressive`.
    AutoNumeric reads it as a JavaScript number, and a step finer
    than the field's decimals changes nothing. The default is
    AutoNumeric's.

  * `:modify_value_on_up_down_arrow` — `true` lets the up and down
    arrow keys change the number. The default is AutoNumeric's.

  * `:up_down_step` — how much an arrow key changes the number: a
    number from `1.0e-308` to `1.0e308`, or `:progressive`, read as
    `:wheel_step` is. The default is AutoNumeric's.

  * `:empty_input_behavior` — what an empty field shows: `:focus`,
    `:press`, `:always`, `:zero` or `:null`. The default is
    AutoNumeric's.

  * `:leading_zero` — `:allow`, `:deny` or `:keep`. The default is
    AutoNumeric's.

  * `:on_invalid_paste` — what a paste AutoNumeric cannot read does:
    `:error`, `:ignore`, `:clamp`, `:truncate` or `:replace`. The
    default is `:clamp`.

  * `:show_only_numbers_on_focus` — `true` removes the group
    separators while the field has focus. The default is
    AutoNumeric's.

  * `:show_warnings` — `false` turns off the warnings AutoNumeric
    writes to the browser console about its settings. AutoNumeric
    4.10 writes one each time a field starts while decimal padding
    is off, the hook's default ("Setting 'allowDecimalPadding' to
    [false] will override the current 'decimalPlaces*' settings"),
    so `show_warnings: false` keeps the console quiet in
    production. The hook's own warnings, such as a locale
    AutoNumeric cannot format, are still written. The default is
    `true`, as in AutoNumeric.

  If AutoNumeric still refuses a combination of options, the hook
  logs a console warning and the field works as a plain input, as
  it does for a locale AutoNumeric cannot format.

  """

  alias Localize.Inputs.Number.FormatterOptionsError

  # The most decimals `:allow_decimal_padding` may pad to: no rendered
  # value has more (see `Localize.Inputs.Number.Parser.to_canonical/1`),
  # AutoNumeric pads no further than the field's decimal places, and
  # its padding costs time in proportion (10^8 took 2.5 s; 10^9
  # throws "Invalid string length").
  @max_padding 6144

  # A step AutoNumeric reads as a JavaScript number: below about 1e-323
  # it is 0, which AutoNumeric rejects (the field loses its formatting),
  # and above about 1.8e308 it is Infinity. The range is kept inside
  # both, where the number is finite and not zero.
  @min_step Decimal.new("1E-308")
  @max_step Decimal.new("1E+308")

  @caret_positions %{
    nil => nil,
    start: "start",
    end: "end",
    decimal_left: "decimalLeft",
    decimal_right: "decimalRight"
  }

  @empty_input_behaviors %{
    focus: "focus",
    press: "press",
    always: "always",
    zero: "zero",
    null: "null"
  }

  @leading_zeros %{allow: "allow", deny: "deny", keep: "keep"}

  @invalid_paste_behaviors %{
    error: "error",
    ignore: "ignore",
    clamp: "clamp",
    truncate: "truncate",
    replace: "replace"
  }

  # Each option: its AutoNumeric name, the kind of value it takes,
  # and how that kind is described in an error.
  @options %{
    decimal_character_alternative:
      {"decimalCharacterAlternative", :character,
       "a punctuation mark or symbol that is not a dash, sign, parenthesis, percent or per mille sign, nil or false"},
    allow_decimal_padding:
      {"allowDecimalPadding", :padding, "true, false, :floats or a positive integer up to 6144"},
    always_allow_decimal_character: {"alwaysAllowDecimalCharacter", :boolean, "a boolean"},
    caret_position_on_focus:
      {"caretPositionOnFocus", {:enum, @caret_positions},
       "nil, :start, :end, :decimal_left or :decimal_right"},
    select_on_focus: {"selectOnFocus", :boolean, "a boolean"},
    select_number_only: {"selectNumberOnly", :boolean, "a boolean"},
    modify_value_on_wheel: {"modifyValueOnWheel", :boolean, "a boolean"},
    wheel_step: {"wheelStep", :step, "a number from 1.0e-308 to 1.0e308 or :progressive"},
    modify_value_on_up_down_arrow: {"modifyValueOnUpDownArrow", :boolean, "a boolean"},
    up_down_step: {"upDownStep", :step, "a number from 1.0e-308 to 1.0e308 or :progressive"},
    empty_input_behavior:
      {"emptyInputBehavior", {:enum, @empty_input_behaviors},
       ":focus, :press, :always, :zero or :null"},
    leading_zero: {"leadingZero", {:enum, @leading_zeros}, ":allow, :deny or :keep"},
    on_invalid_paste:
      {"onInvalidPaste", {:enum, @invalid_paste_behaviors},
       ":error, :ignore, :clamp, :truncate or :replace"},
    show_only_numbers_on_focus: {"showOnlyNumbersOnFocus", :boolean, "a boolean"},
    show_warnings: {"showWarnings", :boolean, "a boolean"}
  }

  @typedoc "Formatter options as a caller gives them."
  @type options :: %{optional(atom()) => term()} | Keyword.t() | nil

  @typedoc "A validated option value, as AutoNumeric takes it."
  @type autonumeric_value :: boolean() | String.t() | pos_integer() | nil

  @typedoc "Validated options, keyed by AutoNumeric's option names."
  @type autonumeric_options :: %{String.t() => autonumeric_value()}

  @doc """
  Validates formatter options and returns them as AutoNumeric takes
  them.

  ### Arguments

  * `options` is a map or keyword list of the options listed in the
    module documentation, or `nil` for none.

  ### Returns

  * `{:ok, autonumeric_options}` — a map from AutoNumeric's option
    names to their values, or

  * `{:error, Localize.Inputs.Number.FormatterOptionsError.t()}` for the first
    option that is unknown or has a value it does not accept, or
    when `options` is not a map or a keyword list.

  ### Examples

      iex> Localize.Inputs.Number.FormatterOptions.validate(
      ...>   decimal_character_alternative: nil,
      ...>   allow_decimal_padding: true
      ...> )
      {:ok, %{"allowDecimalPadding" => true, "decimalCharacterAlternative" => nil}}

      iex> {:error, error} = Localize.Inputs.Number.FormatterOptions.validate(decimal_character: ",")
      iex> Exception.message(error)
      "Unknown formatter option :decimal_character"

  """
  @spec validate(options()) :: {:ok, autonumeric_options()} | {:error, FormatterOptionsError.t()}
  def validate(options) do
    case entries(options) do
      {:ok, entries} -> Enum.reduce_while(entries, {:ok, %{}}, &accumulate_entry/2)
      :error -> {:error, FormatterOptionsError.exception(reason: :not_options, value: options)}
    end
  end

  @doc """
  Returns the valid formatter options as the JSON object the JS hook
  reads from the `data-formatter-options` attribute.

  This is what the components render. It
  is render-path code, so it never raises: an unknown option or an
  invalid value is left out, as is the whole of `options` when it is
  not a map or a keyword list. Use `validate/1` to find out why an
  option was left out.

  ### Arguments

  * `options` is a map or keyword list of the options listed in the
    module documentation, or `nil` for none.

  ### Returns

  * A JSON object as a string, or

  * `nil` when no option is valid, so that the attribute is not
    rendered.

  ### Examples

      iex> Localize.Inputs.Number.FormatterOptions.encode(allow_decimal_padding: true, select_on_focus: "yes")
      ~s({"allowDecimalPadding":true})

      iex> Localize.Inputs.Number.FormatterOptions.encode(%{decimal_character_alternative: false})
      ~s({"decimalCharacterAlternative":null})

      iex> Localize.Inputs.Number.FormatterOptions.encode("decimal_character_alternative")
      nil

  """
  @spec encode(term()) :: String.t() | nil
  def encode(options) do
    case entries(options) do
      {:ok, entries} ->
        entries
        |> Enum.flat_map(&valid_entry/1)
        |> encode_entries()

      :error ->
        nil
    end
  end

  defp entries(nil) do
    {:ok, []}
  end

  defp entries(%_struct{}) do
    :error
  end

  defp entries(%{} = options) do
    {:ok, Map.to_list(options)}
  end

  defp entries(options) when is_list(options) do
    if Keyword.keyword?(options) do
      {:ok, options}
    else
      :error
    end
  end

  defp entries(_options) do
    :error
  end

  defp accumulate_entry({option, value}, {:ok, validated}) do
    case validate_entry(option, value) do
      {:ok, name, encoded} -> {:cont, {:ok, Map.put(validated, name, encoded)}}
      {:error, _error} = error -> {:halt, error}
    end
  end

  defp valid_entry({option, value}) do
    case validate_entry(option, value) do
      {:ok, name, encoded} -> [{name, encoded}]
      {:error, _error} -> []
    end
  end

  defp validate_entry(option, value) do
    case Map.fetch(@options, option) do
      {:ok, {name, kind, expected}} -> validate_value(option, name, kind, expected, value)
      :error -> {:error, FormatterOptionsError.exception(reason: :unknown_option, option: option)}
    end
  end

  defp validate_value(option, name, kind, expected, value) do
    case autonumeric_value(kind, value) do
      {:ok, encoded} ->
        {:ok, name, encoded}

      :error ->
        exception =
          FormatterOptionsError.exception(
            reason: :invalid_value,
            option: option,
            value: value,
            expected: expected
          )

        {:error, exception}
    end
  end

  defp autonumeric_value(:boolean, value) when is_boolean(value) do
    {:ok, value}
  end

  defp autonumeric_value(:character, value) when value in [nil, false] do
    {:ok, nil}
  end

  defp autonumeric_value(:character, value) when is_binary(value) do
    if character?(value) do
      {:ok, value}
    else
      :error
    end
  end

  defp autonumeric_value(:padding, value) when is_boolean(value) do
    {:ok, value}
  end

  defp autonumeric_value(:padding, :floats) do
    {:ok, "floats"}
  end

  defp autonumeric_value(:padding, value)
       when is_integer(value) and value > 0 and value <= @max_padding do
    {:ok, value}
  end

  defp autonumeric_value(:step, :progressive) do
    {:ok, "progressive"}
  end

  defp autonumeric_value(:step, value) when is_integer(value) and value > 0 do
    autonumeric_value(:step, Decimal.new(value))
  end

  defp autonumeric_value(:step, value) when is_float(value) and value > 0 do
    autonumeric_value(:step, Decimal.from_float(value))
  end

  # A finite, positive decimal in the range a JavaScript number holds,
  # written without an exponent as AutoNumeric requires.
  # `to_canonical/1` writes at most 6144 digits and is `nil` for a
  # wider value, which Decimal would raise writing out.
  defp autonumeric_value(:step, %Decimal{sign: 1, coef: coef} = value)
       when is_integer(coef) and coef > 0 do
    value
    |> Localize.Inputs.Number.Parser.to_canonical()
    |> step_text(value)
  end

  defp autonumeric_value({:enum, values}, value) do
    Map.fetch(values, value)
  end

  defp autonumeric_value(_kind, _value) do
    :error
  end

  # `to_canonical/1` has already refused a step wider than 6144 digits,
  # by its exponent, so the comparisons stay small.
  defp step_text(nil, _value) do
    :error
  end

  defp step_text(text, value) do
    if Decimal.compare(value, @min_step) != :lt and Decimal.compare(value, @max_step) != :gt do
      {:ok, text}
    else
      :error
    end
  end

  # A decimal-separator alternative is one punctuation mark or symbol.
  # AutoNumeric also splits pasted text on it, so a letter, digit,
  # space, combining mark or invisible character would change the
  # number pasted. The hook rewrites some characters in a paste before
  # AutoNumeric sees the alternative: dashes and a wrapping `(…)` become
  # the minus sign, a percent field drops `%`, `٪`, `﹪` and `％`
  # (every CLDR percent sign is `%` or `٪`) and a per mille field `‰`
  # and `؉`, so none of those can be the alternative either. The patterns are written inline: a compiled
  # regex cannot be stored in a module attribute on OTP 28 and later.
  defp character?(value) do
    String.valid?(value) and match?([_], String.codepoints(value)) and
      Regex.match?(~r/^[\p{P}\p{S}]$/u, value) and
      not Regex.match?(~r/^[\p{Pd}+\x{2212}()%\x{066A}\x{FE6A}\x{FF05}\x{2030}\x{0609}]$/u, value)
  end

  defp encode_entries([]) do
    nil
  end

  # `:json` writes `nil` as the string "nil", so AutoNumeric's
  # `null` is written as the atom `:null`.
  defp encode_entries([_ | _] = entries) do
    entries
    |> Map.new(&json_null/1)
    |> :json.encode()
    |> IO.iodata_to_binary()
  end

  defp json_null({name, nil}) do
    {name, :null}
  end

  defp json_null(entry) do
    entry
  end
end

defmodule Localize.Inputs.Number.Parser do
  @moduledoc """
  Front-door parser for locale-aware number form input.

  Delegates to `Localize.Number.Parser.parse/2`. The input layer
  does no parsing of its own — this module is a thin policy
  layer that adds form-input tolerance before forwarding: pasted
  dashes and accounting parentheses read as a minus sign. Space
  characters need no cleanup, since `Localize.Number.Parser.parse/2`
  reads any of them as the group separator in a locale that groups
  with a space.

  * `parse_number/2` reads a number input's text in the locale, as
    a `Decimal`, or an integer with `integer: true`.

  * `parse_percent/2` reads a percent input's figure and returns
    the fraction, so `"45"` is `Decimal.new("0.45")`.

  * `parse_permille/2` does the same for a per mille input, so
    `"45"` is `Decimal.new("0.045")`.

  * `to_canonical/1` writes a number in the plain form the
    components put in `data-amount` and the bound attributes.

  """

  # The most digits a number's plain form may have: decimal128's
  # largest exponent. Localize formats a `Decimal` beyond it as "∞",
  # and Decimal 3.2 will not write more than 6178 digits.
  @max_digits 6144

  # Whitespace and bidi controls only: what a field in a right-to-left
  # locale may hold once its digits are deleted (a direction mark
  # beside a minus sign stays behind).
  @blank ~r/\A[\s\p{Zs}\x{200E}\x{200F}\x{061C}\x{202A}-\x{202E}\x{2066}-\x{2069}]*\z/u

  @doc """
  Parses a locale-formatted number from a user-typed string.

  ### Arguments

  * `string` is the raw user input.

  * `options` is a keyword list of options.

  ### Options

  * `:locale` — the locale to interpret the string under.
    Defaults to `Localize.get_locale/0`.

  * `:integer` — when `true`, only integers are accepted.

  * `:number_system` — restricts the digits read to one number
    system, such as `:latn` or `:arabext`. By default a decimal
    digit of any system is read, except in a locale whose number
    system is algorithmic (`en-u-nu-roman`, `zh-u-nu-traditio`),
    which is read as `:latn`, as the inputs write it.

  * `:grouping` — `:sizes`, the default, refuses a group separator
    that does not stand where the locale groups digits, so a
    mistyped decimal separator is an error rather than a different
    number: `"12.50"` in `de` is refused, not read as 1250. `nil`
    reads groups leniently, as `Localize.Number.Parser.parse/2`
    does by default.

  ### Returns

  * `{:ok, Decimal.t()}` (or `{:ok, integer()}` when
    `integer: true`).

  * `{:ok, nil}` for blank input: `nil`, or a string of only
    whitespace and direction marks.

  * `{:error, Exception.t()}` when the string is not a number in
    the locale (a binary that is not valid UTF-8, and a word such
    as `"NaN"` or `"Infinity"`, is a `Localize.InvalidValueError`,
    as other text is), the locale is not valid, the input is not a
    string, or `options` is not a keyword list (a
    `Localize.InvalidValueError`).

  ### Examples

      iex> Localize.Inputs.Number.Parser.parse_number("1,234.56", locale: :en)
      {:ok, Decimal.new("1234.56")}

      iex> Localize.Inputs.Number.Parser.parse_number("1.234,56", locale: :de)
      {:ok, Decimal.new("1234.56")}

      iex> Localize.Inputs.Number.Parser.parse_number("", locale: :en)
      {:ok, nil}

      iex> Localize.Inputs.Number.Parser.parse_number("(1,234.56)", locale: :en)
      {:ok, Decimal.new("-1234.56")}

      iex> result = Localize.Inputs.Number.Parser.parse_number("12.50", locale: :de)
      iex> match?({:error, %Localize.InvalidValueError{}}, result)
      true

      iex> Localize.Inputs.Number.Parser.parse_number("12.50", locale: :de, grouping: nil)
      {:ok, Decimal.new("1250")}

  """
  @spec parse_number(String.t() | nil, Keyword.t()) ::
          {:ok, Decimal.t() | integer() | nil} | {:error, Exception.t()}
  def parse_number(string, options \\ []) do
    with :ok <- check_options(options) do
      number_from(string, options)
    end
  end

  @doc """
  Parses a locale-formatted percent from a user-typed string and
  returns its value: `"45"` and `"45 %"` are `0.45`.

  The string is the figure `Localize.Inputs.Number.Components.percent_input/1`
  submits, with or without the locale's percent sign, which may stand
  before or after it. The figure is divided by 100 by moving the
  decimal point, so the value is exact: `"29"` is `Decimal.new("0.29")`.

  ### Arguments

  * `string` is the raw user input.

  * `options` is a keyword list of options.

  ### Options

  * `:locale` — the locale to interpret the string under.
    Defaults to `Localize.get_locale/0`.

  * `:number_system` — restricts the digits read to one number
    system, such as `:latn` or `:arabext`. By default a decimal
    digit of any system is read, except in a locale whose number
    system is algorithmic (`en-u-nu-roman`, `zh-u-nu-traditio`),
    which is read as `:latn`, as the inputs write it.

  * `:grouping` — `:sizes`, the default, refuses a group separator
    that does not stand where the locale groups digits, so a
    mistyped decimal separator is an error rather than a different
    number: `"12.50"` in `de` is refused, not read as 1250. `nil`
    reads groups leniently, as `Localize.Number.Parser.parse/2`
    does by default.

  ### Returns

  * `{:ok, Decimal.t()}`, the value as a fraction.

  * `{:ok, nil}` for blank input: `nil`, or a string of only
    whitespace and direction marks.

  * `{:error, Exception.t()}` when the string is not a percent in
    the locale (a binary that is not valid UTF-8, and a word such
    as `"NaN"` or `"Infinity"`, is a `Localize.InvalidValueError`,
    as other text is), the locale is not valid, the input is not a
    string, or `options` is not a keyword list (a
    `Localize.InvalidValueError`).

  ### Examples

      iex> Localize.Inputs.Number.Parser.parse_percent("45", locale: :en)
      {:ok, Decimal.new("0.45")}

      iex> Localize.Inputs.Number.Parser.parse_percent("12,5 %", locale: :de)
      {:ok, Decimal.new("0.125")}

      iex> Localize.Inputs.Number.Parser.parse_percent("%45", locale: :tr)
      {:ok, Decimal.new("0.45")}

      iex> Localize.Inputs.Number.Parser.parse_percent("", locale: :en)
      {:ok, nil}

  """
  @spec parse_percent(String.t() | nil, Keyword.t()) ::
          {:ok, Decimal.t() | nil} | {:error, Exception.t()}
  def parse_percent(string, options \\ []) do
    with :ok <- check_options(options) do
      fraction_from(string, :percent, options)
    end
  end

  @doc """
  Parses a locale-formatted per mille from a user-typed string and
  returns its value: `"45"` and `"45 ‰"` are `0.045`.

  The string is the figure `Localize.Inputs.Number.Components.permille_input/1`
  submits, with or without the locale's per mille sign, which stands
  where the locale's percent pattern puts the percent sign. The figure
  is divided by 1000 by moving the decimal point, so the value is
  exact: `"29"` is `Decimal.new("0.029")`.

  ### Arguments

  * `string` is the raw user input.

  * `options` is a keyword list of options.

  ### Options

  * `:locale`, `:number_system` and `:grouping` — as for
    `parse_percent/2`.

  ### Returns

  * `{:ok, Decimal.t()}`, the value as a fraction.

  * `{:ok, nil}` for blank input: `nil`, or a string of only
    whitespace and direction marks.

  * `{:error, Exception.t()}` when the string is not a per mille
    in the locale, the locale is not valid, the input is not a
    string, or `options` is not a keyword list (a
    `Localize.InvalidValueError`).

  ### Examples

      iex> Localize.Inputs.Number.Parser.parse_permille("45", locale: :en)
      {:ok, Decimal.new("0.045")}

      iex> Localize.Inputs.Number.Parser.parse_permille("12,5 ‰", locale: :de)
      {:ok, Decimal.new("0.0125")}

      iex> Localize.Inputs.Number.Parser.parse_permille("‰45", locale: :tr)
      {:ok, Decimal.new("0.045")}

      iex> Localize.Inputs.Number.Parser.parse_permille("", locale: :en)
      {:ok, nil}

  """
  @spec parse_permille(String.t() | nil, Keyword.t()) ::
          {:ok, Decimal.t() | nil} | {:error, Exception.t()}
  def parse_permille(string, options \\ []) do
    with :ok <- check_options(options) do
      fraction_from(string, :permille, options)
    end
  end

  @doc """
  Normalises a parsed value to its canonical period-decimal
  string form — what a JS-driven form submission expects.

  ### Arguments

  * `value` is a `Decimal`, an integer, a float, or `nil`.

  ### Returns

  * A binary in canonical period-decimal form, or

  * `nil` when the input is `nil`, not a number, or has more than
    6144 digits in its plain form.

  A zero is written without a sign or padding: `0E+5` and `-0` are
  `"0"`, and `0.000` keeps its fraction digits as `"0.000"`.

  ### Examples

      iex> Localize.Inputs.Number.Parser.to_canonical(Decimal.new("1234.56"))
      "1234.56"

      iex> Localize.Inputs.Number.Parser.to_canonical(1.5)
      "1.5"

      iex> Localize.Inputs.Number.Parser.to_canonical(Decimal.new("0E+5"))
      "0"

      iex> Localize.Inputs.Number.Parser.to_canonical(nil)
      nil

  """
  @spec to_canonical(term()) :: String.t() | nil
  def to_canonical(nil) do
    nil
  end

  def to_canonical(value) when is_integer(value) do
    if representable?(value) do
      Integer.to_string(value)
    end
  end

  # Decimal writes a zero with a positive exponent padded (`0E+5` as
  # "000000") and keeps a negative zero's sign.
  def to_canonical(%Decimal{coef: 0, exp: exp}) when exp >= 0 or exp < -@max_digits do
    "0"
  end

  def to_canonical(%Decimal{coef: 0} = value) do
    Decimal.to_string(%{value | sign: 1}, :normal)
  end

  def to_canonical(%Decimal{} = value) do
    if representable?(value) do
      Decimal.to_string(value, :normal)
    end
  end

  def to_canonical(value) when is_float(value) do
    value
    |> Decimal.from_float()
    |> to_canonical()
  end

  def to_canonical(_value) do
    nil
  end

  @doc false
  # Reads a whole string as a plain or scientific decimal ("12.5",
  # "-1E+40"), as `to_canonical/1` writes one, up to `@max_digits`
  # significant digits. `Decimal.parse/1` stops at 34 digits, so the
  # validators called a 40-digit number this module returns "not a
  # number" and ignored a bound that long.
  @spec parse_decimal(binary()) :: {:ok, Decimal.t()} | :error
  def parse_decimal(text) when is_binary(text) do
    case Decimal.parse(text, max_digits: @max_digits) do
      {decimal, ""} -> {:ok, decimal}
      _other -> :error
    end
  end

  @doc false
  # Whether a string is blank: only whitespace and direction marks.
  # A binary that is not valid UTF-8 is not blank, and is not given
  # to the regex, which raises on one.
  @spec blank?(binary()) :: boolean()
  def blank?(string) when is_binary(string) do
    String.valid?(string) and Regex.match?(@blank, string)
  end

  @doc false
  # Whether a number can be written out in its plain form: it is
  # finite and has at most `@max_digits` digits. The exponent is
  # checked before the coefficient is measured, so `1e1000000` costs
  # nothing.
  @spec representable?(term()) :: boolean()
  def representable?(%Decimal{coef: coef, exp: exp}) when is_integer(coef) do
    abs(exp) <= @max_digits and plain_digits(coef, exp) <= @max_digits
  end

  def representable?(value) when is_integer(value) do
    digit_count(value) <= @max_digits
  end

  def representable?(value) when is_float(value) do
    true
  end

  def representable?(_value) do
    false
  end

  @doc false
  # Options must be a proper keyword list. Anything else (a map, an
  # atom, a list of other terms, an improper list) is an error the
  # caller can see, never a raise from `Keyword` and never silently
  # ignored. Shared by the validators and `Unit.unit_for_locale/2`.
  @spec check_options(term()) :: :ok | {:error, Localize.InvalidValueError.t()}
  def check_options(options) do
    if Keyword.keyword?(options) do
      :ok
    else
      {:error,
       Localize.InvalidValueError.exception(
         value: options,
         expected: "a keyword list of options"
       )}
    end
  end

  @doc false
  # Map pasted dashes to a minus sign and trim. Pure, no locale
  # awareness. A binary that is not valid UTF-8 is returned as it
  # is: the accounting-parentheses regex raises on one, and
  # `Localize.Number.Parser.parse/2` already rejects it with a
  # `Localize.InvalidValueError`, as it does any other text that
  # is not a number.
  @spec normalize(binary()) :: binary()
  def normalize(string) when is_binary(string) do
    if String.valid?(string) do
      string
      |> String.replace("\u2212", "-")
      |> String.replace("\u2013", "-")
      |> String.replace("\u2014", "-")
      |> String.trim()
      |> strip_accounting_parens()
    else
      string
    end
  end

  defp number_from(nil, _options) do
    {:ok, nil}
  end

  defp number_from(string, options) when is_binary(string) do
    if blank?(string) do
      {:ok, nil}
    else
      with {:ok, parser_options} <- localize_options(options) do
        string
        |> normalize()
        |> Localize.Number.Parser.parse(
          Keyword.put(parser_options, :number, number_kind(options))
        )
      end
    end
  end

  # Anything other than nil/binary: reject cleanly. Catches the
  # garbage-input case (atoms, maps, structs) without crashing
  # the caller — rule 2 from CLAUDE.md.
  defp number_from(other, _options) do
    {:error,
     ArgumentError.exception("parse_number/2 expects a binary or nil; got #{inspect(other)}")}
  end

  # A percent and a per mille are read by the locale's percent pattern,
  # with its percent or per mille sign, and divided by 100 or 1000.
  defp fraction_from(nil, _format, _options) do
    {:ok, nil}
  end

  defp fraction_from(string, format, options) when is_binary(string) do
    if blank?(string) do
      {:ok, nil}
    else
      with {:ok, parser_options} <- localize_options(options) do
        parser_options =
          parser_options
          |> Keyword.put(:number, :decimal)
          |> Keyword.put(:format, format)

        string
        |> normalize()
        |> Localize.Number.Parser.parse(parser_options)
      end
    end
  end

  defp fraction_from(other, format, _options) do
    {:error,
     ArgumentError.exception("parse_#{format}/2 expects a binary or nil; got #{inspect(other)}")}
  end

  # Groups are checked against the sizes the locale writes, so a mistyped
  # decimal separator is refused rather than read as a group separator:
  # "12.50" in `de` is not 1250. `grouping: nil` reads groups leniently.
  # The locale is validated once, here.
  defp localize_options(options) do
    locale = Keyword.get(options, :locale) || Localize.get_locale()

    with {:ok, language_tag} <- Localize.validate_locale(locale) do
      {:ok,
       options
       |> Keyword.take([:number_system, :grouping])
       |> Keyword.put(:locale, language_tag)
       |> Keyword.put_new(:grouping, :sizes)
       |> Keyword.put_new_lazy(:number_system, fn -> latn_for_algorithmic(language_tag) end)
       |> Keyword.reject(fn {_key, value} -> is_nil(value) end)}
    end
  end

  # An input in a locale whose number system is algorithmic (`:roman`,
  # `:hant`, …) is written in Latin digits with the locale's `:latn`
  # symbols and grouping (see `Symbols.input_number_system/1`), so it
  # is read the same way: under the algorithmic system's own patterns
  # the group sizes differ, and `ta-u-nu-traditio` refused "1,23,450".
  # A numeric system is not named, so a decimal digit of any system is
  # still read.
  defp latn_for_algorithmic(language_tag) do
    case Localize.Number.System.number_system_from_locale(language_tag) do
      {:ok, number_system} -> latn_unless_numeric(number_system)
      {:error, _exception} -> nil
    end
  end

  defp latn_unless_numeric(number_system) do
    case Localize.Number.System.number_system_digits(number_system) do
      {:ok, _digits} -> nil
      {:error, _exception} -> :latn
    end
  end

  # The digits of the plain form: "1000" for 1e3, "0.001" for 1e-3.
  defp plain_digits(coef, exp) when exp >= 0 do
    digit_count(coef) + exp
  end

  defp plain_digits(coef, exp) do
    count = digit_count(coef)

    if count > -exp do
      count
    else
      1 - exp
    end
  end

  # An integer of more than `@max_digits / 2` bytes has more than
  # `@max_digits` digits, so a huge one is not written out to count.
  defp digit_count(integer) do
    magnitude = abs(integer)

    if byte_size(:binary.encode_unsigned(magnitude)) > div(@max_digits, 2) do
      @max_digits + 1
    else
      magnitude
      |> Integer.to_string()
      |> byte_size()
    end
  end

  defp number_kind(options) do
    if Keyword.get(options, :integer, false) do
      :integer
    else
      :decimal
    end
  end

  defp strip_accounting_parens(string) do
    case Regex.run(~r/^\((.*)\)$/u, string) do
      [_, inner] -> "-" <> String.trim(inner)
      _ -> string
    end
  end
end

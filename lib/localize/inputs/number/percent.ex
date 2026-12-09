defmodule Localize.Inputs.Number.Percent do
  @moduledoc """
  Locale-derived display data for percent form inputs.

  Returns the locale's percent sign and where its CLDR percent
  pattern places it: before or after the figure, and the text
  between them. English writes `45%`, German `45 %` with a
  no-break space, Turkish `%45`, Basque `% 45`, Persian `۴۵٪`
  and Egyptian Arabic `٤٥٪` followed by an Arabic letter mark.
  `Localize.Inputs.Number.Components.percent_input/1` renders the
  sign beside its field from this data.

  The pattern comes from `Localize.Number.Format.formats_for/2`
  and is read with `Localize.Number.Format.Compiler.parse/1`; the
  sign comes from `Localize.Number.Symbol.number_symbols_for/2`,
  for the locale's number system.

  """

  alias Localize.Inputs.Number.NoNumberSymbolsError
  alias Localize.LanguageTag
  alias Localize.Number.Format
  alias Localize.Number.Format.Compiler
  alias Localize.Number.Symbol
  alias Localize.Number.System

  @typedoc """
  Percent display data resolved by `percent_for_locale/1`.

  * `:locale` — the matched locale id (atom), from the language
    tag's `:matched_locale_id`.

  * `:language_tag` — the full `t:Localize.LanguageTag.t/0`.

  * `:sign` — the locale's percent sign as CLDR writes it,
    bidi marks included (`"%"`, `"٪"`, `"\u200E%\u200E"` in `ar`).

  * `:position` — `:prefix` when the sign comes before the
    figure, `:suffix` when it follows it.

  * `:spacing` — the text between the sign and the figure,
    `""` or a no-break space.

  * `:figure_format` — the number part of the percent pattern,
    such as `"#,##0"` or `"#,##,##0"`, with which the figure is
    formatted.

  * `:grouping` — the figure's integer digit grouping in that
    pattern, `%{first: 3, rest: 3}` for `"#,##0"`. It can differ
    from the grouping of a plain number: Bengali groups a number
    `1,23,456` and a percent `123,456%`.

  """
  @type t :: %__MODULE__{
          locale: atom(),
          language_tag: LanguageTag.t(),
          sign: String.t(),
          position: :prefix | :suffix,
          spacing: String.t(),
          figure_format: String.t(),
          grouping: %{first: non_neg_integer(), rest: non_neg_integer()}
        }

  defstruct [:locale, :language_tag, :sign, :position, :spacing, :figure_format, :grouping]

  @doc """
  Resolves percent display data for the given locale.

  ### Arguments

  * `locale` is a locale identifier (atom, string, or
    `t:Localize.LanguageTag.t/0`). Defaults to
    `Localize.get_locale/0`.

  ### Returns

  * `{:ok, t()}` on success.

  * `{:error, Exception.t()}` when the locale can't be parsed
    (`Localize.InvalidLocaleError`), the number system can't be
    resolved, the locale has no percent sign
    (`Localize.Inputs.Number.NoNumberSymbolsError`), or its
    percent pattern can't be loaded or read.

  ### Examples

      iex> {:ok, percent} = Localize.Inputs.Number.Percent.percent_for_locale(:en)
      iex> {percent.sign, percent.position, percent.spacing}
      {"%", :suffix, ""}

      iex> {:ok, percent} = Localize.Inputs.Number.Percent.percent_for_locale(:de)
      iex> {percent.sign, percent.position, percent.spacing}
      {"%", :suffix, "\u00A0"}

      iex> {:ok, percent} = Localize.Inputs.Number.Percent.percent_for_locale(:tr)
      iex> {percent.sign, percent.position, percent.spacing}
      {"%", :prefix, ""}

      iex> {:ok, percent} = Localize.Inputs.Number.Percent.percent_for_locale(:fa)
      iex> {percent.sign, percent.position}
      {"٪", :suffix}

      iex> {:ok, percent} = Localize.Inputs.Number.Percent.percent_for_locale(:bn)
      iex> {percent.figure_format, percent.grouping}
      {"#,##0", %{first: 3, rest: 3}}

  """
  @spec percent_for_locale(LanguageTag.t() | atom() | String.t() | nil) ::
          {:ok, t()} | {:error, Exception.t()}
  def percent_for_locale(locale \\ nil) do
    with {:ok, language_tag} <- Localize.validate_locale(locale || Localize.get_locale()),
         {:ok, number_system} <- System.number_system_from_locale(language_tag),
         {:ok, sign} <- percent_sign(language_tag, number_system),
         {:ok, formats} <- Format.formats_for(language_tag, number_system),
         {:ok, tokens} <- positive_tokens(formats),
         figure_format = figure_format(tokens),
         {:ok, metadata} <- Compiler.format_to_metadata(figure_format) do
      {position, spacing} = placement(tokens)

      {:ok,
       struct!(__MODULE__,
         locale: language_tag.matched_locale_id,
         language_tag: language_tag,
         sign: sign,
         position: position,
         spacing: spacing,
         figure_format: figure_format,
         grouping: metadata.grouping.integer
       )}
    end
  end

  # ── internal ────────────────────────────────────────────────

  defp percent_sign(language_tag, number_system) do
    case Symbol.number_symbols_for(language_tag, number_system) do
      {:ok, %{percent_sign: sign}} when is_binary(sign) and sign != "" ->
        {:ok, sign}

      _other ->
        {:error,
         NoNumberSymbolsError.exception(
           locale: language_tag.matched_locale_id,
           number_system: number_system
         )}
    end
  end

  # The tokens of the positive half of the percent pattern, such as
  # `[percent: "%", literal: "\u00A0", format: "#,##0"]` for `eu`.
  defp positive_tokens(%{percent: pattern}) when is_binary(pattern) do
    case Compiler.parse(pattern) do
      {:ok, compiled} -> {:ok, Keyword.get(compiled, :positive, [])}
      {:error, _reason} = error -> error
    end
  end

  defp positive_tokens(formats) do
    {:error,
     Localize.InvalidValueError.exception(
       value: formats,
       expected: "number formats with a percent pattern"
     )}
  end

  # The number part of the pattern, `"#,##0"` in `"#,##0%"`. A pattern
  # with none, which CLDR does not ship, formats the figure as `"#,##0"`.
  defp figure_format(tokens) do
    case Keyword.get(tokens, :format) do
      format when is_binary(format) -> format
      _other -> "#,##0"
    end
  end

  # The sign's side of the figure and the literal text between them. A
  # pattern with no percent token, which CLDR does not ship, is read as a
  # suffix with no spacing.
  defp placement(tokens) do
    keys = Keyword.keys(tokens)
    percent_index = Enum.find_index(keys, &(&1 == :percent))
    format_index = Enum.find_index(keys, &(&1 == :format))
    placement(tokens, percent_index, format_index)
  end

  defp placement(tokens, percent_index, format_index)
       when is_integer(percent_index) and is_integer(format_index) do
    {low, high} = Enum.min_max([percent_index, format_index])
    between = Enum.slice(tokens, (low + 1)..(high - 1)//1)
    spacing = for {:literal, text} <- between, is_binary(text), into: "", do: text

    if percent_index < format_index do
      {:prefix, spacing}
    else
      {:suffix, spacing}
    end
  end

  defp placement(_tokens, _percent_index, _format_index) do
    {:suffix, ""}
  end
end

defmodule Localize.Inputs.Number.Symbols do
  @moduledoc """
  Locale-derived display data for number form inputs.

  Returns the decimal/grouping separator characters, the active
  number system and its digits, the locale's minus sign and its
  digit grouping — everything a JS hook needs to render a number
  in the user's locale.

  All locale lookups go through `Localize.validate_locale/1`;
  the resulting `t:Localize.LanguageTag.t/0`'s
  `:matched_locale_id` is the id reported back. Number
  system resolution goes through
  `Localize.Number.System.number_system_from_locale/1` so
  Arabic-Indic, Persian, and other non-Latin digit systems work
  out of the box.

  An algorithmic number system (`:roman`, `:hant`, `:hebr`, … as
  requested by `en-u-nu-roman`, or by `zh-u-nu-traditio`) writes a
  number as words or letters that cannot be typed and that the
  parser does not read back, so an input in such a locale uses the
  Latin digits and the locale's `:latn` symbols instead.

  """

  alias Localize.Inputs.Number.NoNumberSymbolsError
  alias Localize.LanguageTag
  alias Localize.Number.Format
  alias Localize.Number.Format.Compiler
  alias Localize.Number.Symbol
  alias Localize.Number.System

  @typedoc """
  Locale display data resolved by `number_for_locale/1`.

  * `:locale` — the matched locale id (atom): the configured
    locale whose data serves the request, from the language
    tag's `:matched_locale_id`.

  * `:language_tag` — the full `t:Localize.LanguageTag.t/0`.

  * `:number_system` — the active number system (`:latn`,
    `:arab`, `:arabext`, …), which is `:latn` where the locale's
    own system is algorithmic.

  * `:digits` — the ten digits of the number system, zero to
    nine, as one string (`"0123456789"` for `:latn`,
    `"۰۱۲۳۴۵۶۷۸۹"` for `:arabext`).

  * `:decimal` — the locale's decimal separator character.

  * `:group` — the locale's grouping separator character.

  * `:minus_sign` — the locale's minus sign character.

  * `:grouping` — the integer digit grouping of the standard
    number format of the locale in `:number_system`, which is how
    the components render a number: `:first` is the size of the group
    next to the decimal separator and `:rest` the size of every
    group to its left (`%{first: 3, rest: 3}` for `1,234,567`,
    `%{first: 3, rest: 2}` for `12,34,567`).

  """
  @type t :: %__MODULE__{
          locale: atom(),
          language_tag: LanguageTag.t(),
          number_system: atom(),
          digits: String.t(),
          decimal: String.t(),
          group: String.t(),
          minus_sign: String.t(),
          grouping: %{first: non_neg_integer(), rest: non_neg_integer()}
        }

  defstruct [
    :locale,
    :language_tag,
    :number_system,
    :digits,
    :decimal,
    :group,
    :minus_sign,
    :grouping
  ]

  @doc """
  Resolves display data for the given locale.

  ### Arguments

  * `locale` is a locale identifier (atom, string, or
    `t:Localize.LanguageTag.t/0`). Defaults to
    `Localize.get_locale/0`.

  ### Returns

  * `{:ok, t()}` on success.

  * `{:error, Exception.t()}` when the locale can't be parsed
    (`Localize.InvalidLocaleError`), the number system can't be
    resolved, no symbols are available
    (`Localize.Inputs.Number.NoNumberSymbolsError`), or the
    locale's number formats can't be loaded.

  ### Examples

      iex> {:ok, info} = Localize.Inputs.Number.Symbols.number_for_locale(:en)
      iex> {info.decimal, info.group, info.number_system}
      {".", ",", :latn}

      iex> {:ok, info} = Localize.Inputs.Number.Symbols.number_for_locale(:de)
      iex> {info.decimal, info.group}
      {",", "."}

      iex> {:ok, info} = Localize.Inputs.Number.Symbols.number_for_locale(:hi)
      iex> info.grouping
      %{first: 3, rest: 2}

      iex> {:ok, info} = Localize.Inputs.Number.Symbols.number_for_locale("te-u-nu-telu")
      iex> info.grouping
      %{first: 3, rest: 3}

      iex> {:ok, info} = Localize.Inputs.Number.Symbols.number_for_locale(:fa)
      iex> {info.number_system, info.digits}
      {:arabext, "۰۱۲۳۴۵۶۷۸۹"}

  """
  @spec number_for_locale(LanguageTag.t() | atom() | String.t() | nil) ::
          {:ok, t()} | {:error, Exception.t()}
  def number_for_locale(locale \\ nil) do
    with {:ok, language_tag} <- Localize.validate_locale(locale || Localize.get_locale()),
         {:ok, number_system} <- input_number_system(language_tag),
         {:ok, digits} <- System.number_system_digits(number_system),
         {:ok, symbols} <- resolve_symbols(language_tag, number_system),
         {:ok, decimal} <- symbol_string(symbols.decimal, language_tag, number_system),
         {:ok, group} <- symbol_string(symbols.group, language_tag, number_system),
         {:ok, minus_sign} <- symbol_string(symbols.minus_sign, language_tag, number_system),
         {:ok, grouping} <- integer_grouping(language_tag, number_system) do
      {:ok,
       struct!(__MODULE__,
         locale: language_tag.matched_locale_id,
         language_tag: language_tag,
         number_system: number_system,
         digits: digits,
         decimal: decimal,
         group: group,
         minus_sign: minus_sign,
         grouping: grouping
       )}
    end
  end

  # The number system an input works in: the locale's own, or `:latn`
  # where that is algorithmic (`:hant`, `:roman`, …) and has no ten
  # digits to type. The components, `Percent` and the parsers share it,
  # so what is rendered is what is read back.
  @doc false
  @spec input_number_system(LanguageTag.t()) :: {:ok, atom()} | {:error, Exception.t()}
  def input_number_system(%LanguageTag{} = language_tag) do
    with {:ok, number_system} <- System.number_system_from_locale(language_tag) do
      case System.number_system_digits(number_system) do
        {:ok, _digits} -> {:ok, number_system}
        {:error, _exception} -> {:ok, :latn}
      end
    end
  end

  # ── internal ────────────────────────────────────────────────

  # The grouping of the standard pattern in the input's number system:
  # the one `Localize.Number.to_string/2` writes. A locale can group
  # its own digits unlike Latin ones (`te-u-nu-telu` groups in threes,
  # `te` in 3,2), and `Format.default_grouping_for/1` reads only the
  # locale's default system.
  defp integer_grouping(language_tag, number_system) do
    with {:ok, formats} <- Format.formats_for(language_tag, number_system),
         {:ok, metadata} <- Compiler.format_to_metadata(formats.standard) do
      {:ok, metadata.grouping.integer}
    end
  end

  defp resolve_symbols(language_tag, number_system) do
    case Symbol.number_symbols_for(language_tag, number_system) do
      {:ok, symbols} -> {:ok, symbols}
      {:error, _} -> default_system_symbols(language_tag, number_system)
    end
  end

  # CLDR doesn't always populate symbols for every (locale, system)
  # pair. Fall back to the locale's *default* number system — the
  # value at the `:default` key of
  # `Localize.Number.System.number_systems_for/1` (e.g. `:latn` for
  # `en`, `:arabext` for `fa`).
  defp default_system_symbols(language_tag, number_system) do
    case System.number_systems_for(language_tag) do
      {:ok, %{default: default_system}} when default_system != number_system ->
        language_tag
        |> Symbol.number_symbols_for(default_system)
        |> symbols_or_error(language_tag, number_system)

      _other ->
        {:error, no_symbols_error(language_tag, number_system)}
    end
  end

  defp symbols_or_error({:ok, symbols}, _language_tag, _number_system) do
    {:ok, symbols}
  end

  defp symbols_or_error(_result, language_tag, number_system) do
    {:error, no_symbols_error(language_tag, number_system)}
  end

  defp no_symbols_error(language_tag, number_system) do
    NoNumberSymbolsError.exception(
      locale: language_tag.matched_locale_id,
      number_system: number_system
    )
  end

  # Number-symbol fields are either a plain binary or a map of
  # variants keyed by `:standard` / `:accounting` / etc. Any other
  # shape is reported as missing symbols rather than raised, since
  # this runs on the components' render path.
  defp symbol_string(value, _language_tag, _number_system) when is_binary(value) do
    {:ok, value}
  end

  defp symbol_string(%{standard: value}, _language_tag, _number_system) when is_binary(value) do
    {:ok, value}
  end

  defp symbol_string(_value, language_tag, number_system) do
    {:error, no_symbols_error(language_tag, number_system)}
  end
end

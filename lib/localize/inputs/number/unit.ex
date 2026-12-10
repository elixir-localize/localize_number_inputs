defmodule Localize.Inputs.Number.Unit do
  @moduledoc """
  Locale-derived display data for unit form inputs.

  Mirrors `Localize.Inputs.Number.Symbols` but for the unit picker —
  resolves the locale's measurement system, the preferred unit
  list for a category in that system, and the full list of all
  known units in the category. Unit display names are localized
  via `Localize.Unit.display_name/2`.

  Categories are CLDR's unit quantities, the categories
  `Localize.Unit.unit_category/1` reports and
  `Localize.Inputs.Number.Validator.validate_unit/2` checks (e.g.
  `"length"`, `"volume"`, `"mass"`). Units of one category convert
  to one another, so second to week are `"duration"` and month,
  quarter, year, decade and century, which have no fixed length,
  are `"year-duration"`. The preferred-by-system map
  is a curated table per category, because CLDR's per-region
  preference data is keyed by *usage* (`:person_height`,
  `:road`, …) and value magnitude, not by a simple "units that
  belong to system X" predicate. The curated table covers the
  common categories; for everything else
  `preferred_unit_names/2` falls back to the full category list.

  The all-units list holds every unit Localize knows in the
  category: CLDR's units with their SI-prefixed variants that CLDR
  translates, such as `kilometer` and `milligram`.

  """

  alias Localize.LanguageTag

  @typedoc """
  Locale display data resolved by `unit_for_locale/2`.

  * `:locale` — the matched locale id (atom): the configured
    locale whose data serves the request, from the language
    tag's `:matched_locale_id`.

  * `:language_tag` — the full `t:Localize.LanguageTag.t/0`.

  * `:category` — the unit category as a string (e.g. `"length"`).

  * `:measurement_system` — the locale's default measurement
    system as an atom (`:metric`, `:us`, `:uk`), from
    `Localize.Unit.measurement_system_from_locale/2`, so the
    `-u-ms` keyword and the `-u-rg` region override apply.

  * `:unit` — the selected unit name as a string, or `nil` if
    the caller didn't specify one.

  * `:unit_display_name` — the localized display name of the
    selected unit, or `nil`.

  * `:preferred_units` — list of `{name, display_name}` tuples,
    the units in this category that belong to the locale's
    measurement system. Sorted in roughly small-to-large order
    where the curated table provides it; alphabetical otherwise.

  * `:all_units` — list of `{name, display_name}` tuples, every
    known unit in the category, sorted by display name (by code
    point, not by the locale's collation).

  No two units in either list have the same display name. Where
  CLDR names two units of a category alike in a locale, one is
  left out when it is the same quantity as another unit
  (`day-person` is `day`, `foodcalorie` is `kilocalorie`), and
  otherwise the short name, or the unit identifier, is added in
  parentheses.

  """
  @type t :: %__MODULE__{
          locale: atom(),
          language_tag: LanguageTag.t(),
          category: String.t(),
          measurement_system: atom(),
          unit: String.t() | nil,
          unit_display_name: String.t() | nil,
          preferred_units: [{String.t(), String.t()}],
          all_units: [{String.t(), String.t()}]
        }

  defstruct [
    :locale,
    :language_tag,
    :category,
    :measurement_system,
    :unit,
    :unit_display_name,
    :preferred_units,
    :all_units
  ]

  # Curated per-(category × system) preferred unit list. CLDR's
  # preference data is value-magnitude-dependent and keyed by
  # usage, so a flat "preferred for picker UI" table is more
  # useful here. Order is small-to-large within each system.
  @preferred_by_system %{
    "length" => %{
      metric: ~w(millimeter centimeter meter kilometer),
      us: ~w(inch foot yard mile),
      uk: ~w(inch foot yard mile)
    },
    "volume" => %{
      metric: ~w(milliliter centiliter liter),
      us: ~w(fluid-ounce cup pint quart gallon),
      uk: ~w(fluid-ounce-imperial pint-imperial gallon-imperial)
    },
    "mass" => %{
      metric: ~w(milligram gram kilogram tonne),
      us: ~w(ounce pound ton),
      uk: ~w(ounce pound stone ton)
    },
    "area" => %{
      metric: ~w(square-centimeter square-meter hectare square-kilometer),
      us: ~w(square-inch square-foot square-yard acre square-mile),
      uk: ~w(square-inch square-foot square-yard acre square-mile)
    },
    "temperature" => %{
      metric: ~w(celsius kelvin),
      us: ~w(fahrenheit celsius kelvin),
      uk: ~w(celsius fahrenheit kelvin)
    },
    # Month and year are not "duration" units in CLDR: they have no
    # fixed length, so they are a category of their own that does
    # not convert to seconds, and a "duration" picker that offered
    # them failed `Validator.validate_unit/2` on every submit.
    "duration" => %{
      metric: ~w(second minute hour day week),
      us: ~w(second minute hour day week),
      uk: ~w(second minute hour day week)
    },
    "year-duration" => %{
      metric: ~w(month quarter year decade century),
      us: ~w(month quarter year decade century),
      uk: ~w(month quarter year decade century)
    },
    "speed" => %{
      metric: ~w(meter-per-second kilometer-per-hour),
      us: ~w(mile-per-hour foot-per-second),
      uk: ~w(mile-per-hour)
    }
  }

  @doc """
  Resolves picker display data for the given locale + category.

  ### Arguments

  * `locale` is a locale identifier (atom, string, or
    `t:Localize.LanguageTag.t/0`). Defaults to
    `Localize.get_locale/0`.

  * `options` is a keyword list of options.

  ### Options

  * `:category` is a unit category string from
    `known_categories/0` (e.g. `"length"`). **Required.**

  * `:unit` is a specific unit name to also resolve display data
    for. Optional; a value that is not a string resolves no
    display name.

  * `:include_prefixed` — deprecated, and has no effect: the
    `:all_units` list always holds every unit in the category. It
    hid units whose names began with a prefix, which took out
    `kilogram` and `decade` and left `millimeter`.

  ### Returns

  * `{:ok, t()}` on success.

  * `{:error, Exception.t()}` when the locale can't be parsed
    (`Localize.InvalidLocaleError`), the category is missing or
    unknown (`ArgumentError`), or `options` is not a keyword list
    (`Localize.InvalidValueError`).

  ### Examples

      iex> {:ok, info} = Localize.Inputs.Number.Unit.unit_for_locale(:en, category: "length")
      iex> info.measurement_system
      :us

      iex> {:ok, info} = Localize.Inputs.Number.Unit.unit_for_locale(:fr, category: "length")
      iex> info.measurement_system
      :metric

      iex> {:ok, info} = Localize.Inputs.Number.Unit.unit_for_locale(:en, category: "length", unit: "meter")
      iex> info.unit
      "meter"

  """
  @spec unit_for_locale(LanguageTag.t() | atom() | String.t() | nil, Keyword.t()) ::
          {:ok, t()} | {:error, Exception.t()}
  def unit_for_locale(locale \\ nil, options) do
    with :ok <- Localize.Inputs.Number.Parser.check_options(options) do
      unit_info(locale, options)
    end
  end

  defp unit_info(locale, options) do
    category = Keyword.get(options, :category)
    selected = Keyword.get(options, :unit)

    with {:ok, language_tag} <- Localize.validate_locale(locale || Localize.get_locale()),
         :ok <- validate_category(category),
         {:ok, system} <- Localize.Unit.measurement_system_from_locale(language_tag) do
      preferred_pairs =
        category
        |> preferred_unit_names(system)
        |> name_pairs(language_tag)

      all_pairs =
        category
        |> all_unit_names()
        |> name_pairs(language_tag)

      plan = label_plan(Enum.uniq(all_pairs ++ preferred_pairs), language_tag)

      all_units =
        all_pairs
        |> apply_plan(plan)
        |> Enum.sort_by(&elem(&1, 1))

      {:ok,
       struct!(__MODULE__,
         locale: language_tag.matched_locale_id,
         language_tag: language_tag,
         category: category,
         measurement_system: system,
         unit: selected,
         unit_display_name: selected_label(selected, plan, language_tag),
         preferred_units: apply_plan(preferred_pairs, plan),
         all_units: all_units
       )}
    end
  end

  @doc """
  Returns the unit categories a picker can show.

  These are the categories of `Localize.Unit.known_units_by_category/0`,
  the ones `Localize.Unit.unit_category/1` reports for a unit, so
  every unit a picker lists passes
  `Localize.Inputs.Number.Validator.validate_unit/2` with the
  picker's category.

  ### Returns

  * A sorted list of category strings such as `"acceleration"`,
    `"length"` and `"year-duration"`.

  ### Examples

      iex> "length" in Localize.Inputs.Number.Unit.known_categories()
      true

      iex> "year-duration" in Localize.Inputs.Number.Unit.known_categories()
      true

  """
  @spec known_categories() :: [String.t()]
  def known_categories do
    Localize.Unit.known_units_by_category()
    |> Map.keys()
    |> Enum.sort()
  end

  @doc """
  Returns the curated preferred-unit names for a category in a
  measurement system.

  ### Arguments

  * `category` is a category string from `known_categories/0`.

  * `system` is a measurement system: `:metric`, `:us` or `:uk`.

  ### Returns

  * A list of unit name strings, smallest first. A curated
    category without a list for `system` answers its metric
    list; a category with no curation answers
    `all_unit_names(category)`, and an unknown category
    `[]`.

  ### Examples

      iex> Localize.Inputs.Number.Unit.preferred_unit_names("length", :us)
      ["inch", "foot", "yard", "mile"]

      iex> Localize.Inputs.Number.Unit.preferred_unit_names("length", :metric)
      ["millimeter", "centimeter", "meter", "kilometer"]

  """
  @spec preferred_unit_names(String.t(), atom()) :: [String.t()]
  def preferred_unit_names(category, system) do
    case Map.fetch(@preferred_by_system, category) do
      {:ok, by_system} ->
        Map.get(by_system, system, by_system[:metric] || all_unit_names(category))

      :error ->
        all_unit_names(category)
    end
  end

  @doc """
  Returns every known unit name in the given category: each unit
  Localize lists for it, and each unit `preferred_unit_names/2`
  offers for it in any measurement system (`foot-per-second`, a
  compound unit CLDR does not list).

  ### Arguments

  * `category` is a category string from `known_categories/0`.

  * `include_prefixed` is deprecated and ignored.

  ### Returns

  * A sorted list of unit name strings, or `[]` for an unknown
    category.

  ### Examples

      iex> "kilogram" in Localize.Inputs.Number.Unit.all_unit_names("mass")
      true

      iex> "decade" in Localize.Inputs.Number.Unit.all_unit_names("year-duration")
      true

      iex> Localize.Inputs.Number.Unit.all_unit_names("nonsense")
      []

  """
  @spec all_unit_names(String.t(), boolean()) :: [String.t()]
  def all_unit_names(category, _include_prefixed \\ false) do
    known =
      Localize.Unit.known_units_by_category()
      |> Map.get(category, [])

    (known ++ curated_unit_names(category))
    |> Enum.uniq()
    |> Enum.sort()
  end

  # Every unit the preferred lists offer for a category, in any
  # measurement system, so that the full list holds them too.
  defp curated_unit_names(category) do
    @preferred_by_system
    |> Map.get(category, %{})
    |> Map.values()
    |> List.flatten()
  end

  # ── internal ────────────────────────────────────────────────

  defp validate_category(category) do
    if category in known_categories() do
      :ok
    else
      {:error,
       ArgumentError.exception(
         "unknown unit category #{inspect(category)} — known categories: #{inspect(known_categories())}"
       )}
    end
  end

  defp name_pairs(unit_names, language_tag) do
    Enum.map(unit_names, fn name -> {name, localized_name(name, language_tag)} end)
  end

  # CLDR gives some units of a category the same name in a locale:
  # `day` and `day-person` are "days" in every locale, and `calorie`
  # and `foodcalorie`, 1000 times apart, are both "カロリー" in `ja`.
  # A picker that lists both cannot be read. Of the units that share
  # a name, those that are the same quantity are listed once (by the
  # shortest identifier, so `day`); one that is the same quantity as
  # a unit listed under another name is left out (`foodcalorie` in
  # `ja`, which is `kilocalorie`); any still left are told apart by
  # their short name, or else by their identifier. `dropped` maps a
  # left-out unit to the unit it is the same as, whose label it shows
  # when it is the selected unit; it is still a unit of the category.
  defp label_plan(pairs, language_tag) do
    pairs
    |> Enum.group_by(&elem(&1, 1), &elem(&1, 0))
    |> Enum.reduce(%{dropped: %{}, labels: %{}}, fn {name, units}, plan ->
      plan_group(name, units, pairs, language_tag, plan)
    end)
  end

  defp plan_group(_name, [_unit], _pairs, _language_tag, plan) do
    plan
  end

  defp plan_group(name, units, pairs, language_tag, plan) do
    others = for {unit, other_name} <- pairs, other_name != name, do: unit

    {kept, dropped} =
      units
      |> Enum.sort_by(&{String.length(&1), &1})
      |> Enum.reduce({[], plan.dropped}, &merge_same_quantity/2)

    {kept, dropped} =
      kept
      |> Enum.reverse()
      |> drop_offered_elsewhere(others, dropped)

    plan = %{plan | dropped: dropped}

    case kept do
      [_, _ | _] -> relabel(kept, name, language_tag, plan)
      _one -> plan
    end
  end

  defp merge_same_quantity(unit, {kept, dropped}) do
    case Enum.find(kept, &same_quantity?(&1, unit)) do
      nil -> {[unit | kept], dropped}
      same -> {kept, Map.put(dropped, unit, same)}
    end
  end

  defp drop_offered_elsewhere(kept, others, dropped) do
    Enum.reduce(kept, {kept, dropped}, fn unit, acc ->
      drop_if_offered(unit, acc, others)
    end)
  end

  defp drop_if_offered(unit, {[_, _ | _] = remaining, dropped} = acc, others) do
    case Enum.find(others, &same_quantity?(&1, unit)) do
      nil -> acc
      same -> {List.delete(remaining, unit), Map.put(dropped, unit, same)}
    end
  end

  defp drop_if_offered(_unit, acc, _others) do
    acc
  end

  defp relabel(kept, name, language_tag, plan) do
    short_names = Enum.map(kept, &short_name(&1, language_tag))

    suffixes =
      if length(Enum.uniq(short_names)) == length(kept) do
        short_names
      else
        kept
      end

    labels =
      kept
      |> Enum.zip(suffixes)
      |> Map.new(fn {unit, suffix} -> {unit, "#{name} (#{suffix})"} end)

    %{plan | labels: Map.merge(plan.labels, labels)}
  end

  defp apply_plan(pairs, plan) do
    for {unit, name} <- pairs, not Map.has_key?(plan.dropped, unit) do
      {unit, Map.get(plan.labels, unit, name)}
    end
  end

  # The label the selected unit shows: its own, or for a unit left
  # out of the lists the label of the unit it is the same as.
  defp selected_label(unit, plan, language_tag) when is_binary(unit) do
    shown = Map.get(plan.dropped, unit, unit)
    Map.get_lazy(plan.labels, shown, fn -> localized_name(shown, language_tag) end)
  end

  defp selected_label(_unit, _plan, _language_tag) do
    nil
  end

  defp same_quantity?(unit, other) do
    case Localize.Unit.new(1, unit) do
      {:ok, one} ->
        one
        |> Localize.Unit.convert(other)
        |> converts_to_one?()

      _error ->
        false
    end
  end

  defp converts_to_one?({:ok, %{value: value}}) do
    one?(value)
  end

  defp converts_to_one?(_result) do
    false
  end

  defp one?(value) when is_float(value) do
    abs(value - 1.0) < 1.0e-12
  end

  defp one?(value) when is_integer(value) do
    value == 1
  end

  defp one?(%Decimal{} = value) do
    Decimal.eq?(value, 1)
  end

  defp one?(_value) do
    false
  end

  defp short_name(unit, language_tag) do
    case Localize.Unit.display_name(unit, locale: language_tag, style: :short) do
      {:ok, name} when is_binary(name) and name != "" -> name
      _error -> unit
    end
  end

  # CLDR's display_name is a fully-formatted unit pattern that
  # depends on count/style. For a picker label we want the long
  # noun form. Falls back to a humanised version of the unit
  # name if CLDR doesn't carry the locale.
  defp localized_name(name, language_tag) do
    case Localize.Unit.display_name(name, locale: language_tag, style: :long) do
      {:ok, formatted} when is_binary(formatted) and formatted != "" -> formatted
      _ -> humanize(name)
    end
  end

  defp humanize(name) do
    name
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end
end

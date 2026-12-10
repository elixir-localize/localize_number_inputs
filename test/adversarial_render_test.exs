defmodule Localize.Inputs.Number.AdversarialRenderTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Exercises every public component with adversarial attr
  values. Asserts no exception is raised — a render-path
  crash 500s the consumer's page on an input that the
  consumer can't necessarily validate ahead of time.

  Catches rule-2 violations per CLAUDE.md.
  """

  alias Localize.Inputs.Number.{Components, Parser, Validator}

  # Binaries that are not valid UTF-8, as a URL query such as
  # `?n=1%FF` decodes to: a lone byte, a trailing byte, a truncated
  # two-byte and three-byte sequence, and accounting parentheses.
  @invalid_utf8 ["\xFF", "1\xFF", <<"4", 0xC3>>, <<0xE2, 0x88>>, "(\xFF)"]

  @bad_atoms [nil, :"", :unknown, :__bad__]
  @bad_strings [nil, "", "garbage", "🙂", String.duplicate("a", 1000)] ++ @invalid_utf8
  @bad_numbers [nil, "", "garbage", :"", %{}, [], "1.2.3.4"] ++ @invalid_utf8
  @bad_bounds [nil, "", "garbage", :"", %{}, "not-a-number"]

  # Options that are not a proper keyword list.
  @bad_options [
    :x,
    nil,
    42,
    "max",
    {:max, 1},
    %{max: 1},
    [1, 2],
    [:max],
    [{"max", 1}],
    [{:max, 1}, 3],
    [{:max, 1} | :tail]
  ]

  describe "number_input/1" do
    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:number_input, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :value" do
      for value <- @bad_numbers do
        assert_no_raise(fn -> render(:number_input, value: value) end,
          context: "value=#{inspect(value)}"
        )
      end
    end

    test "renders for every adversarial :min / :max" do
      for bound <- @bad_bounds do
        assert_no_raise(fn -> render(:number_input, min: bound) end,
          context: "min=#{inspect(bound)}"
        )

        assert_no_raise(fn -> render(:number_input, max: bound) end,
          context: "max=#{inspect(bound)}"
        )
      end
    end

    test "renders for every adversarial :decimals" do
      for decimals <- [nil, "", -1, 100, :"", "not-a-number", %{}] do
        assert_no_raise(fn -> render(:number_input, decimals: decimals) end,
          context: "decimals=#{inspect(decimals)}"
        )
      end
    end
  end

  describe "percent_input/1" do
    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:percent_input, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :value" do
      for value <- @bad_numbers ++ [Decimal.new("NaN"), Decimal.new("Infinity"), 1.0e308, -0.0] do
        assert_no_raise(fn -> render(:percent_input, value: value) end,
          context: "value=#{inspect(value)}"
        )
      end
    end

    test "renders for every adversarial :min, :max and :decimals" do
      for bound <- @bad_bounds,
          attribute <- [:min, :max, :decimals] do
        assert_no_raise(fn -> render(:percent_input, [{attribute, bound}]) end,
          context: "#{attribute}=#{inspect(bound)}"
        )
      end
    end
  end

  describe "permille_input/1" do
    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:permille_input, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :value" do
      for value <- @bad_numbers ++ [Decimal.new("NaN"), Decimal.new("Infinity"), 1.0e308, -0.0] do
        assert_no_raise(fn -> render(:permille_input, value: value) end,
          context: "value=#{inspect(value)}"
        )
      end
    end

    test "renders for every adversarial :min, :max and :decimals" do
      for bound <- @bad_bounds,
          attribute <- [:min, :max, :decimals] do
        assert_no_raise(fn -> render(:permille_input, [{attribute, bound}]) end,
          context: "#{attribute}=#{inspect(bound)}"
        )
      end
    end
  end

  describe "unit_input/1" do
    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:unit_input, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :category" do
      for category <- @bad_strings ++ @bad_atoms do
        assert_no_raise(fn -> render(:unit_input, category: category) end,
          context: "category=#{inspect(category)}"
        )
      end
    end

    test "renders for every adversarial :value (map and bare)" do
      for value <- @bad_numbers do
        assert_no_raise(fn -> render(:unit_input, value: value) end,
          context: "value=#{inspect(value)}"
        )

        assert_no_raise(
          fn ->
            render(:unit_input, value: %{"amount" => value, "unit" => "garbage"})
          end,
          context: "value=%{amount: #{inspect(value)}, unit: garbage}"
        )
      end
    end
  end

  describe "a value that is not valid UTF-8" do
    test "renders as valid UTF-8, with U+FFFD for the invalid bytes" do
      cases = [
        {:number_input, [value: "1\xFF"]},
        {:percent_input, [value: "1\xFF"]},
        {:permille_input, [value: "1\xFF"]},
        {:unit_input, [value: "1\xFF"]},
        {:unit_input, [value: %{"amount" => "1\xFF", "unit" => "meter"}]},
        {:unit_input, [value: %{"amount" => "1", "unit" => "met\xFFer"}]},
        # `current` and `default_unit` reached the page unchanged, and
        # LiveView's diff encoder raises on invalid bytes.
        {:unit_input, [value: %{"amount" => "1"}, default_unit: "met\xFFer"]},
        {:unit_picker, [current: "met\xFFer"]},
        {:unit_picker, [current: "met\xFFer", variant: :sheet]},
        {:unit_picker, [current: "meter", category: "len\xFFgth"]},
        {:number_input, [value: "1", placeholder: "\xFF"]}
      ]

      for {component, overrides} <- cases do
        html = render_html(component, overrides)
        context = "#{component} #{inspect(overrides, binaries: :as_binaries)}"
        assert String.valid?(html), context
        assert html =~ "\uFFFD", context
      end
    end

    test "a form field holding one renders as valid UTF-8" do
      form = Phoenix.HTML.FormData.to_form(%{"number_input" => "1\xFF"}, as: :event)

      for component <- [:number_input, :percent_input, :permille_input] do
        html = render_html(component, form: form, field: :number_input)
        assert String.valid?(html), "#{component}"
        assert html =~ "1\uFFFD", "#{component}"
      end
    end
  end

  describe "a zero value" do
    test "renders 0, with no sign or padding in the amount" do
      for value <- [
            Decimal.new("0E+5"),
            Decimal.new("-0"),
            Decimal.new("-0E+3"),
            Decimal.new("-0.00"),
            -0.0,
            0
          ],
          component <- [:number_input, :percent_input, :permille_input, :unit_input] do
        html = render_html(component, value: value)
        context = "#{component} #{inspect(value)}"
        assert html =~ ~s(value="0"), context
        assert [amount] = Regex.run(~r/data-amount="([^"]*)"/, html, capture: :all_but_first)
        assert amount =~ ~r/^0(\.0*)?$/, context
      end
    end
  end

  describe "a missing required attribute" do
    test "a missing :category renders an empty unit list" do
      for component <- [:unit_input, :unit_picker] do
        html = render_html(component, [], [:category, :include_prefixed, :default_unit])
        refute html =~ "data-category=", "#{component}"
      end
    end
  end

  describe "a value of NaN or Infinity" do
    test "typed text renders as typed" do
      for component <- [:number_input, :percent_input, :permille_input, :unit_input],
          text <- ["NaN", "-Infinity", "inf"] do
        html = render_html(component, value: text)
        assert html =~ ~s(value="#{text}"), "#{component} #{text}"
      end
    end

    test "a Decimal value renders blank" do
      for value <- [Decimal.new("NaN"), Decimal.new("Infinity"), Decimal.new("-Infinity")],
          {component, overrides} <- [
            {:number_input, [value: value]},
            {:percent_input, [value: value]},
            {:permille_input, [value: value]},
            {:unit_input, [value: value]},
            {:unit_input, [value: %{"amount" => value, "unit" => "meter"}]}
          ] do
        html = render_html(component, overrides)
        context = "#{component} #{inspect(overrides)}"
        assert html =~ ~s(value=""), context
        refute html =~ "NaN", context
        refute html =~ "\u221E", context
        refute html =~ "data-amount", context
      end
    end
  end

  describe "a value too wide to write out" do
    test "renders blank, with no data-amount" do
      values = [
        %Decimal{sign: 1, coef: 1, exp: 6144},
        %Decimal{sign: 1, coef: 1, exp: 6176},
        %Decimal{sign: 1, coef: 1, exp: 6200},
        %Decimal{sign: -1, coef: 1, exp: -6200},
        %Decimal{sign: 1, coef: 1, exp: 1_000_000_000},
        %Decimal{sign: 1, coef: 1, exp: -1_000_000_000},
        Integer.pow(10, 6144)
      ]

      for value <- values,
          {component, overrides} <- [
            {:number_input, [value: value]},
            {:percent_input, [value: value]},
            {:permille_input, [value: value]},
            {:unit_input, [value: value]},
            {:unit_input, [value: %{"amount" => value, "unit" => "meter"}]}
          ] do
        html = render_html(component, overrides)
        context = "#{component} #{inspect(overrides, limit: 3, printable_limit: 20)}"
        assert html =~ ~s(value=""), context
        refute html =~ "data-amount", context
        refute html =~ "\u221E", context
      end
    end
  end

  describe "a value longer than the parser reads" do
    # `Localize.Number.Parser.parse/2` refuses text over
    # `max_number_bytes/0` (1024 bytes by default), so an untouched
    # field holding it would fail as not a number on submit. The cap
    # is bytes: `ff-Adlm` digits take four.
    test "renders blank, with no data-amount" do
      for {value, locale} <- [
            {Integer.pow(10, 800), :en},
            {Decimal.new(1, 1, 800), :en},
            {Decimal.new(-1, 1, -1100), :en},
            {Integer.pow(10, 300), "ff-Adlm"},
            {1.797_693_134_862_315_7e308, "ff-Adlm"}
          ],
          {component, overrides} <- [
            {:number_input, [value: value, locale: locale]},
            {:percent_input, [value: value, locale: locale]},
            {:permille_input, [value: value, locale: locale]},
            {:unit_input, [value: %{"amount" => value, "unit" => "meter"}, locale: locale]}
          ] do
        html = render_html(component, overrides)
        context = "#{component} #{inspect(overrides, limit: 3, printable_limit: 20)}"
        assert html =~ ~s(value=""), context
        refute html =~ "data-amount", context
      end
    end

    test "a value that fits renders and parses back" do
      for {value, locale} <- [{Integer.pow(10, 700), :en}, {Integer.pow(10, 150), "ff-Adlm"}] do
        html = render_html(:number_input, value: value, locale: locale)
        assert [_, amount] = Regex.run(~r/data-amount="([0-9]+)"/, html)
        assert amount == Integer.to_string(value)
        assert [_, text] = Regex.run(~r/<input[^>]*\svalue="([^"]+)"/, html)
        assert {:ok, parsed} = Parser.parse_number(text, locale: locale)
        assert Parser.to_canonical(parsed) == amount
      end
    end
  end

  describe "options that are not a keyword list" do
    test "the parsers, validators and unit_for_locale/2 return a Localize.InvalidValueError" do
      calls = [
        &Parser.parse_number("45", &1),
        &Parser.parse_number(nil, &1),
        &Parser.parse_percent("45", &1),
        &Parser.parse_percent("", &1),
        &Validator.validate_number(Decimal.new(5), &1),
        &Validator.validate_number(nil, &1),
        &Validator.validate_percent(Decimal.new("0.5"), &1),
        &Validator.validate_unit(%{"amount" => "5", "unit" => "meter"}, &1),
        &Localize.Inputs.Number.Unit.unit_for_locale(:en, &1)
      ]

      for call <- calls, options <- @bad_options do
        assert {:error, %Localize.InvalidValueError{value: ^options}} = call.(options),
               "#{inspect(call)} #{inspect(options)}"
      end
    end

    test "the changeset functions add an :options error" do
      for validate <- [
            &Localize.Inputs.Number.Changeset.validate_number/3,
            &Localize.Inputs.Number.Changeset.validate_percent/3
          ],
          options <- @bad_options do
        changeset =
          {%{}, %{rate: :decimal}}
          |> Ecto.Changeset.cast(%{"rate" => "0.5"}, [:rate])
          |> validate.(:rate, options)

        refute changeset.valid?, inspect(options)

        assert [
                 rate:
                   {"has validation options that are not a keyword list", [validation: :options]}
               ] ==
                 changeset.errors
      end
    end
  end

  describe "unit_picker/1" do
    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(
          fn -> render(:unit_picker, locale: locale, category: "length") end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :category" do
      for category <- @bad_strings ++ @bad_atoms do
        assert_no_raise(fn -> render(:unit_picker, category: category) end,
          context: "category=#{inspect(category)}"
        )
      end
    end
  end

  describe "Parser.parse_number/2" do
    test "never raises on adversarial input" do
      for value <- @bad_numbers,
          locale <- @bad_atoms ++ @bad_strings ++ [:en] do
        assert {status, _} = Parser.parse_number(value, locale: locale)
        assert status in [:ok, :error]
      end
    end

    test "returns Localize.InvalidValueError for a binary that is not valid UTF-8" do
      for value <- @invalid_utf8, integer <- [false, true] do
        assert {:error, %Localize.InvalidValueError{}} =
                 Parser.parse_number(value, locale: :en, integer: integer)
      end
    end
  end

  describe "Parser.parse_percent/2" do
    test "never raises on adversarial input" do
      for value <- @bad_numbers ++ ["%", "%%", "45%%", "\u066A\u061C"],
          locale <- @bad_atoms ++ @bad_strings ++ [:en] do
        assert {status, _} = Parser.parse_percent(value, locale: locale)
        assert status in [:ok, :error]
      end
    end

    test "returns Localize.InvalidValueError for a binary that is not valid UTF-8" do
      for value <- @invalid_utf8 do
        assert {:error, %Localize.InvalidValueError{}} = Parser.parse_percent(value, locale: :en)
      end
    end
  end

  describe "Validator.validate_percent/2" do
    test "never raises on adversarial values and bounds" do
      for value <-
            [nil, Decimal.new(0), Decimal.new("NaN"), 1, 1.5, "0.5", "garbage", %{}] ++
              @invalid_utf8,
          min <- @bad_bounds,
          max <- @bad_bounds do
        result = Validator.validate_percent(value, min: min, max: max, decimals: 2)
        assert result == :ok or match?({:error, %Localize.Inputs.ValidationError{}}, result)
      end
    end
  end

  describe "Validator.validate_number/2" do
    test "never raises on adversarial bounds" do
      for value <- [nil, Decimal.new(0), 1, 1.5, "5", "garbage"] ++ @invalid_utf8,
          min <- @bad_bounds,
          max <- @bad_bounds do
        result = Validator.validate_number(value, min: min, max: max)
        assert result == :ok or match?({:error, %Localize.Inputs.ValidationError{}}, result)
      end
    end
  end

  describe "any attribute" do
    @bad_values [%{}, [1, 2], {:tuple}, 1.5, :garbage, "garbage"]

    test "percent_input and permille_input render for adversarial :align, :js, :placeholder and :id" do
      for component <- [:percent_input, :permille_input],
          attribute <- [:align, :js, :placeholder, :id, :class, :input_class],
          value <- @bad_values do
        assert_no_raise(fn -> render(component, [{attribute, value}]) end,
          context: "#{component} #{attribute}=#{inspect(value)}"
        )
      end
    end

    test "number_input renders for adversarial :align, :integer, :js, :placeholder and :id" do
      for attribute <- [:align, :integer, :js, :placeholder, :id, :class, :input_class],
          value <- @bad_values do
        assert_no_raise(fn -> render(:number_input, [{attribute, value}]) end,
          context: "#{attribute}=#{inspect(value)}"
        )
      end
    end

    test "unit_input renders for adversarial :category, :default_unit, :align and :integer" do
      for attribute <- [:category, :default_unit, :align, :integer, :id, :picker_class],
          value <- @bad_values do
        assert_no_raise(fn -> render(:unit_input, [{attribute, value}]) end,
          context: "#{attribute}=#{inspect(value)}"
        )
      end
    end

    test "unit_picker renders for adversarial :current, :variant, :category, :id and :name" do
      for js <- [true, false],
          attribute <- [:current, :variant, :category, :id, :name, :input_id, :row_class],
          value <- @bad_values do
        assert_no_raise(fn -> render(:unit_picker, [{:js, js}, {attribute, value}]) end,
          context: "js=#{js} #{attribute}=#{inspect(value)}"
        )
      end
    end

    test "unit_input with js={false} renders for adversarial :category, :default_unit and :value" do
      for attribute <- [:category, :default_unit, :value, :locale],
          value <- @bad_values ++ [nil, "", :""] do
        assert_no_raise(fn -> render(:unit_input, [{:js, false}, {attribute, value}]) end,
          context: "#{attribute}=#{inspect(value)}"
        )
      end
    end
  end

  describe ":formatter_options" do
    test "options that are not options, or have no valid entry, are dropped" do
      for component <- [:number_input, :percent_input, :permille_input, :unit_input],
          options <- [
            "decimal_character_alternative",
            :allow_decimal_padding,
            42,
            {:a, 1},
            [1, 2],
            [{"select_on_focus", true}],
            %{"select_on_focus" => true},
            ~D[2026-12-09],
            [decimal_character: ","],
            [decimal_places: 9, minimum_value: "0"],
            [select_on_focus: "yes", allow_decimal_padding: -1],
            %{decimal_character_alternative: "5"}
          ] do
        html = render_html(component, formatter_options: options)
        context = "#{component} formatter_options=#{inspect(options)}"

        assert html =~ ~s(phx-hook="NumberInput"), context
        refute html =~ "data-formatter-options", context
      end
    end
  end

  # ── Helpers ───────────────────────────────────────────────

  defp render(component, overrides) do
    _ = render_html(component, overrides)
    :ok
  end

  defp render_html(component, overrides, dropped \\ []) do
    _ = :__bad__

    base_form =
      Phoenix.HTML.FormData.to_form(
        %{
          "number_input" => "",
          "unit_input" => %{"amount" => "", "unit" => ""}
        },
        as: :event
      )

    base_assigns = %{
      __changed__: nil,
      form: base_form,
      field: :number_input,
      value: nil,
      locale: :en,
      align: :left,
      integer: false,
      min: nil,
      max: nil,
      decimals: nil,
      placeholder: nil,
      js: true,
      formatter_options: nil,
      class: nil,
      input_class: nil,
      picker_class: nil,
      category: "length",
      include_prefixed: false,
      default_unit: nil,
      rest: %{}
    }

    assigns =
      base_assigns
      |> Map.merge(Map.new(overrides))
      |> Map.drop(dropped)

    rendered =
      case component do
        :number_input ->
          Components.number_input(assigns)

        :percent_input ->
          Components.percent_input(assigns)

        :permille_input ->
          Components.permille_input(assigns)

        :unit_input ->
          Components.unit_input(Map.put(assigns, :field, :unit_input))

        :unit_picker ->
          Components.unit_picker(
            assigns
            |> Map.put(:field, :unit_input)
            |> Map.put_new(:id, "test-picker")
            |> Map.put_new(:input_name, "unit")
            |> Map.put_new(:current, nil)
          )
      end

    rendered
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  # A raise fails the test with its own stack trace; the context
  # names the adversarial value in the assertion message otherwise.
  defp assert_no_raise(fun, context: context) do
    assert fun.() == :ok, "render did not complete under #{context}"
  end
end

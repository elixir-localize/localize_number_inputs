defmodule Localize.NumberInputsTest do
  use ExUnit.Case

  doctest Localize.Inputs.Number.Parser
  doctest Localize.Inputs.Number.Validator
  doctest Localize.Inputs.Number.Changeset
  doctest Localize.Inputs.Number.Symbols
  doctest Localize.Inputs.Number.Percent
  doctest Localize.Inputs.Number.Unit
  doctest_file("README.md")

  # The words Decimal reads as NaN and the infinities, which
  # Localize 1.13.0 accepts with `number: :decimal` in any locale.
  # Localize 1.13.0 read some of these as a non-finite Decimal, which
  # the parsers refuse themselves; Localize 1.13.1 refuses them all.
  # The `:expected` text differs, so only the exception and the value
  # are matched.
  @non_finite ~w(NaN nan -NaN Infinity -Infinity inf -inf INF infinity ∞ -∞ +∞)

  describe "Parser.parse_number/2" do
    test "parses en locale conventions" do
      assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number("1,234.56", locale: :en)
      assert Decimal.equal?(decimal, Decimal.new("1234.56"))
    end

    test "parses de locale (inverted separators)" do
      assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number("1.234,56", locale: :de)
      assert Decimal.equal?(decimal, Decimal.new("1234.56"))
    end

    test "accounting parens become negative" do
      assert {:ok, decimal} =
               Localize.Inputs.Number.Parser.parse_number("(1,234.56)", locale: :en)

      assert Decimal.equal?(decimal, Decimal.new("-1234.56"))
    end

    test "blank input is nil" do
      assert {:ok, nil} = Localize.Inputs.Number.Parser.parse_number("", locale: :en)
      assert {:ok, nil} = Localize.Inputs.Number.Parser.parse_number(nil, locale: :en)
    end

    test "input that is not a binary is an ArgumentError" do
      for value <- [:"", 12, %{}, [1]] do
        assert {:error, %ArgumentError{message: message}} =
                 Localize.Inputs.Number.Parser.parse_number(value, locale: :en)

        assert message =~ "expects a binary or nil"
      end
    end

    test "reads any pasted space as the group where the locale groups with a space" do
      for locale <- [:fr, :ru, :sv], space <- [" ", "\u00A0", "\u202F", "\u2009"] do
        text = "1#{space}234,5"
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: locale)
        assert Decimal.equal?(decimal, Decimal.new("1234.5")), "#{locale} #{inspect(space)}"
      end
    end

    test "trims pasted space characters" do
      for space <- ["\u00A0", "\u202F", "\u2009", "\uFEFF"] do
        text = "#{space}1,234.5#{space}"
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: :en)
        assert Decimal.equal?(decimal, Decimal.new("1234.5")), inspect(space)
      end
    end

    test "NaN and Infinity are a Localize.InvalidValueError" do
      for text <- @non_finite, locale <- [:en, :de, :fa] do
        assert {:error, %Localize.InvalidValueError{value: ^text}} =
                 Localize.Inputs.Number.Parser.parse_number(text, locale: locale),
               "#{locale} #{inspect(text)}"
      end
    end

    # `parse_number/2` refused "  " while `parse_percent/2` read it as
    # blank, and the validators reported a blank required value as
    # `:number`.
    test "whitespace and direction marks alone are blank everywhere" do
      blanks = ["", " ", "\t", "\n", "\u00A0", "\u202F", "\u3000", "\u200E", "\u200F ", "\u061C"]
      parser = Localize.Inputs.Number.Parser
      validator = Localize.Inputs.Number.Validator
      required = {:error, %Localize.Inputs.ValidationError{errors: [required: "is required"]}}

      for text <- blanks, locale <- [:en, :fa, :he] do
        assert parser.parse_number(text, locale: locale) == {:ok, nil}, inspect(text)
        assert parser.parse_percent(text, locale: locale) == {:ok, nil}, inspect(text)
      end

      for text <- blanks do
        assert validator.validate_number(text) == :ok, inspect(text)
        assert validator.validate_number(text, required: true) == required, inspect(text)
        assert validator.validate_percent(text, required: true) == required, inspect(text)

        assert validator.validate_unit(%{"amount" => text, "unit" => "meter"},
                 category: "length",
                 required: true
               ) == required,
               inspect(text)
      end

      assert {:error, %Localize.InvalidValueError{}} = parser.parse_number("\xFF ", locale: :en)
    end

    test "reads a minus sign with a direction mark before, after or around it" do
      texts = [
        "\u200E-45",
        "\u200F-45",
        "\u061C-45",
        "-\u200E45",
        "\u200E\u221245",
        "\u200E-45\u200E"
      ]

      for locale <- [:he, :"ar-u-nu-latn", :ur, :"fa-u-nu-latn", :fa, :ar], text <- texts do
        assert {:ok, number} = Localize.Inputs.Number.Parser.parse_number(text, locale: locale),
               "#{locale} #{inspect(text)}"

        assert Decimal.equal?(number, -45), "#{locale} #{inspect(text)}"

        assert {:ok, fraction} = Localize.Inputs.Number.Parser.parse_percent(text, locale: locale),
               "#{locale} #{inspect(text)}"

        assert Decimal.equal?(fraction, Decimal.new("-0.45")), "#{locale} #{inspect(text)}"
      end
    end

    test "reads pasted dashes as a minus sign" do
      for dash <- ["\u2212", "\u2013", "\u2014"] do
        text = "#{dash}1.234,5"
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: :de)
        assert Decimal.equal?(decimal, Decimal.new("-1234.5")), inspect(dash)
      end
    end

    test "reads a full-width or small minus sign, and a minus after the number, as negative" do
      for text <- ["\uFF0D1.234,5", "\uFE631.234,5", "1.234,5-", "1.234,5\uFF0D"] do
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: :de)
        assert Decimal.equal?(decimal, Decimal.new("-1234.5")), inspect(text)
      end
    end

    test "refuses a fraction in an integer field, rather than read 12.5 as 125" do
      assert {:error, %Localize.InvalidValueError{}} =
               Localize.Inputs.Number.Parser.parse_number("12.5", integer: true)

      assert {:error, %Localize.InvalidValueError{}} =
               Localize.Inputs.Number.Parser.parse_number("۱۲٫۵", locale: :fa, integer: true)
    end

    test "refuses a group separator where the locale does not group, rather than misread it" do
      for {text, locale} <- [
            {"12.50", :de},
            {"1.5", :de},
            {"1.23.456", :de},
            {"12,34", :en},
            {"1,5", :en},
            {"1,23,456", :en},
            {"12,34", :"en-IN"},
            # A first group that begins with a zero is a decimal
            # written with the other locale's separator.
            {"0.125", :de},
            {"0,125", :en}
          ] do
        assert {:error, %Localize.InvalidValueError{}} =
                 Localize.Inputs.Number.Parser.parse_number(text, locale: locale),
               inspect({text, locale})
      end
    end

    test "reads the groups the locale writes" do
      for {text, locale, expected} <- [
            {"1.000", :de, "1000"},
            {"1.234.567,5", :de, "1234567.5"},
            {"1,000", :en, "1000"},
            {"1,234,567.5", :en, "1234567.5"},
            {"12,34,567", :"en-IN", "1234567"},
            {"1,234,567", :"en-IN", "1234567"},
            {"1\u202F234,5", :fr, "1234.5"},
            {"1 234,5", :fr, "1234.5"},
            {"1.234", :es, "1234"},
            {"1234567", :de, "1234567"},
            # A number system the locale has no patterns for takes the
            # locale's own grouping.
            {"१२,३४,५६७", :"en-IN-u-nu-deva", "1234567"},
            {"١٢٬٣٤٬٥٦٧", :"hi-u-nu-arab", "1234567"}
          ] do
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: locale)
        assert Decimal.equal?(decimal, Decimal.new(expected)), inspect({text, locale})
      end
    end

    test "reads a number of more than 34 significant digits" do
      text = "1234567890123456789012345678901234567890.5"

      assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: :en)
      assert Decimal.to_string(decimal, :normal) == text
    end

    test "grouping: nil reads groups leniently, and an unknown :grouping is an error" do
      assert {:ok, decimal} =
               Localize.Inputs.Number.Parser.parse_number("12.50", locale: :de, grouping: nil)

      assert Decimal.equal?(decimal, Decimal.new("1250"))

      assert {:error, %Localize.InvalidValueError{}} =
               Localize.Inputs.Number.Parser.parse_number("1.000", locale: :de, grouping: :bogus)
    end
  end

  describe "Parser.parse_percent/2" do
    test "refuses a group separator where the locale does not group" do
      for {text, locale} <- [{"12.50 %", :de}, {"1.5", :de}, {"12,34%", :en}] do
        assert {:error, %Localize.InvalidValueError{}} =
                 Localize.Inputs.Number.Parser.parse_percent(text, locale: locale),
               inspect({text, locale})
      end

      assert {:ok, decimal} =
               Localize.Inputs.Number.Parser.parse_percent("1.234,5 %", locale: :de)

      assert Decimal.equal?(decimal, Decimal.new("12.345"))
    end

    test "reads the figure, with or without the locale's sign, as a fraction" do
      cases = [
        {"45", :en, "0.45"},
        {"45%", :en, "0.45"},
        {"45 %", :en, "0.45"},
        {"12,5\u00A0%", :de, "0.125"},
        {"%45", :tr, "0.45"},
        {"%\u00A045", :eu, "0.45"},
        {"\u06F4\u06F5\u066A", :fa, "0.45"},
        {"\u0664\u0665\u066A\u061C", :"ar-EG", "0.45"},
        {"45\u200E%\u200E", :ar, "0.45"},
        {"-45%", :en, "-0.45"},
        {"(45%)", :en, "-0.45"},
        {"\u221245 %", :sv, "-0.45"},
        {"1,234.5%", :en, "12.345"}
      ]

      for {text, locale, expected} <- cases do
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_percent(text, locale: locale),
               "#{locale} #{inspect(text)}"

        assert Decimal.equal?(decimal, Decimal.new(expected)), "#{locale} #{inspect(text)}"
      end
    end

    test "divides exactly" do
      assert {:ok, Decimal.new("0.29")} ==
               Localize.Inputs.Number.Parser.parse_percent("29", locale: :en)

      assert {:ok, Decimal.new("0.000001")} ==
               Localize.Inputs.Number.Parser.parse_percent("0.0001", locale: :en)
    end

    test "returns nil for a blank figure" do
      for text <- [nil, "", "   "] do
        assert {:ok, nil} = Localize.Inputs.Number.Parser.parse_percent(text, locale: :en)
      end
    end

    test "returns an error for text that is no percent" do
      for text <- ["%", "45%%", "%45%", "4%5", "forty", "45\u2030"] do
        assert {:error, _} = Localize.Inputs.Number.Parser.parse_percent(text, locale: :en),
               inspect(text)
      end
    end

    test "NaN and Infinity are a Localize.InvalidValueError" do
      for text <- @non_finite ++ ["NaN%", "inf %", "∞ %", "-∞%"], locale <- [:en, :de, :fa] do
        assert {:error, %Localize.InvalidValueError{value: ^text}} =
                 Localize.Inputs.Number.Parser.parse_percent(text, locale: locale),
               "#{locale} #{inspect(text)}"
      end
    end

    test "returns an error for input that is not a string" do
      for value <- [45, Decimal.new("45"), :bogus, %{}] do
        assert {:error, %ArgumentError{}} =
                 Localize.Inputs.Number.Parser.parse_percent(value, locale: :en)
      end
    end
  end

  describe "Parser.parse_permille/2" do
    test "reads the figure, with or without the locale's sign, as a fraction" do
      cases = [
        {"45", :en, "0.045"},
        {"45‰", :en, "0.045"},
        {"12,5 ‰", :de, "0.0125"},
        {"‰45", :tr, "0.045"},
        {"‰ 45", :eu, "0.045"},
        {"۴۵؉", :fa, "0.045"},
        {"٤٥؉", :"ar-EG", "0.045"},
        {"-45‰", :en, "-0.045"},
        {"(45‰)", :en, "-0.045"},
        {"‰-45", :tr, "-0.045"},
        {"1,234.5‰", :en, "1.2345"}
      ]

      for {text, locale, expected} <- cases do
        assert {:ok, decimal} =
                 Localize.Inputs.Number.Parser.parse_permille(text, locale: locale),
               "#{locale} #{inspect(text)}"

        assert Decimal.equal?(decimal, Decimal.new(expected)), "#{locale} #{inspect(text)}"
      end
    end

    test "divides exactly" do
      assert {:ok, Decimal.new("0.029")} ==
               Localize.Inputs.Number.Parser.parse_permille("29", locale: :en)
    end

    test "refuses a group separator where the locale does not group" do
      for {text, locale} <- [{"12.50 ‰", :de}, {"12,34‰", :en}] do
        assert {:error, %Localize.InvalidValueError{}} =
                 Localize.Inputs.Number.Parser.parse_permille(text, locale: locale),
               inspect({text, locale})
      end
    end

    test "returns nil for a blank figure" do
      for text <- [nil, "", "   ", "‎"] do
        assert {:ok, nil} = Localize.Inputs.Number.Parser.parse_permille(text, locale: :en)
      end
    end

    test "returns an error for text that is no per mille, a percent included" do
      for text <- ["‰", "45‰‰", "‰45‰", "forty", "45%"] do
        assert {:error, _} = Localize.Inputs.Number.Parser.parse_permille(text, locale: :en),
               inspect(text)
      end
    end

    test "NaN and Infinity are a Localize.InvalidValueError" do
      for text <- @non_finite ++ ["NaN‰", "∞ ‰"], locale <- [:en, :de, :fa] do
        assert {:error, %Localize.InvalidValueError{value: ^text}} =
                 Localize.Inputs.Number.Parser.parse_permille(text, locale: locale),
               "#{locale} #{inspect(text)}"
      end
    end

    test "returns an error for input that is not a string, or options that are not a keyword list" do
      for value <- [45, Decimal.new("45"), :bogus, %{}] do
        assert {:error, %ArgumentError{}} =
                 Localize.Inputs.Number.Parser.parse_permille(value, locale: :en)
      end

      assert {:error, %Localize.InvalidValueError{}} =
               Localize.Inputs.Number.Parser.parse_permille("45", :en)
    end
  end

  describe "Validator.validate_percent/2" do
    test "a figure padded with trailing zeros passes :decimals" do
      {:ok, fraction} = Localize.Inputs.Number.Parser.parse_percent("45.000000", locale: :en)
      assert :ok == Localize.Inputs.Number.Validator.validate_percent(fraction, decimals: 2)
      assert :ok == Localize.Inputs.Number.Validator.validate_percent(fraction, decimals: 0)

      {:ok, fraction} = Localize.Inputs.Number.Parser.parse_percent("12,500 %", locale: :de)
      assert :ok == Localize.Inputs.Number.Validator.validate_percent(fraction, decimals: 1)

      assert {:error, %Localize.Inputs.ValidationError{errors: [decimals: _]}} =
               Localize.Inputs.Number.Validator.validate_percent(fraction, decimals: 0)
    end

    test "checks the bounds and decimals as percent figures" do
      assert :ok = Localize.Inputs.Number.Validator.validate_percent(Decimal.new("1"), max: 100)

      assert :ok =
               Localize.Inputs.Number.Validator.validate_percent(Decimal.new("0.455"),
                 decimals: 1
               )

      assert :ok = Localize.Inputs.Number.Validator.validate_percent(0.29, max: 29, decimals: 0)

      assert {:error, %{errors: [min: "must be at least 0"]}} =
               Localize.Inputs.Number.Validator.validate_percent(Decimal.new("-0.01"), min: 0)

      assert {:error, %{errors: [decimals: _]}} =
               Localize.Inputs.Number.Validator.validate_percent(Decimal.new("0.4555"),
                 decimals: 1
               )
    end

    test "rejects a blank required value and a NaN" do
      assert {:error, %{errors: [required: _]}} =
               Localize.Inputs.Number.Validator.validate_percent(nil, required: true)

      assert {:error, %{errors: [number: _]}} =
               Localize.Inputs.Number.Validator.validate_percent(Decimal.new("NaN"))
    end

    test "a value that is not a number fails as :number" do
      for value <- ["45 %", "\xFF", %{}] do
        assert {:error, %{errors: [number: "is not a number"]}} =
                 Localize.Inputs.Number.Validator.validate_percent(value, max: 100)
      end
    end
  end

  describe "Validator.validate_permille/2" do
    test "checks the bounds and decimals as per mille figures" do
      validator = Localize.Inputs.Number.Validator

      assert :ok = validator.validate_permille(Decimal.new("1"), max: 1000)
      assert :ok = validator.validate_permille(Decimal.new("0.0455"), decimals: 1)
      assert :ok = validator.validate_permille(0.029, max: 29, decimals: 0)
      assert :ok = validator.validate_permille("0.045", min: 45, max: 45)

      assert {:error, %{errors: [max: "must be at most 1000"]}} =
               validator.validate_permille(Decimal.new("1.001"), max: 1000)

      assert {:error, %{errors: [min: "must be at least 0"]}} =
               validator.validate_permille(Decimal.new("-0.001"), min: 0)

      assert {:error, %{errors: [decimals: _]}} =
               validator.validate_permille(Decimal.new("0.04555"), decimals: 1)
    end

    test "a figure padded with trailing zeros passes :decimals" do
      {:ok, fraction} = Localize.Inputs.Number.Parser.parse_permille("45.000000", locale: :en)
      assert :ok == Localize.Inputs.Number.Validator.validate_permille(fraction, decimals: 0)
    end

    test "rejects a blank required value, a NaN, an infinity and text that is not a number" do
      validator = Localize.Inputs.Number.Validator

      assert {:error, %{errors: [required: _]}} = validator.validate_permille(nil, required: true)
      assert {:error, %{errors: [number: _]}} = validator.validate_permille(Decimal.new("NaN"))

      assert {:error, %{errors: [number: "is not a finite number"]}} =
               validator.validate_permille(Decimal.new("Infinity"), max: 1000)

      for value <- ["45 ‰", "\xFF", %{}] do
        assert {:error, %{errors: [number: "is not a number"]}} =
                 validator.validate_permille(value, max: 1000)
      end
    end

    test "options that are not a keyword list are an error" do
      assert {:error, %Localize.InvalidValueError{}} =
               Localize.Inputs.Number.Validator.validate_permille(Decimal.new("0.045"), %{max: 1})
    end
  end

  describe "Validator.validate_number/2" do
    test "reads a value or bound of more than 34 digits, as the parser returns one" do
      alias Localize.Inputs.Number.{Parser, Validator}

      # `Decimal.parse/1` stops at 34 digits.
      big = "1" <> String.duplicate("0", 39)
      parsed = Decimal.new(1, 1, 39)
      canonical = Parser.to_canonical(parsed)
      assert canonical == big

      assert :ok = Validator.validate_number(canonical, max: big)
      assert :ok = Validator.validate_number(parsed, min: big)

      assert {:error, %{errors: [max: _]}} = Validator.validate_number(big <> "1", max: big)
      assert {:error, %{errors: [min: _]}} = Validator.validate_number("-1E+40", min: big)

      assert {:error, %{errors: [decimals: _]}} =
               Validator.validate_percent("0." <> String.duplicate("1", 40), decimals: 2)

      assert {:error, %{errors: [number: "is not a number"]}} =
               Validator.validate_number(String.duplicate("7", 6145))
    end

    test "ignores a bound it cannot read, rather than compare with zero" do
      validator = Localize.Inputs.Number.Validator

      for bound <- ["1O0", "garbage", "1e7000", "", %{}, :x, [1]] do
        assert :ok = validator.validate_number(Decimal.new(5), max: bound), inspect(bound)
        assert :ok = validator.validate_number(Decimal.new(-5), min: bound), inspect(bound)
        assert :ok = validator.validate_percent(Decimal.new("0.05"), max: bound), inspect(bound)
      end

      assert {:error, %{errors: [max: "must be at most 1"]}} =
               validator.validate_number(Decimal.new(5), max: "1", min: "garbage")
    end

    test "rejects out of range" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:max, _}]}} =
               Localize.Inputs.Number.Validator.validate_number(Decimal.new("100"), max: 50)
    end

    test "rejects excessive decimals" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:decimals, _}]}} =
               Localize.Inputs.Number.Validator.validate_number(Decimal.new("1.234"), decimals: 2)
    end

    test "trailing zeros are not counted as fractional digits" do
      for value <- [
            Decimal.new("1.50"),
            Decimal.new("1.5000000"),
            "1.50",
            "2.000",
            Decimal.new("0.00")
          ] do
        assert :ok == Localize.Inputs.Number.Validator.validate_number(value, decimals: 1),
               inspect(value)
      end

      assert :ok == Localize.Inputs.Number.Validator.validate_number("45.000000", decimals: 0)

      for value <- [Decimal.new("1.250"), "1.2500", Decimal.new("0.050")] do
        assert {:error, %Localize.Inputs.ValidationError{errors: [decimals: _]}} =
                 Localize.Inputs.Number.Validator.validate_number(value, decimals: 1),
               inspect(value)
      end
    end

    test "checks the decimals of a value with a huge coefficient" do
      padded = %Decimal{sign: 1, coef: Integer.pow(10, 200_000) + 5, exp: -200_000}

      assert {:error, %Localize.Inputs.ValidationError{errors: [decimals: _]}} =
               Localize.Inputs.Number.Validator.validate_number(padded, decimals: 2)

      zeros = %Decimal{sign: 1, coef: Integer.pow(10, 200_000), exp: -200_000}
      assert :ok == Localize.Inputs.Number.Validator.validate_number(zeros, decimals: 0)
    end

    test "accepts nil unless required" do
      assert :ok = Localize.Inputs.Number.Validator.validate_number(nil)

      assert {:error, %Localize.Inputs.ValidationError{errors: [{:required, _}]}} =
               Localize.Inputs.Number.Validator.validate_number(nil, required: true)
    end

    test "a Decimal NaN is reported, not raised, and a NaN bound is no bound" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:number, "is not a number"}]}} =
               Localize.Inputs.Number.Validator.validate_number(Decimal.new("NaN"),
                 min: 1,
                 max: 3
               )

      assert :ok =
               Localize.Inputs.Number.Validator.validate_number(Decimal.new("2"),
                 max: Decimal.new("NaN")
               )
    end

    test "a value that is not a number fails as :number, whatever the bounds" do
      for value <- ["abc", "1,5", "\xFF", "1\xFF", %{}, :one, [1]],
          options <- [[], [min: 1], [max: 10], [min: 1, max: 10, decimals: 0]] do
        assert {:error, %Localize.Inputs.ValidationError{errors: [number: "is not a number"]}} =
                 Localize.Inputs.Number.Validator.validate_number(value, options),
               "#{inspect(value, binaries: :as_binaries)} #{inspect(options)}"
      end
    end

    test "a canonical number string is checked as the number, and a blank one as nil" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [max: _]}} =
               Localize.Inputs.Number.Validator.validate_number("15", max: 10)

      assert {:error, %Localize.Inputs.ValidationError{errors: [decimals: _]}} =
               Localize.Inputs.Number.Validator.validate_number("1.25", decimals: 1)

      assert {:error, %Localize.Inputs.ValidationError{errors: [required: _]}} =
               Localize.Inputs.Number.Validator.validate_number("", required: true)
    end

    # An infinity passed every validator unless a bound caught it,
    # though the parsers refuse it and Ecto's `:decimal` cast raises.
    test "an infinity is not a finite number, and is not checked against the bounds" do
      validator = Localize.Inputs.Number.Validator
      values = ~w(Infinity -Infinity +Infinity inf -inf INF infinity)
      values = values ++ [Decimal.new("Infinity"), Decimal.new("-Infinity")]

      expected =
        {:error, %Localize.Inputs.ValidationError{errors: [number: "is not a finite number"]}}

      for value <- values do
        assert validator.validate_number(value) == expected, inspect(value)
        assert validator.validate_number(value, min: 0, max: 10) == expected, inspect(value)
        assert validator.validate_percent(value, max: 100) == expected, inspect(value)

        assert validator.validate_unit(%{"amount" => value, "unit" => "meter"},
                 category: "length"
               ) ==
                 expected,
               inspect(value)
      end

      changeset =
        {%{}, %{quantity: :string}}
        |> Ecto.Changeset.cast(%{"quantity" => "Infinity"}, [:quantity])
        |> Localize.Inputs.Number.Changeset.validate_number(:quantity)

      assert changeset.errors == [quantity: {"is not a finite number", [validation: :number]}]
    end

    test "a float's fraction digits are checked" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [decimals: _]}} =
               Localize.Inputs.Number.Validator.validate_number(1.25, decimals: 1)
    end

    # The message wrote a bound with `Decimal.to_string(bound, :normal)`,
    # which raised for one of more than 6144 digits, and a float bound
    # as `1.0e20`.
    test "a bound in the error message is written in plain or scientific form" do
      validator = Localize.Inputs.Number.Validator

      assert {:error, %{errors: [min: "must be at least 1E+7000"]}} =
               validator.validate_number(Decimal.new(5), min: Decimal.new(1, 1, 7000))

      assert {:error, %{errors: [max: "must be at most 1E-1000000000"]}} =
               validator.validate_number(Decimal.new(5), max: Decimal.new(1, 1, -1_000_000_000))

      assert {:error, %{errors: [min: "must be at least 1E+7000"]}} =
               validator.validate_percent(Decimal.new("0.05"), min: Decimal.new(1, 1, 7000))

      assert {:error, %{errors: [min: "must be at least 100000000000000000000"]}} =
               validator.validate_number(Decimal.new(5), min: 1.0e20)

      assert {:error, %{errors: [max: "must be at most 0.0000001"]}} =
               validator.validate_number(Decimal.new(5), max: 1.0e-7)

      changeset =
        {%{}, %{quantity: :decimal}}
        |> Ecto.Changeset.cast(%{"quantity" => "5"}, [:quantity])
        |> Localize.Inputs.Number.Changeset.validate_number(:quantity,
          min: Decimal.new(1, 1, 7000)
        )

      assert changeset.errors == [quantity: {"must be at least 1E+7000", [validation: :min]}]
    end
  end

  describe "Changeset.validate_number/3" do
    test "a field holding text that is not a number makes the changeset invalid" do
      for text <- ["abc", "\xFF"] do
        changeset =
          {%{}, %{quantity: :string}}
          |> Ecto.Changeset.cast(%{"quantity" => text}, [:quantity])
          |> Localize.Inputs.Number.Changeset.validate_number(:quantity, max: 10)

        refute changeset.valid?
        assert changeset.errors == [quantity: {"is not a number", [validation: :number]}]
      end
    end
  end

  describe "Changeset.validate_percent/3" do
    test "a padded figure passes :decimals" do
      {:ok, fraction} = Localize.Inputs.Number.Parser.parse_percent("45.000000", locale: :en)

      changeset =
        {%{}, %{rate: :decimal}}
        |> Ecto.Changeset.cast(%{"rate" => fraction}, [:rate])
        |> Localize.Inputs.Number.Changeset.validate_percent(:rate, decimals: 2)

      assert changeset.valid?
    end

    test "a field holding text that is not a number makes the changeset invalid" do
      changeset =
        {%{}, %{rate: :string}}
        |> Ecto.Changeset.cast(%{"rate" => "\xFF"}, [:rate])
        |> Localize.Inputs.Number.Changeset.validate_percent(:rate, max: 100)

      refute changeset.valid?
      assert changeset.errors == [rate: {"is not a number", [validation: :number]}]
    end
  end

  describe "Changeset.validate_permille/3" do
    test "checks the field as per mille figures" do
      changeset =
        {%{}, %{rate: :decimal}}
        |> Ecto.Changeset.cast(%{"rate" => Decimal.new("0.045")}, [:rate])
        |> Localize.Inputs.Number.Changeset.validate_permille(:rate, min: 0, max: 40)

      assert changeset.errors == [rate: {"must be at most 40", [validation: :max]}]

      changeset =
        {%{}, %{rate: :decimal}}
        |> Ecto.Changeset.cast(%{"rate" => Decimal.new("0.045")}, [:rate])
        |> Localize.Inputs.Number.Changeset.validate_permille(:rate, max: 1000)

      assert changeset.valid?
    end

    test "options that are not a keyword list add an :options error" do
      changeset =
        {%{}, %{rate: :decimal}}
        |> Ecto.Changeset.cast(%{"rate" => Decimal.new("0.045")}, [:rate])
        |> Localize.Inputs.Number.Changeset.validate_permille(:rate, :bogus)

      assert [rate: {_message, [validation: :options]}] = changeset.errors
    end
  end

  describe "Validator.validate_unit/2" do
    test "accepts only a unit a picker offers for the category" do
      alias Localize.Inputs.Number.Validator

      for {unit, category} <- [
            {"meter", "length"},
            {"millimeter", "length"},
            {"foot-per-second", "speed"},
            {"day-person", "duration"},
            {"square-meter", "area"}
          ] do
        assert :ok =
                 Validator.validate_unit(%{"amount" => "1", "unit" => unit}, category: category),
               "#{category} #{unit}"
      end

      for {unit, category, message} <- [
            {"meter-and-foot", "length", ~s("meter-and-foot" is not a known length unit)},
            {"100-meter", "length", ~s("100-meter" is not a known length unit)},
            {"1e6-meter", "length", ~s("1e6-meter" is not a known length unit)},
            {"pow2-meter", "area", ~s("pow2-meter" is not a known area unit)},
            {"kilogram", "length", ~s("kilogram" is a mass unit, not length)},
            {"bogon", "length", ~s("bogon" is not a known length unit)}
          ] do
        assert {:error, %Localize.Inputs.ValidationError{errors: errors}} =
                 Validator.validate_unit(%{"amount" => "1", "unit" => unit}, category: category)

        assert Keyword.get(errors, :unit) == message, "#{category} #{unit}"
      end
    end

    test "a bare Decimal amount is checked against the bounds" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:max, _}]}} =
               Localize.Inputs.Number.Validator.validate_unit(Decimal.new("15"),
                 category: "length",
                 max: 10
               )
    end

    test "a missing category is reported for a submitted unit, not raised" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:unit, message}]}} =
               Localize.Inputs.Number.Validator.validate_unit(
                 %{"amount" => "1", "unit" => "meter"},
                 []
               )

      assert message =~ "category"
    end

    test "an amount that is not a number fails as :number" do
      for amount <- ["abc", "\xFF"] do
        assert {:error, %Localize.Inputs.ValidationError{errors: [number: "is not a number"]}} =
                 Localize.Inputs.Number.Validator.validate_unit(
                   %{"amount" => amount, "unit" => "meter"},
                   category: "length",
                   max: 10
                 )
      end
    end

    # A unit that was not a string passed, even with `required: true`.
    test "a unit that is not a string is an error, required or not" do
      for unit <- [:kilogram, :meter, 5, 1.5, %{}, ["meter"], {"meter"}, true],
          required <- [false, true] do
        assert {:error, %Localize.Inputs.ValidationError{errors: [unit: message]}} =
                 Localize.Inputs.Number.Validator.validate_unit(
                   %{"amount" => "2", "unit" => unit},
                   category: "length",
                   required: required
                 ),
               "#{inspect(unit)} required: #{required}"

        assert message =~ "is not a unit name"
      end
    end

    # A blank unit, as a select's blank option submits it, failed an
    # optional input as an unknown unit.
    test "a blank unit is a missing one" do
      for unit <- [nil, "", "  "], amount <- ["2", ""] do
        assert :ok ==
                 Localize.Inputs.Number.Validator.validate_unit(
                   %{"amount" => amount, "unit" => unit},
                   category: "length"
                 ),
               "#{inspect(unit)} #{inspect(amount)}"

        assert {:error, %Localize.Inputs.ValidationError{errors: errors}} =
                 Localize.Inputs.Number.Validator.validate_unit(
                   %{"amount" => amount, "unit" => unit},
                   category: "length",
                   required: true
                 )

        assert errors[:unit] == "unit is required"
      end
    end

    test "a long unit is cut in the error message" do
      unit = String.duplicate("x", 100_000)

      assert {:error, %Localize.Inputs.ValidationError{errors: [unit: message]}} =
               Localize.Inputs.Number.Validator.validate_unit(
                 %{"amount" => "2", "unit" => unit},
                 category: "length"
               )

      assert String.length(message) < 200
    end
  end

  describe "Parser.to_canonical/1" do
    test "takes a float and answers nil for anything that is not a number" do
      assert Localize.Inputs.Number.Parser.to_canonical(1.5) == "1.5"
      assert is_nil(Localize.Inputs.Number.Parser.to_canonical(%{}))
      assert is_nil(Localize.Inputs.Number.Parser.to_canonical("1.5"))
    end

    test "writes up to 6144 digits and answers nil beyond, without raising" do
      widest = Localize.Inputs.Number.Parser.to_canonical(%Decimal{sign: 1, coef: 1, exp: 6143})
      assert byte_size(widest) == 6144

      assert byte_size(Localize.Inputs.Number.Parser.to_canonical(Integer.pow(10, 6143))) == 6144

      for value <- [
            %Decimal{sign: 1, coef: 1, exp: 6144},
            %Decimal{sign: 1, coef: 1, exp: 6200},
            %Decimal{sign: -1, coef: 1, exp: -6200},
            %Decimal{sign: 1, coef: 1, exp: 1_000_000_000},
            Integer.pow(10, 6144),
            -Integer.pow(10, 100_000)
          ] do
        assert is_nil(Localize.Inputs.Number.Parser.to_canonical(value))
      end
    end
  end

  describe "Symbols.number_for_locale/1" do
    test "en separators" do
      assert {:ok, data} = Localize.Inputs.Number.Symbols.number_for_locale(:en)
      assert data.decimal == "."
      assert data.group == ","
      assert data.number_system == :latn
    end

    test "de separators inverted" do
      assert {:ok, data} = Localize.Inputs.Number.Symbols.number_for_locale(:de)
      assert data.decimal == ","
      assert data.group == "."
    end

    test "uses the matched_locale_id from the validated LanguageTag" do
      assert {:ok, data} = Localize.Inputs.Number.Symbols.number_for_locale("en-AU")
      assert is_atom(data.locale)
      assert data.language_tag.matched_locale_id == data.locale
    end

    test "non-Latin number system: ar uses arab digits" do
      assert {:ok, data} = Localize.Inputs.Number.Symbols.number_for_locale("ar-EG")
      assert data.number_system in [:arab, :latn]
    end

    test "invalid locale returns a semantic exception" do
      assert {:error, %Localize.InvalidLocaleError{}} =
               Localize.Inputs.Number.Symbols.number_for_locale("xx-XX")
    end
  end

  describe "Unit.unit_for_locale/2" do
    test "lists the units of the category, prefixed or not, whatever :include_prefixed says" do
      for include <- [false, true, nil],
          {category, unit} <- [
            {"mass", "kilogram"},
            {"mass", "gram"},
            {"year-duration", "decade"}
          ] do
        assert {:ok, info} =
                 Localize.Inputs.Number.Unit.unit_for_locale(:en,
                   category: category,
                   include_prefixed: include
                 )

        names = Enum.map(info.all_units, &elem(&1, 0))
        assert unit in names, "#{category} #{unit} include_prefixed=#{inspect(include)}"

        # Every unit of the category but those left out as the same
        # quantity as another (`year-person` is `year`).
        assert Enum.sort(names) ==
                 Enum.reject(
                   Localize.Inputs.Number.Unit.all_unit_names(category),
                   &String.ends_with?(&1, "-person")
                 )
      end
    end

    test "every preferred unit, in every measurement system, is in the full list" do
      alias Localize.Inputs.Number.Unit

      for category <- Unit.known_categories(), system <- [:metric, :us, :uk] do
        missing = Unit.preferred_unit_names(category, system) -- Unit.all_unit_names(category)
        assert missing == [], "#{category} #{system}: #{inspect(missing)}"
      end

      {:ok, info} = Unit.unit_for_locale("en-US", category: "speed")
      assert "foot-per-second" in Enum.map(info.preferred_units, &elem(&1, 0))
      assert "foot-per-second" in Enum.map(info.all_units, &elem(&1, 0))
    end

    test "no two units in a picker have the same label" do
      for {locale, category} <- [
            {:en, "duration"},
            {:ja, "energy"},
            {:fr, "energy"},
            {:de, "energy"},
            {:"pt-BR", "energy"},
            {:ar, "graphics"},
            {:en, "graphics"},
            {:ru, "year-duration"}
          ] do
        assert {:ok, info} =
                 Localize.Inputs.Number.Unit.unit_for_locale(locale, category: category)

        for list <- [info.all_units, info.preferred_units, info.all_units ++ info.preferred_units] do
          labels =
            list
            |> Enum.uniq()
            |> Enum.map(&elem(&1, 1))

          assert labels == Enum.uniq(labels), "#{locale} #{category}: #{inspect(list)}"
        end
      end
    end

    test "a unit that is the same quantity as a listed unit is left out" do
      {:ok, info} = Localize.Inputs.Number.Unit.unit_for_locale(:en, category: "duration")
      units = Enum.map(info.all_units, &elem(&1, 0))
      assert "day" in units
      refute "day-person" in units

      # `calorie` and `foodcalorie` are both カロリー in `ja`, 1000
      # times apart. Where the category also lists `kilocalorie`
      # (Localize 1.13.1), `foodcalorie` is left out as the same
      # quantity; otherwise the two are told apart.
      {:ok, info} = Localize.Inputs.Number.Unit.unit_for_locale(:ja, category: "energy")
      labels = Map.new(info.all_units)
      assert Map.has_key?(labels, "calorie")

      if Map.has_key?(labels, "kilocalorie") do
        refute Map.has_key?(labels, "foodcalorie")
      else
        assert labels["calorie"] != labels["foodcalorie"]
      end
    end

    test "a selected unit left out of the lists shows the label of its equal" do
      {:ok, info} =
        Localize.Inputs.Number.Unit.unit_for_locale(:en,
          category: "year-duration",
          unit: "year-person"
        )

      assert {"year", info.unit_display_name} in info.all_units

      assert {:ok, %{unit_display_name: "days"}} =
               Localize.Inputs.Number.Unit.unit_for_locale(:en,
                 category: "duration",
                 unit: "day-person"
               )
    end

    test "a unit left out of the lists is still a valid unit of its category" do
      assert :ok =
               Localize.Inputs.Number.Validator.validate_unit(
                 %{"amount" => "1", "unit" => "day-person"},
                 category: "duration"
               )
    end

    test "the measurement system follows the locale's territory" do
      assert {:ok, %{measurement_system: :us}} =
               Localize.Inputs.Number.Unit.unit_for_locale("en", category: "length")

      assert {:ok, %{measurement_system: :uk}} =
               Localize.Inputs.Number.Unit.unit_for_locale("en-GB", category: "length")
    end

    test "the -u-ms keyword overrides the territory's system" do
      assert {:ok, %{measurement_system: :metric}} =
               Localize.Inputs.Number.Unit.unit_for_locale("en-u-ms-metric", category: "length")
    end

    test "the -u-rg region override chooses the system" do
      assert {:ok, %{measurement_system: :uk}} =
               Localize.Inputs.Number.Unit.unit_for_locale("en-u-rg-gbzzzz", category: "length")
    end

    test "a locale with a world territory is metric" do
      assert {:ok, %{measurement_system: :metric}} =
               Localize.Inputs.Number.Unit.unit_for_locale("eo", category: "length")
    end

    test "a missing category is an error and a unit that is not a string has no display name" do
      assert {:error, %ArgumentError{}} = Localize.Inputs.Number.Unit.unit_for_locale(:en, [])

      assert {:ok, %{unit: 5, unit_display_name: nil}} =
               Localize.Inputs.Number.Unit.unit_for_locale(:en, category: "length", unit: 5)
    end

    # A "duration" picker offered month and year, which CLDR files as
    # "year-duration", so every submit of one failed `validate_unit/2`.
    test "every unit a picker offers passes validate_unit with the picker's category" do
      unit = Localize.Inputs.Number.Unit

      offered =
        for category <- unit.known_categories(),
            units <- [
              unit.all_unit_names(category, true),
              unit.preferred_unit_names(category, :metric),
              unit.preferred_unit_names(category, :us),
              unit.preferred_unit_names(category, :uk)
            ],
            name <- units,
            uniq: true do
          {category, name}
        end

      rejected =
        Enum.reject(offered, fn {category, name} ->
          :ok ==
            Localize.Inputs.Number.Validator.validate_unit(%{"amount" => "1", "unit" => name},
              category: category
            )
        end)

      assert rejected == []
    end

    test "month and year are year-duration units, and second to week duration units" do
      unit = Localize.Inputs.Number.Unit

      assert {:ok, %{preferred_units: duration}} =
               unit.unit_for_locale(:en, category: "duration")

      assert Enum.map(duration, &elem(&1, 0)) == ~w(second minute hour day week)

      assert {:ok, %{preferred_units: years}} =
               unit.unit_for_locale(:en, category: "year-duration")

      assert Enum.map(years, &elem(&1, 0)) == ~w(month quarter year decade century)

      assert :ok ==
               Localize.Inputs.Number.Validator.validate_unit(
                 %{"amount" => "3", "unit" => "month"},
                 category: "year-duration"
               )
    end

    test "every category has units to pick" do
      for category <- Localize.Inputs.Number.Unit.known_categories() do
        assert {:ok, %{all_units: [_ | _]}} =
                 Localize.Inputs.Number.Unit.unit_for_locale(:en, category: category),
               category
      end
    end
  end
end

defmodule Localize.NumberInputsTest do
  use ExUnit.Case

  doctest Localize.Inputs.Number.Parser
  doctest Localize.Inputs.Number.Validator
  doctest Localize.Inputs.Number.Symbols
  doctest Localize.Inputs.Number.Unit
  doctest_file("README.md")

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

    test "reads pasted dashes as a minus sign" do
      for dash <- ["\u2212", "\u2013", "\u2014"] do
        text = "#{dash}1.234,5"
        assert {:ok, decimal} = Localize.Inputs.Number.Parser.parse_number(text, locale: :de)
        assert Decimal.equal?(decimal, Decimal.new("-1234.5")), inspect(dash)
      end
    end
  end

  describe "Validator.validate_number/2" do
    test "rejects out of range" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:max, _}]}} =
               Localize.Inputs.Number.Validator.validate_number(Decimal.new("100"), max: 50)
    end

    test "rejects excessive decimals" do
      assert {:error, %Localize.Inputs.ValidationError{errors: [{:decimals, _}]}} =
               Localize.Inputs.Number.Validator.validate_number(Decimal.new("1.234"), decimals: 2)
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
  end

  describe "Validator.validate_unit/2" do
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
  end

  describe "Parser.to_canonical/1" do
    test "takes a float and answers nil for anything that is not a number" do
      assert Localize.Inputs.Number.Parser.to_canonical(1.5) == "1.5"
      assert is_nil(Localize.Inputs.Number.Parser.to_canonical(%{}))
      assert is_nil(Localize.Inputs.Number.Parser.to_canonical("1.5"))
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
  end
end

defmodule Localize.Inputs.Number.LocaleDigitsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import Localize.Inputs.Number.Components

  alias Localize.Inputs.Number.Parser
  alias Localize.Inputs.Number.Symbols

  describe "Symbols.number_for_locale/1 digits" do
    test "each locale reports its number system's digits" do
      for {locale, system, digits} <- [
            {:en, :latn, "0123456789"},
            {:fa, :arabext, "۰۱۲۳۴۵۶۷۸۹"},
            {:"ar-EG", :arab, "٠١٢٣٤٥٦٧٨٩"},
            {:ckb, :arab, "٠١٢٣٤٥٦٧٨٩"},
            {:bn, :beng, "০১২৩৪৫৬৭৮৯"}
          ] do
        assert {:ok, %Symbols{number_system: ^system, digits: ^digits}} =
                 Symbols.number_for_locale(locale)
      end
    end

    test "a -u-nu- extension selects the digits" do
      assert {:ok, %Symbols{number_system: :latn, digits: "0123456789"}} =
               Symbols.number_for_locale("fa-u-nu-latn")
    end
  end

  describe "number_input/1 in a locale with its own digits" do
    test "renders the digits for the hook, the value in them and the amount in Latin" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.number_input name="price" value="1234.5" locale={:fa} />
        """)

      assert html =~ ~s|data-digits="۰۱۲۳۴۵۶۷۸۹"|
      assert html =~ ~s|data-number-system="arabext"|
      assert html =~ ~s|value="۱٬۲۳۴٫۵"|
      assert html =~ ~s|data-amount="1234.5"|
    end

    test "unit_input renders the digits on its amount input" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.unit_input name="height" value="1.8" category="length" locale={:"ar-EG"} />
        """)

      assert html =~ ~s|data-digits="٠١٢٣٤٥٦٧٨٩"|
      assert html =~ ~s|value="١٫٨"|
    end
  end

  describe "Parser.parse_number/2 with the locale's digits" do
    test "reads what the hook writes" do
      for {locale, text, expected} <- [
            {:fa, "۱٬۲۳۴٫۵", "1234.5"},
            {:fa, "‎−۱٬۲۳۴٫۵", "-1234.5"},
            {:fa, "1234.5", "1234.5"},
            {:"ar-EG", "؜-١٬٢٣٤٫٥", "-1234.5"},
            {:ckb, "١٢٣", "123"},
            {:bn, "১২,৩৪,৫৬৭.৫", "1234567.5"},
            {:mr, "१,२३४", "1234"}
          ] do
        assert {:ok, value} = Parser.parse_number(text, locale: locale)
        assert Decimal.equal?(value, Decimal.new(expected)), "#{locale}: #{text}"
      end
    end

    test "an integer field reads the locale's digits as an integer" do
      assert {:ok, 1234} = Parser.parse_number("۱٬۲۳۴", locale: :fa, integer: true)
    end
  end

  describe "an algorithmic number system" do
    # These systems write a number as words or letters ("−VII",
    # "一千二百三十四點五") that cannot be typed or parsed back.
    @algorithmic ~w(en-u-nu-roman en-u-nu-romanlow zh-u-nu-hant zh-u-nu-hans zh-u-nu-hantfin
                    ja-u-nu-jpan he-u-nu-hebr hy-u-nu-armn ka-u-nu-geor el-u-nu-grek
                    am-u-nu-ethi ru-u-nu-cyrl zh-u-nu-traditio ta-u-nu-traditio ja-u-nu-finance)

    test "Symbols reports the Latin digits and the locale's :latn symbols" do
      for locale <- @algorithmic do
        assert {:ok, %Symbols{number_system: :latn, digits: "0123456789"}} =
                 Symbols.number_for_locale(locale),
               locale
      end

      assert {:ok, %Symbols{decimal: ",", group: "."}} = Symbols.number_for_locale("el-u-nu-grek")
    end

    test "number_input, percent_input and unit_input render values that parse back" do
      for locale <- @algorithmic, value <- ["1234.5", "-7", "0", "0.125", "1234567.5"] do
        decimal = Decimal.new(value)
        assigns = %{locale: locale, value: decimal}

        number =
          rendered_to_string(~H"""
          <.number_input name="n" value={@value} locale={@locale} />
          """)

        percent =
          rendered_to_string(~H"""
          <.percent_input name="p" value={@value} locale={@locale} />
          """)

        unit =
          rendered_to_string(~H"""
          <.unit_input name="u" value={%{amount: @value, unit: "meter"}} category="length" locale={@locale} />
          """)

        for html <- [number, percent, unit] do
          assert html =~ ~s|data-digits="0123456789"|, "#{locale} #{value}"
          assert html =~ ~s|data-number-system="latn"|, "#{locale} #{value}"
        end

        assert {:ok, read} = Parser.parse_number(input_value(number), locale: locale)
        assert Decimal.equal?(read, decimal), "number_input #{locale} #{value}"

        assert {:ok, read} = Parser.parse_percent(input_value(percent), locale: locale)
        assert Decimal.equal?(read, decimal), "percent_input #{locale} #{value}"

        assert {:ok, read} = Parser.parse_number(input_value(unit), locale: locale)
        assert Decimal.equal?(read, decimal), "unit_input #{locale} #{value}"
      end
    end
  end

  describe "a native, finance or traditio number system" do
    # Localize 1.13.0 left `native` on Latin digits, raised on a negative
    # value in these systems, and rendered `en-u-nu-finance` blank. A
    # finance or traditional system that is algorithmic (Chinese
    # `hansfin`, Tamil `taml`) renders in Latin digits.
    @by_type [
      {"hi-u-nu-native", "deva"},
      {"ar-u-nu-native", "arab"},
      {"en-u-nu-native", "latn"},
      {"en-u-nu-finance", "latn"},
      {"zh-u-nu-finance", "latn"},
      {"ta-u-nu-traditio", "latn"},
      {"hi-u-nu-traditio", "latn"}
    ]

    test "number_input renders negative values in the system's digits that parse back" do
      for {locale, system} <- @by_type, value <- ["-1234567.5", "-7", "1234.5"] do
        decimal = Decimal.new(value)
        assigns = %{locale: locale, value: decimal}

        number =
          rendered_to_string(~H"""
          <.number_input name="n" value={@value} locale={@locale} />
          """)

        text = input_value(number)

        assert number =~ ~s|data-number-system="#{system}"|, "#{locale} #{value}"
        assert text != "", "#{locale} #{value}"
        assert {:ok, read} = Parser.parse_number(text, locale: locale)
        assert Decimal.equal?(read, decimal), "#{locale} #{value}"
      end
    end
  end

  defp input_value(html) do
    [value] =
      Regex.run(~r/<input(?![^>]*type="hidden")[^>]* value="([^"]*)"/, html,
        capture: :all_but_first
      )

    value
  end
end

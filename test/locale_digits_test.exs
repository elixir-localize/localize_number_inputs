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
end

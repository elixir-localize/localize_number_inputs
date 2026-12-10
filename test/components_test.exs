defmodule Localize.Inputs.Number.ComponentsTest do
  use ExUnit.Case, async: true
  use Phoenix.Component

  alias Localize.Inputs.Number.Components

  describe "number_input/1 data-amount" do
    test "renders the plain decimal beside the formatted value" do
      cases = [
        {"1234", "de", "1.234", "1234"},
        {"1234", "nl", "1.234", "1234"},
        {"1234", "pt", "1.234", "1234"},
        {"1.234,5", "de", "1.234,5", "1234.5"},
        {"-1,234.56", "en", "-1,234.56", "-1234.56"},
        {Decimal.new("1234.56"), "en", "1,234.56", "1234.56"},
        {1234, "da", "1.234", "1234"},
        {1500.0, "en", "1,500", "1500"}
      ]

      for {value, locale, formatted, plain} <- cases do
        input = number_input_tag(value, locale)
        context = "value=#{inspect(value)} locale=#{locale}"

        assert input =~ ~s(value="#{formatted}"), context
        assert input =~ ~s(data-amount="#{plain}"), context
      end
    end

    test "renders the value's own precision, never rounded" do
      cases = [
        {Decimal.new("1.23456"), "en", %{}, "1.23456", "1.23456"},
        {Decimal.new("1234.56789"), "de", %{}, "1.234,56789", "1234.56789"},
        {Decimal.new("-0.0000001"), "en", %{}, "-0.0000001", "-0.0000001"},
        {0.123456, "en", %{}, "0.123456", "0.123456"},
        {123_456_789.12345679, "en", %{}, "123,456,789.12345679", "123456789.12345679"},
        {1_000_000_000_000_000.2, "de", %{}, "1.000.000.000.000.000,2", "1000000000000000.2"},
        {-1.801942706727057e-14, "en", %{}, "-0.00000000000001801942706727057",
         "-0.00000000000001801942706727057"},
        {"1,234.56789", "en", %{}, "1,234.56789", "1234.56789"},
        {Decimal.new("1.23456"), "en", %{decimals: 2}, "1.23456", "1.23456"},
        {Decimal.new("1234.6"), "en", %{integer: true}, "1,234.6", "1234.6"}
      ]

      for {value, locale, attrs, formatted, plain} <- cases do
        input = number_input_tag(value, locale, attrs)
        context = "value=#{inspect(value)} locale=#{locale} attrs=#{inspect(attrs)}"

        assert input =~ ~s(value="#{formatted}"), context
        assert input =~ ~s(data-amount="#{plain}"), context
      end
    end

    test "renders the plain decimal for locales with direction marks" do
      for locale <- ["ar", "he", "fa"] do
        input = number_input_tag(Decimal.new("-1234.5"), locale)

        assert input =~ ~s(data-amount="-1234.5"), "locale=#{locale}"
      end
    end

    test "takes an explicit :value over the form value" do
      form = Phoenix.HTML.FormData.to_form(%{"quantity" => "1"}, as: :demo)
      assigns = %{form: form}

      html =
        to_html(~H"""
        <Components.number_input form={@form} field={:quantity} locale="de" value={Decimal.new("98.5")} />
        """)

      input = tag_with_class(html, "input", "number-input-field")
      assert input =~ ~s(value="98,5")
      assert input =~ ~s(data-amount="98.5")
    end

    test "omits data-amount when there is no number" do
      for value <- [nil, "", "   ", Decimal.new("NaN")] do
        refute number_input_tag(value, "en") =~ "data-amount", "value=#{inspect(value)}"
      end
    end

    test "renders a value that is not a number or text blank" do
      for value <- [:unknown, :"", %{}, [], {1, 2}] do
        input = number_input_tag(value, "en")

        assert input =~ ~s(value=""), "value=#{inspect(value)}"
        refute input =~ "data-amount", "value=#{inspect(value)}"
      end
    end

    test "keeps unparseable text as typed, without data-amount" do
      input = number_input_tag("abc", "en")

      assert input =~ ~s(value="abc")
      refute input =~ "data-amount"
    end

    test "keeps a mistyped decimal separator as typed, not as the number it was misread as" do
      input = number_input_tag("12.50", "de")

      assert input =~ ~s(value="12.50")
      refute input =~ "data-amount"
    end
  end

  describe "unit_input/1 data-amount" do
    test "renders the plain decimal for a map value and a bare amount" do
      cases = [
        {%{"amount" => "1.234,5", "unit" => "meter"}, "de", "1.234,5", "1234.5"},
        {%{"amount" => "1234", "unit" => "meter"}, "nl", "1.234", "1234"},
        {Decimal.new("12.5"), "en", "12.5", "12.5"},
        {%{"amount" => 123_456_789.12345679, "unit" => "meter"}, "en", "123,456,789.12345679",
         "123456789.12345679"}
      ]

      for {value, locale, formatted, plain} <- cases do
        input = unit_input_tag(value, locale)
        context = "value=#{inspect(value)} locale=#{locale}"

        assert input =~ ~s(value="#{formatted}"), context
        assert input =~ ~s(data-amount="#{plain}"), context
      end
    end

    test "omits data-amount when there is no amount" do
      for value <- [nil, "", %{"amount" => "", "unit" => "meter"}] do
        refute unit_input_tag(value, "en") =~ "data-amount", "value=#{inspect(value)}"
      end
    end
  end

  describe "data-grouping" do
    test "carries the locale's digit grouping as first,rest" do
      cases = [
        {"en", "3,3"},
        {"de", "3,3"},
        {"ar-EG", "3,3"},
        {"hi", "3,2"},
        {"en-IN", "3,2"},
        {"bn", "3,2"},
        {"tok", "2,2"},
        {"xx-unknown", "3,3"}
      ]

      for {locale, grouping} <- cases do
        assert number_input_wrapper(locale) =~ ~s(data-grouping="#{grouping}"), locale
        assert unit_input_tag(nil, locale) =~ ~s(data-grouping="#{grouping}"), locale
      end
    end

    test "is the grouping of the number system the input renders in" do
      # Telugu groups Latin digits 3,2 and its own digits in threes.
      for {locale, grouping} <- [{"te", "3,2"}, {"te-u-nu-telu", "3,3"}, {"hi-u-nu-latn", "3,2"}] do
        assert number_input_wrapper(locale) =~ ~s(data-grouping="#{grouping}"), locale
        assert unit_input_tag(nil, locale) =~ ~s(data-grouping="#{grouping}"), locale
      end
    end
  end

  describe "locale handling" do
    setup do
      {:ok, language_tag} = Localize.validate_locale("de")
      {:ok, _} = Localize.put_locale("de")

      %{locales: ["de", :de, language_tag, nil]}
    end

    test "number_input/1 accepts a string, atom, tag or nil locale", %{locales: locales} do
      for locale <- locales do
        html = number_input_html(Decimal.new("1234.5"), locale)
        context = "locale=#{inspect(locale)}"

        assert tag_with_class(html, "div", "number-input-wrapper") =~ ~s(data-locale="de"),
               context

        assert tag_with_class(html, "input", "number-input-field") =~ ~s(value="1.234,5"),
               context
      end
    end

    test "unit_input/1 and its picker use the same locale", %{locales: locales} do
      for locale <- locales do
        html = unit_input_html(Decimal.new("1234.5"), locale)
        input = tag_with_class(html, "input", "unit-input-field")
        context = "locale=#{inspect(locale)}"

        assert input =~ ~s(data-locale="de"), context
        assert input =~ ~s(value="1.234,5"), context
        assert tag_with_class(html, "div", "unit-picker") =~ ~s(data-locale="de"), context
      end
    end

    test "unit_picker/1 accepts a string, atom, tag or nil locale", %{locales: locales} do
      for locale <- locales do
        html = unit_picker_html(locale)

        assert tag_with_class(html, "div", "unit-picker") =~ ~s(data-locale="de"),
               "locale=#{inspect(locale)}"
      end
    end

    test "unit_picker/1 labels are in its locale", %{locales: locales} do
      for locale <- locales do
        html = unit_picker_html(locale)
        context = "locale=#{inspect(locale)}"

        assert html =~ ~s(aria-label="Einheit auswählen"), context
        assert html =~ ~s(placeholder="Einheitenname oder Code suchen…"), context
        assert html =~ ~s(aria-label="Einheitenauswahl schließen"), context
        assert html =~ "Keine Treffer", context
        assert html =~ "Alle Einheiten", context
      end
    end

    test "unit_picker/1 labels follow its locale, not the backend's process locale" do
      Gettext.put_locale(Localize.Inputs.Gettext, "fr")

      assert unit_picker_html("en") =~ ~s(aria-label="Choose unit")
      assert unit_picker_html("ja") =~ ~s(aria-label="単位を選択")
      assert unit_picker_html("xx-unknown") =~ ~s(aria-label="Choose unit")
    end

    test "an invalid locale renders the value and its separators as en" do
      for locale <- ["xx-unknown", :garbage, ""] do
        html = number_input_html(Decimal.new("1234.5"), locale)
        wrapper = tag_with_class(html, "div", "number-input-wrapper")
        context = "locale=#{inspect(locale)}"

        assert wrapper =~ ~s(data-locale="en"), context
        assert wrapper =~ ~s(data-decimal="."), context
        assert tag_with_class(html, "input", "number-input-field") =~ ~s(value="1,234.5"), context
      end
    end
  end

  describe "percent_input/1" do
    test "puts the locale's sign on the side its percent pattern does" do
      cases = [
        {"en", "suffix", "%"},
        {"de", "suffix", "\u00A0%"},
        {"fr", "suffix", "\u00A0%"},
        {"tr", "prefix", "%"},
        {"eu", "prefix", "%\u00A0"},
        {"fa", "suffix", "\u066A"},
        {"ar-EG", "suffix", "\u066A\u061C"},
        {"ar", "suffix", "\u200E%\u200E"}
      ]

      for {locale, position, sign} <- cases do
        html = percent_input_html(Decimal.new("0.45"), locale)
        context = "locale=#{locale}"

        assert tag_with_class(html, "div", "percent-input-wrapper") =~
                 ~s(data-percent-position="#{position}"),
               context

        assert percent_sign(html) == sign, context
      end
    end

    test "places the sign before the input or after it" do
      tr = percent_input_html(Decimal.new("0.45"), "tr")
      en = percent_input_html(Decimal.new("0.45"), "en")

      assert tr =~ ~r/percent-input-sign.*<input/su
      assert en =~ ~r/<input.*percent-input-sign/su
    end

    test "shows a fraction as its percent figure, exactly" do
      cases = [
        {Decimal.new("0.45"), "en", "45", "45"},
        {Decimal.new("0.4512"), "de", "45,12", "45.12"},
        {Decimal.new("-0.05"), "en", "-5", "-5"},
        {Decimal.new("12.5"), "en", "1,250", "1250"},
        {0.29, "en", "29", "29"},
        {0.07, "en", "7", "7"},
        {1, "en", "100", "100"},
        {0, "en", "0", "0"}
      ]

      for {value, locale, formatted, plain} <- cases do
        input = percent_input_tag(value, locale)
        context = "value=#{inspect(value)} locale=#{locale}"

        assert input =~ ~s(value="#{formatted}"), context
        assert input =~ ~s(data-amount="#{plain}"), context
      end
    end

    test "shows typed text as the figure it reads as" do
      for {text, locale, formatted} <- [
            {"45", "en", "45"},
            {"45 %", "en", "45"},
            {"%45", "tr", "45"},
            {"12,5", "de", "12,5"}
          ] do
        input = percent_input_tag(text, locale)
        context = "text=#{inspect(text)} locale=#{locale}"

        assert input =~ ~s(value="#{formatted}"), context
      end
    end

    test "shows text that is no percent as typed, with no amount" do
      input = percent_input_tag("forty", "en")

      assert input =~ ~s(value="forty")
      refute input =~ "data-amount"
    end

    test "renders blank for a blank value and for a value that is not a number" do
      for value <- [nil, "", Decimal.new("NaN"), %{}, :bogus, [1]] do
        input = percent_input_tag(value, "en")

        assert input =~ ~s(value=""), inspect(value)
        refute input =~ "data-amount", inspect(value)
      end
    end

    test "an invalid locale renders as en" do
      for locale <- ["xx-unknown", :garbage, ""] do
        html = percent_input_html(Decimal.new("0.45"), locale)
        context = "locale=#{inspect(locale)}"

        assert tag_with_class(html, "div", "percent-input-wrapper") =~ ~s(data-locale="en"),
               context

        assert percent_sign(html) == "%", context
      end
    end

    test "renders text the parser reads back as the same value" do
      for locale <- ["en", "de", "fr", "tr", "eu", "fa", "ar-EG", "ar", "hi", "tok", "bn", "mr"],
          value <- ["0.4512", "-0.45", "0", "12.5", "0.07", "1234.5678", "-123456.7"] do
        decimal = Decimal.new(value)
        [_, text] = Regex.run(~r/ value="([^"]*)"/u, percent_input_tag(decimal, locale))
        context = "locale=#{locale} value=#{value} text=#{inspect(text)}"

        assert {:ok, parsed} =
                 Localize.Inputs.Number.Parser.parse_percent(text, locale: locale),
               context

        assert Decimal.equal?(parsed, decimal), context
      end
    end

    test "groups the figure as the locale writes a percent, not a number" do
      percent = percent_input_html(Decimal.new("1234.56"), "bn")
      number = number_input_html(Decimal.new("123456"), "bn")

      assert percent =~ ~s(value="\u09E7\u09E8\u09E9,\u09EA\u09EB\u09EC")
      assert percent =~ ~s(data-grouping="3,3")
      assert number =~ ~s(value="\u09E7,\u09E8\u09E9,\u09EA\u09EB\u09EC")
      assert number =~ ~s(data-grouping="3,2")
    end

    test "carries the bounds and decimals for the hook" do
      wrapper =
        Decimal.new("0.45")
        |> percent_input_html("en", %{min: 0, max: 100, decimals: 1})
        |> tag_with_class("div", "percent-input-wrapper")

      assert wrapper =~ ~s(data-min="0")
      assert wrapper =~ ~s(data-max="100")
      assert wrapper =~ ~s(data-decimals="1")
      assert wrapper =~ ~s(data-percent="%")
      assert wrapper =~ ~s(phx-hook="NumberInput")
    end
  end

  describe "permille_input/1" do
    test "puts the locale's per mille sign where its percent pattern puts the percent sign" do
      cases = [
        {"en", "suffix", "‰"},
        {"de", "suffix", " ‰"},
        {"tr", "prefix", "‰"},
        {"eu", "prefix", "‰ "},
        {"fa", "suffix", "؉"},
        {"ar-EG", "suffix", "؉"}
      ]

      for {locale, position, sign} <- cases do
        html = permille_input_html(Decimal.new("0.045"), locale)
        wrapper = tag_with_class(html, "div", "permille-input-wrapper")
        context = "locale=#{locale}"

        assert wrapper =~ ~s(data-permille-position="#{position}"), context
        refute wrapper =~ "data-percent", context
        assert permille_sign(html) == sign, context
      end
    end

    test "places the sign before the input or after it" do
      assert permille_input_html(Decimal.new("0.045"), "tr") =~ ~r/permille-input-sign.*<input/su
      assert permille_input_html(Decimal.new("0.045"), "en") =~ ~r/<input.*permille-input-sign/su
    end

    test "shows a fraction as its per mille figure, exactly" do
      cases = [
        {Decimal.new("0.045"), "en", "45", "45"},
        {Decimal.new("0.04512"), "de", "45,12", "45.12"},
        {Decimal.new("-0.005"), "en", "-5", "-5"},
        {Decimal.new("1.25"), "en", "1,250", "1250"},
        {0.029, "en", "29", "29"},
        {1, "en", "1,000", "1000"},
        {0, "en", "0", "0"},
        {-0.0, "en", "0", "0"}
      ]

      for {value, locale, formatted, plain} <- cases do
        input = permille_input_tag(value, locale)
        context = "value=#{inspect(value)} locale=#{locale}"

        assert input =~ ~s(value="#{formatted}"), context
        assert input =~ ~s(data-amount="#{plain}"), context
      end
    end

    test "shows typed text as the figure it reads as, and other text as typed" do
      for {text, locale, formatted} <- [
            {"45", "en", "45"},
            {"45 ‰", "en", "45"},
            {"‰45", "tr", "45"},
            {"12,5", "de", "12,5"},
            {"45%", "en", "45%"},
            {"forty", "en", "forty"}
          ] do
        assert permille_input_tag(text, locale) =~ ~s(value="#{formatted}"),
               "text=#{inspect(text)} locale=#{locale}"
      end
    end

    test "renders blank for a blank value and for a value that is not a number" do
      for value <- [nil, "", Decimal.new("NaN"), Decimal.new("Infinity"), %{}, :bogus, [1]] do
        input = permille_input_tag(value, "en")

        assert input =~ ~s(value=""), inspect(value)
        refute input =~ "data-amount", inspect(value)
      end
    end

    test "an invalid locale renders as en" do
      for locale <- ["xx-unknown", :garbage, ""] do
        html = permille_input_html(Decimal.new("0.045"), locale)

        assert tag_with_class(html, "div", "permille-input-wrapper") =~ ~s(data-locale="en")
        assert permille_sign(html) == "‰", inspect(locale)
      end
    end

    test "renders text the parser reads back as the same value" do
      for locale <- [
            "en",
            "de",
            "fr",
            "tr",
            "eu",
            "fa",
            "ar-EG",
            "ar",
            "hi",
            "bn",
            "en-u-nu-roman"
          ],
          value <- ["0.04512", "-0.045", "0", "1.25", "0.007", "1234.5678", "-123456.7"] do
        decimal = Decimal.new(value)
        [_, text] = Regex.run(~r/ value="([^"]*)"/u, permille_input_tag(decimal, locale))
        context = "locale=#{locale} value=#{value} text=#{inspect(text)}"

        assert {:ok, parsed} =
                 Localize.Inputs.Number.Parser.parse_permille(text, locale: locale),
               context

        assert Decimal.equal?(parsed, decimal), context
      end
    end

    test "carries the bounds, decimals and sign for the hook" do
      wrapper =
        Decimal.new("0.045")
        |> permille_input_html("en", %{min: 0, max: 1000, decimals: 1})
        |> tag_with_class("div", "permille-input-wrapper")

      assert wrapper =~ ~s(data-min="0")
      assert wrapper =~ ~s(data-max="1000")
      assert wrapper =~ ~s(data-decimals="1")
      assert wrapper =~ ~s(data-permille="‰")
      assert wrapper =~ ~s(phx-hook="NumberInput")
    end

    test "takes the value from a name and value, with no form" do
      assigns = %{}

      html =
        to_html(~H"""
        <Components.permille_input name="gradient" value={Decimal.new("0.045")} locale="de" />
        """)

      assert html =~ ~s(name="gradient")
      assert html =~ ~s(value="45")
    end
  end

  describe "bounds and decimals attributes" do
    # A number of more than 6144 digits in plain form raised in
    # `Decimal.to_string/2`, and a float bound rendered as `1.0e20`.
    test "a bound is written in plain form, or dropped when it cannot be" do
      cases = [
        {Decimal.new(1, 1, 7000), nil},
        {Decimal.new(-1, 1, 7000), nil},
        {Decimal.new(1, 1, -7000), nil},
        {Decimal.new(1, 1, 1_000_000_000), nil},
        {Decimal.new("NaN"), nil},
        {Decimal.new("Infinity"), nil},
        {Integer.pow(10, 7000), nil},
        {1.0e20, "100000000000000000000"},
        {1.0e-7, "0.0000001"},
        {12.5, "12.5"},
        {Decimal.new("1E+3"), "1000"},
        {18, "18"}
      ]

      for {bound, expected} <- cases, key <- [:min, :max, :decimals] do
        attrs = %{key => bound}

        for {html, element, class} <- [
              {number_input_html("5", "en", attrs), "div", "number-input-wrapper"},
              {percent_input_html(Decimal.new("0.5"), "en", attrs), "div",
               "percent-input-wrapper"},
              {unit_input_html("5", "en", attrs), "input", "data-locale-input"}
            ] do
          wrapper = tag_with_class(html, element, class)
          attribute = "data-#{key}"

          if is_nil(expected) do
            refute wrapper =~ attribute <> "=", "#{inspect(bound)} #{key}"
          else
            assert wrapper =~ ~s(#{attribute}="#{expected}"), "#{inspect(bound)} #{key}"
          end
        end
      end
    end
  end

  describe ":js" do
    test "js={false} renders no hook anywhere in unit_input/1, the picker included" do
      assigns = %{}

      hooked =
        to_html(~H"""
        <Components.unit_input name="height" category="length" locale="de" />
        """)

      plain =
        to_html(~H"""
        <Components.unit_input name="height" category="length" locale="de" js={false} />
        """)

      assert hooked =~ ~s(phx-hook="NumberInput")
      assert hooked =~ ~s(phx-hook="UnitPicker")
      refute plain =~ "phx-hook"
    end

    test "js={false} renders no hook on unit_picker/1" do
      assigns = %{}

      hooked =
        to_html(~H"""
        <Components.unit_picker name="unit" current="meter" category="length" />
        """)

      plain =
        to_html(~H"""
        <Components.unit_picker name="unit" current="meter" category="length" js={false} />
        """)

      assert hooked =~ ~s(phx-hook="UnitPicker")
      refute plain =~ "phx-hook"
    end

    test "js={false} renders the picker as a select with the same name, sections and labels" do
      html = native_picker_html("meter", "de")
      [select] = Regex.run(~r/<select[^>]*>/, html)

      assert select =~ ~s(name="unit")
      assert select =~ ~s(aria-label="Einheit auswählen")
      refute html =~ "unit-picker-trigger"
      refute html =~ ~s(type="hidden")
      assert html =~ ~s(<optgroup label="Bevorzugt">)
      assert html =~ ~s(<optgroup label="Alle Einheiten">)
      assert selected_options(html) == ["meter"]

      hooked_codes =
        Regex.scan(~r/data-code="([^"]*)"/, unit_picker_html("de"), capture: :all_but_first)

      native_codes = Regex.scan(~r/<option value="([^"]*)"/, html, capture: :all_but_first)
      assert native_codes == hooked_codes
    end

    test "a current unit the sections do not list stays selected, and no unit selects a blank" do
      assert selected_options(native_picker_html("bogus-unit", "de")) == ["bogus-unit"]
      assert selected_options(native_picker_html(nil, "de")) == [""]
    end

    test "unit_input/1 with js={false} submits its unit from the select" do
      assigns = %{}

      default =
        to_html(~H"""
        <Components.unit_input name="height" category="length" locale="de" js={false} />
        """)

      chosen =
        to_html(~H"""
        <Components.unit_input
          name="height"
          value={%{"amount" => "1,5", "unit" => "kilometer"}}
          category="length"
          locale="de"
          js={false}
        />
        """)

      assert default =~ ~r/<select[^>]* name="height\[unit\]"/
      assert selected_options(default) == ["millimeter"]
      assert selected_options(chosen) == ["kilometer"]
    end
  end

  describe ":formatter_options" do
    test "renders no data-formatter-options without them" do
      refute number_input_html(Decimal.new("1.5"), "da") =~ "data-formatter-options"
    end

    test "renders them as AutoNumeric's options, leaving the locale's separators alone" do
      for options <- [
            [decimal_character_alternative: nil, allow_decimal_padding: true],
            %{decimal_character_alternative: false, allow_decimal_padding: true}
          ] do
        wrapper =
          Decimal.new("1.5")
          |> number_input_html("da", %{formatter_options: options})
          |> tag_with_class("div", "number-input-wrapper")

        assert formatter_options(wrapper) == %{
                 "allowDecimalPadding" => true,
                 "decimalCharacterAlternative" => :null
               }

        assert wrapper =~ ~s(data-decimal=",")
        assert wrapper =~ ~s(data-group=".")
      end
    end

    test "renders only the valid entries" do
      options = [
        decimal_character: ",",
        select_on_focus: "yes",
        caret_position_on_focus: :end,
        decimal_character_alternative: ~s(")
      ]

      wrapper =
        nil
        |> number_input_html("en", %{formatter_options: options})
        |> tag_with_class("div", "number-input-wrapper")

      assert formatter_options(wrapper) == %{
               "caretPositionOnFocus" => "end",
               "decimalCharacterAlternative" => ~s(")
             }
    end

    test "percent_input/1 and unit_input/1 render them where the hook reads them" do
      options = %{allow_decimal_padding: :floats}

      percent =
        Decimal.new("0.45")
        |> percent_input_html("en", %{formatter_options: options})
        |> tag_with_class("div", "percent-input-wrapper")

      unit =
        Decimal.new("1.5")
        |> unit_input_html("en", %{formatter_options: options})
        |> tag_with_class("input", "unit-input-field")

      for tag <- [percent, unit] do
        assert tag =~ ~s(phx-hook="NumberInput")
        assert formatter_options(tag) == %{"allowDecimalPadding" => "floats"}
      end
    end

    test "show_warnings: false renders AutoNumeric's showWarnings for the hook" do
      wrapper =
        Decimal.new("1.5")
        |> number_input_html("en", %{decimals: 2, formatter_options: [show_warnings: false]})
        |> tag_with_class("div", "number-input-wrapper")

      assert formatter_options(wrapper) == %{"showWarnings" => false}
    end
  end

  # ── helpers ─────────────────────────────────────────────────

  defp number_input_tag(value, locale, attrs \\ %{}) do
    value
    |> number_input_html(locale, attrs)
    |> tag_with_class("input", "number-input-field")
  end

  defp number_input_wrapper(locale) do
    nil
    |> number_input_html(locale)
    |> tag_with_class("div", "number-input-wrapper")
  end

  defp number_input_html(value, locale, attrs \\ %{}) do
    form = Phoenix.HTML.FormData.to_form(%{"quantity" => value}, as: :demo)
    assigns = %{form: form, locale: locale, attrs: attrs}

    to_html(~H"""
    <Components.number_input form={@form} field={:quantity} locale={@locale} {@attrs} />
    """)
  end

  defp percent_input_tag(value, locale) do
    value
    |> percent_input_html(locale)
    |> tag_with_class("input", "percent-input-field")
  end

  defp percent_input_html(value, locale, attrs \\ %{}) do
    form = Phoenix.HTML.FormData.to_form(%{"rate" => value}, as: :demo)
    assigns = %{form: form, locale: locale, attrs: attrs}

    to_html(~H"""
    <Components.percent_input form={@form} field={:rate} locale={@locale} {@attrs} />
    """)
  end

  defp percent_sign(html) do
    [_, sign] = Regex.run(~r/<span class="percent-input-sign">(.*?)<\/span>/su, html)
    sign
  end

  defp permille_input_tag(value, locale) do
    value
    |> permille_input_html(locale)
    |> tag_with_class("input", "permille-input-field")
  end

  defp permille_input_html(value, locale, attrs \\ %{}) do
    form = Phoenix.HTML.FormData.to_form(%{"rate" => value}, as: :demo)
    assigns = %{form: form, locale: locale, attrs: attrs}

    to_html(~H"""
    <Components.permille_input form={@form} field={:rate} locale={@locale} {@attrs} />
    """)
  end

  defp permille_sign(html) do
    [_, sign] = Regex.run(~r/<span class="permille-input-sign">(.*?)<\/span>/su, html)
    sign
  end

  defp unit_input_tag(value, locale) do
    value
    |> unit_input_html(locale)
    |> tag_with_class("input", "unit-input-field")
  end

  defp unit_input_html(value, locale, attrs \\ %{}) do
    form = Phoenix.HTML.FormData.to_form(%{"height" => value}, as: :demo)
    assigns = %{form: form, locale: locale, attrs: attrs}

    to_html(~H"""
    <Components.unit_input form={@form} field={:height} category="length" locale={@locale} {@attrs} />
    """)
  end

  test "unit_picker/1 shows a selected unit left out of the list by the label of its equal" do
    assigns = %{}

    html =
      to_html(~H"""
      <Components.unit_picker name="unit" current="day-person" category="duration" locale="en" />
      """)

    assert html =~ ~s(value="day-person")
    assert html =~ ~r/>\s*days\s*</
    refute html =~ ~r/>\s*day-person\s*</
  end

  defp unit_picker_html(locale) do
    assigns = %{locale: locale}

    to_html(~H"""
    <Components.unit_picker name="unit" current="meter" category="length" locale={@locale} />
    """)
  end

  defp native_picker_html(current, locale) do
    assigns = %{current: current, locale: locale}

    to_html(~H"""
    <Components.unit_picker name="unit" current={@current} category="length" locale={@locale} js={false} />
    """)
  end

  defp selected_options(html) do
    Regex.scan(~r/<option value="([^"]*)" selected/, html, capture: :all_but_first)
    |> List.flatten()
  end

  # The decoded JSON of a tag's `data-formatter-options`.
  defp formatter_options(tag) do
    [_, escaped] = Regex.run(~r/data-formatter-options="([^"]*)"/, tag)

    escaped
    |> String.replace("&quot;", ~s("))
    |> String.replace("&#39;", "'")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&amp;", "&")
    |> :json.decode()
  end

  defp to_html(rendered) do
    rendered
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  defp tag_with_class(html, element, class) do
    [tag] = Regex.run(~r/<#{element}[^>]*#{class}[^>]*>/u, html)
    tag
  end
end

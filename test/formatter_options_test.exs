defmodule Localize.Inputs.Number.FormatterOptionsTest do
  use ExUnit.Case, async: true

  alias Localize.Inputs.Number.FormatterOptions
  alias Localize.Inputs.Number.FormatterOptionsError

  doctest FormatterOptions

  describe "validate/1" do
    test "no options are an empty map" do
      for options <- [nil, [], %{}] do
        assert FormatterOptions.validate(options) == {:ok, %{}}, inspect(options)
      end
    end

    test "every option and value is written as AutoNumeric takes it" do
      cases = [
        {:decimal_character_alternative, nil, "decimalCharacterAlternative", nil},
        {:decimal_character_alternative, false, "decimalCharacterAlternative", nil},
        {:decimal_character_alternative, ".", "decimalCharacterAlternative", "."},
        {:decimal_character_alternative, "٫", "decimalCharacterAlternative", "٫"},
        {:decimal_character_alternative, "'", "decimalCharacterAlternative", "'"},
        {:decimal_character_alternative, "/", "decimalCharacterAlternative", "/"},
        {:decimal_character_alternative, "€", "decimalCharacterAlternative", "€"},
        {:allow_decimal_padding, true, "allowDecimalPadding", true},
        {:allow_decimal_padding, false, "allowDecimalPadding", false},
        {:allow_decimal_padding, :floats, "allowDecimalPadding", "floats"},
        {:allow_decimal_padding, 3, "allowDecimalPadding", 3},
        {:allow_decimal_padding, 6144, "allowDecimalPadding", 6144},
        {:always_allow_decimal_character, true, "alwaysAllowDecimalCharacter", true},
        {:caret_position_on_focus, nil, "caretPositionOnFocus", nil},
        {:caret_position_on_focus, :start, "caretPositionOnFocus", "start"},
        {:caret_position_on_focus, :end, "caretPositionOnFocus", "end"},
        {:caret_position_on_focus, :decimal_left, "caretPositionOnFocus", "decimalLeft"},
        {:caret_position_on_focus, :decimal_right, "caretPositionOnFocus", "decimalRight"},
        {:select_on_focus, true, "selectOnFocus", true},
        {:select_number_only, false, "selectNumberOnly", false},
        {:modify_value_on_wheel, true, "modifyValueOnWheel", true},
        {:wheel_step, :progressive, "wheelStep", "progressive"},
        {:wheel_step, 10, "wheelStep", "10"},
        {:wheel_step, 0.5, "wheelStep", "0.5"},
        {:wheel_step, Decimal.new("1E+2"), "wheelStep", "100"},
        {:wheel_step, Decimal.new("1E+308"), "wheelStep", "1" <> String.duplicate("0", 308)},
        {:up_down_step, Decimal.new("1E-308"), "upDownStep",
         "0." <> String.duplicate("0", 307) <> "1"},
        {:modify_value_on_up_down_arrow, false, "modifyValueOnUpDownArrow", false},
        {:up_down_step, Decimal.new("0.25"), "upDownStep", "0.25"},
        {:empty_input_behavior, :focus, "emptyInputBehavior", "focus"},
        {:empty_input_behavior, :null, "emptyInputBehavior", "null"},
        {:empty_input_behavior, :zero, "emptyInputBehavior", "zero"},
        {:leading_zero, :deny, "leadingZero", "deny"},
        {:on_invalid_paste, :truncate, "onInvalidPaste", "truncate"},
        {:show_only_numbers_on_focus, true, "showOnlyNumbersOnFocus", true},
        {:show_warnings, false, "showWarnings", false}
      ]

      for {option, value, name, expected} <- cases do
        assert FormatterOptions.validate([{option, value}]) == {:ok, %{name => expected}},
               "#{option}: #{inspect(value)}"

        assert FormatterOptions.validate(%{option => value}) == {:ok, %{name => expected}}
      end
    end

    test "an invalid value is an error naming the option and what it takes" do
      cases = [
        {:decimal_character_alternative, ""},
        {:decimal_character_alternative, ".,"},
        {:decimal_character_alternative, "5"},
        {:decimal_character_alternative, "٣"},
        {:decimal_character_alternative, "-"},
        {:decimal_character_alternative, "+"},
        {:decimal_character_alternative, "−"},
        {:decimal_character_alternative, "("},
        {:decimal_character_alternative, ")"},
        {:decimal_character_alternative, "%"},
        {:decimal_character_alternative, "\u066A"},
        {:decimal_character_alternative, "\uFE6A"},
        {:decimal_character_alternative, "\uFF05"},
        {:decimal_character_alternative, "\u2030"},
        {:decimal_character_alternative, "\u0609"},
        {:decimal_character_alternative, <<0xFF>>},
        {:decimal_character_alternative, "e"},
        {:decimal_character_alternative, "E"},
        {:decimal_character_alternative, " "},
        {:decimal_character_alternative, "\u00A0"},
        {:decimal_character_alternative, "\t"},
        {:decimal_character_alternative, "\u0301"},
        {:decimal_character_alternative, "\u200E"},
        {:decimal_character_alternative, "\u0000"},
        {:decimal_character_alternative, "\u2013"},
        {:decimal_character_alternative, "\u2014"},
        {:decimal_character_alternative, true},
        {:decimal_character_alternative, :comma},
        {:allow_decimal_padding, 0},
        {:allow_decimal_padding, -1},
        {:allow_decimal_padding, 1.5},
        {:allow_decimal_padding, "true"},
        {:allow_decimal_padding, nil},
        {:allow_decimal_padding, 6145},
        {:allow_decimal_padding, Integer.pow(10, 40)},
        {:select_on_focus, "true"},
        {:select_on_focus, nil},
        {:select_on_focus, 1},
        {:caret_position_on_focus, "start"},
        {:caret_position_on_focus, :middle},
        {:wheel_step, 0},
        {:wheel_step, -2},
        {:wheel_step, -0.5},
        {:wheel_step, "10"},
        {:wheel_step, Decimal.new("0")},
        {:wheel_step, Decimal.new("-1")},
        {:wheel_step, Decimal.new("NaN")},
        {:wheel_step, Decimal.new("Infinity")},
        {:wheel_step, Integer.pow(10, 6144)},
        {:wheel_step, Integer.pow(10, 6143)},
        {:wheel_step, Decimal.new("1E+309")},
        {:up_down_step, Decimal.new("1E-309")},
        {:up_down_step, Decimal.new("1E-400")},
        {:up_down_step, %Decimal{sign: 1, coef: 1, exp: -6000}},
        {:wheel_step, %Decimal{sign: 1, coef: 1, exp: 7000}},
        {:up_down_step, %Decimal{sign: 1, coef: 1, exp: -7000}},
        {:up_down_step, %Decimal{sign: 1, coef: 1, exp: 1_000_000_000}},
        {:up_down_step, %{}},
        {:empty_input_behavior, nil},
        {:empty_input_behavior, 0},
        {:empty_input_behavior, :min},
        {:empty_input_behavior, :max},
        {:leading_zero, "allow"},
        {:on_invalid_paste, :explode}
      ]

      for {option, value} <- cases do
        assert {:error, %FormatterOptionsError{} = error} =
                 FormatterOptions.validate([{option, value}]),
               "#{option}: #{inspect(value)}"

        assert error.reason == :invalid_value
        assert error.option == option
        assert error.value == value
        assert Exception.message(error) =~ "for formatter option #{inspect(option)}; expected "
      end
    end

    test "a locale-derived setting is an unknown option" do
      for option <-
            ~w(decimal_character digit_group_separator negative_sign_character decimal_places
               minimum_value maximum_value digital_group_spacing currency_symbol
               unformat_on_submit)a do
        assert {:error, %FormatterOptionsError{reason: :unknown_option, option: ^option}} =
                 FormatterOptions.validate([{option, "x"}])
      end
    end

    test "string keys, AutoNumeric's own names and other keys are unknown options" do
      for option <- ["decimal_character_alternative", "decimalCharacterAlternative", 1, nil, :""] do
        assert {:error, %FormatterOptionsError{reason: :unknown_option} = error} =
                 FormatterOptions.validate(%{option => nil})

        assert Exception.message(error) == "Unknown formatter option #{inspect(option)}"
      end
    end

    test "options that are not a map or a keyword list are an error" do
      for options <- [
            "select_on_focus",
            :select_on_focus,
            1,
            [1, 2],
            [{"a", 1}],
            {:a, 1},
            ~D[2026-12-09]
          ] do
        assert {:error, %FormatterOptionsError{reason: :not_options} = error} =
                 FormatterOptions.validate(options)

        assert Exception.message(error) =~ "must be a map or a keyword list"
      end
    end

    test "the first invalid entry is reported" do
      assert {:error, %FormatterOptionsError{option: :select_on_focus}} =
               FormatterOptions.validate(allow_decimal_padding: true, select_on_focus: "yes")
    end
  end

  describe "encode/1" do
    test "no valid options encode to nil" do
      for options <- [nil, [], %{}, [bogus: true], [select_on_focus: "yes"], "x", 42, [1]] do
        assert FormatterOptions.encode(options) == nil, inspect(options)
      end
    end

    test "valid entries are kept and invalid ones left out" do
      json =
        FormatterOptions.encode(
          decimal_character_alternative: false,
          allow_decimal_padding: :floats,
          decimal_character: ",",
          select_on_focus: 1,
          wheel_step: 0.5
        )

      assert :json.decode(json) == %{
               "decimalCharacterAlternative" => :null,
               "allowDecimalPadding" => "floats",
               "wheelStep" => "0.5"
             }
    end

    test "a step too wide to write out is left out, not raised on" do
      options = [wheel_step: %Decimal{sign: 1, coef: 1, exp: 7000}, select_on_focus: true]
      assert FormatterOptions.encode(options) == ~s({"selectOnFocus":true})
    end

    test "a character that needs escaping round trips through JSON" do
      for character <- [~s("), "\\", "٫", "'"] do
        json = FormatterOptions.encode(decimal_character_alternative: character)

        assert :json.decode(json) == %{"decimalCharacterAlternative" => character}
      end
    end
  end
end

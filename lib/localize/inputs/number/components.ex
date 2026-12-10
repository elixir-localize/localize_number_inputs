if Code.ensure_loaded?(Phoenix.Component) and
     Code.ensure_loaded?(Gettext.Backend) do
  defmodule Localize.Inputs.Number.Components do
    @moduledoc """
    HEEx components for locale-aware number input:
    `number_input/1`, `percent_input/1`, `permille_input/1`,
    `unit_input/1` and `unit_picker/1`.

    The module is compiled only when the host application
    depends on `:phoenix_live_view` and `:gettext`.

    ## Setup

    Add the JS hooks in your `assets/js/app.js`:

        import AutoNumeric from "autonumeric"
        import Hooks from "localize_number_inputs"

        Hooks.configure({ AutoNumeric })

        let liveSocket = new LiveSocket("/live", Socket, {
          hooks: { NumberInput: Hooks.NumberInput, UnitPicker: Hooks.UnitPicker }
        })

    `"localize_number_inputs"` resolves because Phoenix's generated
    esbuild config puts `deps` on `NODE_PATH`, as it does for
    `"phoenix_html"`. If your build doesn't, import
    `"../../deps/localize_number_inputs/priv/static/localize_number_inputs.js"`
    instead.

    Install AutoNumeric as a peer dep:

        npm install autonumeric

    ## Digits

    The field shows and accepts the digits of the locale's number
    system: Extended Arabic-Indic in `fa` (`۱٬۲۳۴٫۵`),
    Arabic-Indic in `ar-EG` and `ckb` (`١٬٢٣٤٫٥`), Bengali in
    `bn`, Devanagari in `mr`, and so on. The server renders the
    digits in `data-digits`, from
    `Localize.Inputs.Number.Symbols.number_for_locale/1`.

    AutoNumeric writes and accepts Latin digits only, so in a
    locale with digits of its own the hook formats the field
    itself as the user types, with or without AutoNumeric loaded:
    the locale's digits, separators, grouping and minus sign,
    with the caret kept in place. It reads digits typed in the
    locale's script, in Latin, in Arabic-Indic and in Extended
    Arabic-Indic, so a Persian field takes input from an Arabic
    keyboard, and writes them in the locale's script. In a locale
    that writes Latin digits AutoNumeric formats the field as
    before. Neither stops the user typing a value outside `:min`
    and `:max`, or changes it: the validator reports it. A paste
    is never rounded or cut either: `12.5` pasted into an integer
    field, or `1.239` into one with two decimals, is shown and
    submitted as pasted, for the parser or the validator to
    report. A minus sign anywhere in the field, including a
    full-width one or one after the number, makes it negative.

    The submitted text is in the locale's digits, which
    `Localize.Inputs.Number.Parser.parse_number/2` reads back with
    `Localize.Number.Parser.parse/2`. Without the hook the field
    is a plain input, and the parser reads the locale's digits
    and Latin digits alike. If AutoNumeric rejects a locale's
    symbols, the hook falls back to that plain input.

    ## Grouping

    The hook groups digits as the locale's standard number format
    does: in threes (`1,234,567`), in the Indian lakh and crore
    pattern (`12,34,567` in `hi`, `bn`, `en-IN` and others) or in
    twos (`tok`). AutoNumeric always groups, so in locales that
    leave a four-digit number ungrouped (`es`, `pl` and others)
    it shows `1.234` where the server renders `1234`. The parser
    reads both.

    ## Tolerance of invalid input

    These components sit on the render path and never raise on
    bad input — the page always renders. Specifically:

    * **Unknown `:locale`** — renders as `:en`, the value as
      well as the locale data. If `:en` itself is unavailable
      (broken Localize install) it falls back to an empty
      `%Localize.Inputs.Number.Symbols{}` so attribute reads
      still resolve to safe defaults.

    * **Unknown `:category`** on `unit_input/1` — falls back
      to an empty `%Localize.Inputs.Number.Unit{}`. The picker
      renders no rows rather than 500ing the page.

    * **Blank or non-numeric `value`** — a blank value renders
      blank, and text that does not parse renders as typed, in
      both cases with no `data-amount`. Bytes that are not valid
      UTF-8, as a URL query such as `?n=1%FF` decodes to, render
      as U+FFFD, since LiveView cannot JSON-encode a diff that
      holds them.
      The submit-side parser (`Localize.Inputs.Number.Parser.parse_number/2`)
      returns `{:ok, nil}` for blanks and `{:error, _}` for
      garbage, never raises.

    * **A NaN, an infinity, or a number too wide to write out** —
      a `Decimal` NaN or infinity, a value of more than 6144
      digits (`Decimal.new("1e6144")`), and a value whose
      formatted text is longer than the parser reads
      (`Localize.Number.Parser.max_number_bytes/0`, 1024 bytes by
      default: about 770 digits in `en`, 210 in `ff-Adlm`), render
      blank with no `data-amount`, since the form could not submit
      it back.

    * **An unknown or invalid `:formatter_options` entry** — it
      is left out of `data-formatter-options`, and a value that is
      not a map or a keyword list renders no attribute.

    * **Malformed `:min` / `:max` / `:decimals` bounds** — the
      components render a bound they cannot write out with no
      attribute, and
      `Localize.Inputs.Number.Validator.validate_number/2` ignores a
      bound it cannot read (`max: "1O0"`, `min: %{}`) and a
      `:decimals` that is not an integer, rather than raise. A
      readable bound still returns
      `{:error, %Localize.Inputs.ValidationError{}}` for a value
      outside it.

    """

    use Phoenix.Component
    use Localize.Message.Sigils, backend: Localize.Inputs.Gettext

    alias Localize.Inputs.Number.{FormatterOptions, Percent, Symbols, Unit}

    @doc """
    Locale-aware plain-number input.

    Renders an `<input type="text" inputmode="decimal">` wrapped
    in a `<div>` that carries `data-` attributes the JS hook
    reads (locale, separators, digits, minus sign, min/max,
    decimals).
    The input carries the value as a plain decimal string in
    `data-amount` (`"1234.56"`), which the hook starts
    AutoNumeric from and resyncs to after each LiveView update.
    With AutoNumeric loaded the input live-formats as the user
    types; without it, the server-side parser
    (`Localize.Inputs.Number.Parser.parse_number/2`) reads what the
    user typed on submit, and refuses a group separator where the
    locale does not group (`"12.50"` in `de`) rather than read a
    different number. In a locale with digits of its own
    the hook formats the field in those digits; see "Digits" in
    the module documentation.

    The form value submits in the user's *locale-formatted* shape
    — exactly what AutoNumeric was displaying. Parse it on the
    server with `Localize.Inputs.Number.Parser.parse_number/2` (or
    `Localize.Inputs.Number.Changeset.validate_number/3` for an
    Ecto-backed flow). One wire shape regardless of whether the
    JS hook is loaded — no canonical-vs-locale ambiguity.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:form` — the `Phoenix.HTML.Form` the field belongs to.

    * `:field` — the form field as an atom.

    * `:name` — the input's name, for an input that belongs to
      no form, such as a filter field. Takes precedence over
      `:form` and `:field`; give one or the other.

    * `:id` — the input's id. Defaults to the form field's id,
      or one derived from `:name`.

    * `:value` — the value to show: a number, a `Decimal` or a
      string. Otherwise pulled from `@form[@field]`.

    * `:locale` — display locale, as a string, an atom or a
      `t:Localize.LanguageTag.t/0`. Defaults to
      `Localize.get_locale/0`. It is validated once per render;
      an invalid locale renders with `:en`.

    * `:integer` — when `true`, accept integers only and emit
      `inputmode="numeric"`.

    * `:min`, `:max` — value bounds, for
      `Localize.Inputs.Number.Validator` to check. The field lets
      the user type a value outside them, as `2` on the way to `25`
      with `min={18}`, and never changes it.

    * `:decimals` — maximum fractional digits the user can type.
      A value with more is shown with all its digits, never
      rounded, for `Localize.Inputs.Number.Validator` to report.

    * `:align` — `:left` (default), `:right`, or `:center`.

    * `:placeholder` — placeholder text.

    * `:js` — set to `false` to skip the `phx-hook` attribute.

    * `:formatter_options` — a map or keyword list of AutoNumeric
      settings for how the field behaves while the user types,
      such as `%{decimal_character_alternative: nil,
      allow_decimal_padding: true}`, or `[show_warnings: false]` to
      turn off AutoNumeric's console warnings.
      `Localize.Inputs.Number.FormatterOptions` lists them. An
      unknown option or an invalid value is left out;
      `Localize.Inputs.Number.FormatterOptions.validate/1` says
      why.

    * `:class`, `:input_class` — extra classes for the wrapper
      and the input.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the input
      markup.

    ### Examples

        <.number_input form={@form} field={:quantity} integer={true} min={1} max={999} />
        <.number_input form={@form} field={:rating} min={0} max={5} decimals={1} />
        <.number_input name="min_price" value={@filters["min_price"]} />

        <.number_input
          form={@form}
          field={:weight}
          decimals={2}
          formatter_options={%{decimal_character_alternative: nil, allow_decimal_padding: true}}
        />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:value, :any, default: nil)
    attr(:locale, :any, default: nil)
    attr(:integer, :boolean, default: false)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:decimals, :integer, default: nil)
    attr(:align, :atom, default: :left, values: [:left, :right, :center])
    attr(:placeholder, :string, default: nil)
    attr(:js, :boolean, default: true)
    attr(:formatter_options, :any, default: nil)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:rest, :global, include: ~w(disabled readonly required autofocus))

    def number_input(assigns) do
      assigns =
        assigns
        |> assign_common()
        |> assign_number_value()

      ~H"""
      <div
        class={["number-input-wrapper", @class]}
        data-locale-input="number"
        data-locale={@locale_data.locale}
        data-decimal={@locale_data.decimal}
        data-group={@locale_data.group}
        data-grouping={grouping_attr(@locale_data.grouping)}
        data-number-system={@locale_data.number_system}
        data-digits={@locale_data.digits}
        data-minus={@locale_data.minus_sign}
        data-integer={value_attr(@integer)}
        data-decimals={value_attr(@decimals)}
        data-min={value_attr(@min)}
        data-max={value_attr(@max)}
        data-formatter-options={FormatterOptions.encode(@formatter_options)}
        phx-hook={hook_name(@js)}
        id={"#{@id}-wrapper"}
      >
        <input
          type="text"
          inputmode={input_mode(@integer)}
          name={@name}
          id={@id}
          value={@formatted_value}
          data-amount={@plain_amount}
          class={["number-input-field", text_align_class(@align), @input_class]}
          autocomplete="off"
          dir="ltr"
          placeholder={@placeholder}
          {@rest}
        />
      </div>
      """
    end

    @doc """
    Locale-aware percent input.

    The user types the figure (`45`) and the field shows the
    locale's percent sign beside it, on the side and with the
    spacing of the locale's CLDR percent pattern: `45%` in `en`,
    `45 %` in `de` and `fr`, `%45` in `tr`, `% 45` in `eu`,
    `۴۵٪` in `fa`. The sign comes from
    `Localize.Inputs.Number.Percent.percent_for_locale/1` and is
    rendered by the server, so it shows with or without the JS
    hook. The figure formats as `number_input/1` does, through the
    same `NumberInput` hook.

    The sign is a fixed label beside the field, as a unit or a
    currency prefix is, and the field holds the signed figure. So
    where the sign comes first, a negative value shows the minus
    after it: `%-45` in `tr` and `% −45` in `eu`, where CLDR writes
    `-%45` and `−% 45`. Both read back with `parse_percent/2`.

    The value is a fraction: a value of `0.45` shows as `45`. The
    form submits the figure as the user saw it, `"45"` or
    `"45,5"`; read it back as a fraction with
    `Localize.Inputs.Number.Parser.parse_percent/2`, which also
    reads a figure typed with the sign (`"45 %"`), and validate it
    with `Localize.Inputs.Number.Changeset.validate_percent/3`.
    The hook takes the sign out of pasted text, so pasting `45%`
    puts `45` in the field.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:form` — the `Phoenix.HTML.Form` the field belongs to.

    * `:field` — the form field as an atom.

    * `:name` — the input's name, for an input that belongs to
      no form. Takes precedence over `:form` and `:field`.

    * `:id` — the input's id. Defaults to the form field's id,
      or one derived from `:name`.

    * `:value` — the value to show. A `Decimal`, an integer or a
      float is the fraction (`0.45` shows as `45`); a string is
      text the user typed, which shows as the figure it reads as,
      or as typed when it is not a percent. Otherwise pulled from
      `@form[@field]`.

    * `:locale` — display locale, as a string, an atom or a
      `t:Localize.LanguageTag.t/0`. Defaults to
      `Localize.get_locale/0`. It is validated once per render;
      an invalid locale renders with `:en`.

    * `:min`, `:max` — bounds on the figure, so `max={100}` is
      100%.

    * `:decimals` — maximum fractional digits of the figure:
      `decimals={1}` allows `45.5%`. A value with more is shown
      with all its digits, never rounded.

    * `:align` — `:left` (default), `:right`, or `:center`.

    * `:placeholder` — placeholder text.

    * `:js` — set to `false` to skip the `phx-hook` attribute.

    * `:formatter_options` — a map or keyword list of AutoNumeric
      settings for how the field behaves while the user types,
      such as `%{decimal_character_alternative: nil,
      allow_decimal_padding: true}`, or `[show_warnings: false]` to
      turn off AutoNumeric's console warnings.
      `Localize.Inputs.Number.FormatterOptions` lists them. An
      unknown option or an invalid value is left out;
      `Localize.Inputs.Number.FormatterOptions.validate/1` says
      why.

    * `:class`, `:input_class` — extra classes for the wrapper
      and the input.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the input
      markup.

    ### Examples

        <.percent_input form={@form} field={:discount} min={0} max={100} />
        <.percent_input form={@form} field={:tax_rate} decimals={2} />
        <.percent_input name="growth" value={Decimal.new("0.045")} />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:value, :any, default: nil)
    attr(:locale, :any, default: nil)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:decimals, :integer, default: nil)
    attr(:align, :atom, default: :left, values: [:left, :right, :center])
    attr(:placeholder, :string, default: nil)
    attr(:js, :boolean, default: true)
    attr(:formatter_options, :any, default: nil)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:rest, :global, include: ~w(disabled readonly required autofocus))

    def percent_input(assigns) do
      assigns =
        assigns
        |> assign_common()
        |> assign_percent()

      ~H"""
      <div
        class={["number-input-wrapper", "percent-input-wrapper", @class]}
        data-locale-input="number"
        data-locale={@locale_data.locale}
        data-decimal={@locale_data.decimal}
        data-group={@locale_data.group}
        data-grouping={grouping_attr(@sign_data.grouping || @locale_data.grouping)}
        data-number-system={@locale_data.number_system}
        data-digits={@locale_data.digits}
        data-minus={@locale_data.minus_sign}
        data-percent={@sign_data.sign}
        data-percent-position={@sign_data.position}
        data-decimals={value_attr(@decimals)}
        data-min={value_attr(@min)}
        data-max={value_attr(@max)}
        data-formatter-options={FormatterOptions.encode(@formatter_options)}
        phx-hook={hook_name(@js)}
        id={"#{@id}-wrapper"}
        dir="ltr"
      >
        <span :if={@sign_data.position == :prefix} class="percent-input-sign">{@sign_data.sign <> @sign_data.spacing}</span>
        <input
          type="text"
          inputmode="decimal"
          name={@name}
          id={@id}
          value={@formatted_value}
          data-amount={@plain_amount}
          class={["number-input-field", "percent-input-field", text_align_class(@align), @input_class]}
          autocomplete="off"
          dir="ltr"
          placeholder={@placeholder}
          {@rest}
        />
        <span :if={@sign_data.position == :suffix} class="percent-input-sign">{@sign_data.spacing <> @sign_data.sign}</span>
      </div>
      """
    end

    @doc """
    Locale-aware per mille input.

    The user types the figure (`45`) and the field shows the
    locale's per mille sign beside it. CLDR has no per mille
    pattern, so the sign stands where the locale's percent pattern
    puts the percent sign, as `Localize.Number.to_string/2` writes
    it with `format: :permille`: `45‰` in `en`, `45 ‰` in `de`,
    `‰45` in `tr`, `۴۵؉` in `fa`. The sign comes from
    `Localize.Inputs.Number.Percent.permille_for_locale/1`; the
    field behaves as `percent_input/1` does in every other way.

    The value is a fraction: a value of `0.045` shows as `45`. The
    form submits the figure as the user saw it; read it back as a
    fraction with `Localize.Inputs.Number.Parser.parse_permille/2`,
    which also reads a figure typed with the sign (`"45 ‰"`), and
    validate it with
    `Localize.Inputs.Number.Changeset.validate_permille/3`. The
    hook takes the sign out of pasted text, so pasting `45‰` puts
    `45` in the field.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:form`, `:field`, `:name`, `:id`, `:locale`, `:align`,
      `:placeholder`, `:js`, `:formatter_options`, `:class` and
      `:input_class` — as for `percent_input/1`.

    * `:value` — the value to show. A `Decimal`, an integer or a
      float is the fraction (`0.045` shows as `45`); a string is
      text the user typed, which shows as the figure it reads as,
      or as typed when it is not a per mille. Otherwise pulled
      from `@form[@field]`.

    * `:min`, `:max` — bounds on the figure, so `max={1000}` is
      1000‰.

    * `:decimals` — maximum fractional digits of the figure:
      `decimals={1}` allows `45.5‰`. A value with more is shown
      with all its digits, never rounded.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the input
      markup.

    ### Examples

        <.permille_input form={@form} field={:alcohol_limit} min={0} max={1000} />
        <.permille_input name="gradient" value={Decimal.new("0.045")} />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:value, :any, default: nil)
    attr(:locale, :any, default: nil)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:decimals, :integer, default: nil)
    attr(:align, :atom, default: :left, values: [:left, :right, :center])
    attr(:placeholder, :string, default: nil)
    attr(:js, :boolean, default: true)
    attr(:formatter_options, :any, default: nil)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:rest, :global, include: ~w(disabled readonly required autofocus))

    def permille_input(assigns) do
      assigns =
        assigns
        |> assign_common()
        |> assign_permille()

      ~H"""
      <div
        class={["number-input-wrapper", "permille-input-wrapper", @class]}
        data-locale-input="number"
        data-locale={@locale_data.locale}
        data-decimal={@locale_data.decimal}
        data-group={@locale_data.group}
        data-grouping={grouping_attr(@sign_data.grouping || @locale_data.grouping)}
        data-number-system={@locale_data.number_system}
        data-digits={@locale_data.digits}
        data-minus={@locale_data.minus_sign}
        data-permille={@sign_data.sign}
        data-permille-position={@sign_data.position}
        data-decimals={value_attr(@decimals)}
        data-min={value_attr(@min)}
        data-max={value_attr(@max)}
        data-formatter-options={FormatterOptions.encode(@formatter_options)}
        phx-hook={hook_name(@js)}
        id={"#{@id}-wrapper"}
        dir="ltr"
      >
        <span :if={@sign_data.position == :prefix} class="permille-input-sign">{@sign_data.sign <> @sign_data.spacing}</span>
        <input
          type="text"
          inputmode="decimal"
          name={@name}
          id={@id}
          value={@formatted_value}
          data-amount={@plain_amount}
          class={["number-input-field", "permille-input-field", text_align_class(@align), @input_class]}
          autocomplete="off"
          dir="ltr"
          placeholder={@placeholder}
          {@rest}
        />
        <span :if={@sign_data.position == :suffix} class="permille-input-sign">{@sign_data.spacing <> @sign_data.sign}</span>
      </div>
      """
    end

    # ── Internal: shared assigns ──────────────────────────────

    defp assign_common(assigns) do
      language_tag = Localize.Inputs.Locale.resolve(assigns[:locale])
      locale_data = safe_number_for_locale(language_tag)

      %{name: name, id: id, value: value} = Localize.Inputs.Field.resolve(assigns)

      assigns
      |> assign(:language_tag, language_tag)
      |> assign(:locale_data, locale_data)
      |> assign(:name, name)
      |> assign(:id, id)
      |> assign(:value, value)
      |> assign(:placeholder, string_or_nil(assigns[:placeholder]))
      |> assign(:class, class_value(assigns[:class]))
      |> assign(:input_class, class_value(assigns[:input_class]))
    end

    defp assign_number_value(assigns) do
      {formatted, plain_amount} = format_value(assigns.value, assigns.language_tag)

      assigns
      |> assign(:formatted_value, formatted)
      |> assign(:plain_amount, plain_amount)
    end

    defp assign_percent(assigns) do
      assign_fraction(assigns, :percent, safe_sign_for_locale(assigns.language_tag, :percent))
    end

    defp assign_permille(assigns) do
      assign_fraction(assigns, :permille, safe_sign_for_locale(assigns.language_tag, :permille))
    end

    defp assign_fraction(assigns, kind, sign_data) do
      {formatted, plain_amount} =
        format_fraction_value(assigns.value, assigns.language_tag, kind, sign_data)

      assigns
      |> assign(:sign_data, sign_data)
      |> assign(:formatted_value, formatted)
      |> assign(:plain_amount, plain_amount)
    end

    # A percent input shows the figure, the value times 100, and a per
    # mille input the value times 1000. A string is text the user typed,
    # the figure with or without the sign: it shows as the figure it
    # reads as, or as typed when it does not read, so the user can
    # correct it. Multiplying moves the decimal point, so the figure is
    # exact: 0.29 shows as 29, never 28.999999999999996.
    defp format_fraction_value(_value, nil, _kind, _sign_data) do
      {"", nil}
    end

    defp format_fraction_value(value, language_tag, kind, sign_data) when is_binary(value) do
      case parse_fraction(value, language_tag, kind) do
        {:ok, nil} -> {"", nil}
        {:ok, fraction} -> format_fraction_value(fraction, language_tag, kind, sign_data)
        {:error, _} -> {String.replace_invalid(value), nil}
      end
    end

    # A value too wide to write out renders blank before its figure
    # is built: multiplying `1e1000000` by 100 would expand it.
    defp format_fraction_value(value, language_tag, kind, sign_data) do
      if Localize.Inputs.Number.Parser.representable?(value) do
        value
        |> without_negative_zero()
        |> figure(places(kind))
        |> format_figure(language_tag, sign_data)
      else
        {"", nil}
      end
    end

    defp parse_fraction(value, language_tag, :percent) do
      Localize.Inputs.Number.Parser.parse_percent(value, locale: language_tag)
    end

    defp parse_fraction(value, language_tag, :permille) do
      Localize.Inputs.Number.Parser.parse_permille(value, locale: language_tag)
    end

    defp places(:percent) do
      2
    end

    defp places(:permille) do
      3
    end

    # The figure is grouped as the locale writes a percent, which is not
    # always as it writes a number: Bengali writes `1,23,456` and
    # `123,456%`, and `parse_percent/2` reads the figure back by the
    # percent pattern's groups. A per mille takes the percent pattern.
    defp format_figure(%Decimal{} = figure, language_tag, %Percent{figure_format: format})
         when is_binary(format) do
      format_number(figure, language_tag, format: format)
    end

    defp format_figure(figure, language_tag, _sign_data) do
      format_value(figure, language_tag)
    end

    # A whole figure is built on the coefficient, since
    # `Decimal.to_string/2` writes zero times 100 as "000".
    defp figure(%Decimal{coef: coef, exp: exp} = value, places)
         when is_integer(coef) and exp + places > 0 do
      struct!(value, coef: coef * Integer.pow(10, exp + places), exp: 0)
    end

    defp figure(%Decimal{coef: coef, exp: exp} = value, places) when is_integer(coef) do
      struct!(value, exp: exp + places)
    end

    defp figure(value, places) when is_integer(value) do
      value
      |> Decimal.new()
      |> figure(places)
    end

    defp figure(value, places) when is_float(value) do
      value
      |> Decimal.from_float()
      |> figure(places)
    end

    # NaN, an infinity and anything that is not a number render blank.
    defp figure(_value, _places) do
      nil
    end

    # Render the value as a pair: the locale-formatted text for the
    # input's `value` attribute, and the plain decimal string
    # (`"1234.56"`) for its `data-amount` attribute, or `nil` when
    # there is no number.
    #
    # The JS hook starts AutoNumeric from `data-amount`, never from
    # the formatted text: AutoNumeric reads a grouped integer such
    # as `"1.234"` (de, nl, pt) as 1.234, and cannot read direction
    # marks.
    #
    # Blank input renders blank. Text that does not parse renders
    # as typed with no `data-amount`, so the user can correct it;
    # bytes that are not valid UTF-8 render as U+FFFD, since LiveView
    # cannot JSON-encode a diff that holds them (a URL query such as
    # `?n=1%FF` decodes to one).
    # NaN, an infinity, a value too wide to write out, and a value
    # that cannot be formatted render blank rather than crashing the
    # page, as does any value when not
    # even `:en` validates (`Localize.Inputs.Locale.resolve/1` returns `nil`).
    defp format_value(_value, nil) do
      {"", nil}
    end

    defp format_value(nil, _language_tag) do
      {"", nil}
    end

    defp format_value("", _language_tag) do
      {"", nil}
    end

    defp format_value(value, language_tag) when is_binary(value) do
      case Localize.Inputs.Number.Parser.parse_number(value, locale: language_tag) do
        {:ok, nil} -> {"", nil}
        {:ok, parsed} -> format_value(parsed, language_tag)
        {:error, _} -> {String.replace_invalid(value), nil}
      end
    end

    # The value keeps its own fraction digits: the locale's standard
    # pattern rounds to three ("1.23456" became "1.235"), and a form
    # submitted without the hook sent the rounded number back. A
    # value with more digits than `:decimals` allows is shown as it
    # is, for the validator to report rather than to be rounded.
    #
    # NaN, the infinities and a value of more than 6144 digits render
    # blank: no form can submit one, Localize formats them as "NaN"
    # or "∞", which would not parse back, and Decimal will not write
    # out the widest.
    defp format_value(value, language_tag) when is_number(value) or is_struct(value, Decimal) do
      if Localize.Inputs.Number.Parser.representable?(value) do
        value
        |> without_negative_zero()
        |> format_number(language_tag)
      else
        {"", nil}
      end
    end

    defp format_value(_value, _language_tag) do
      {"", nil}
    end

    # The value is written in the input's number system, which is
    # `:latn` where the locale's own is algorithmic: `en-u-nu-roman`
    # wrote −7 as "−VII" and `zh-u-nu-hant` 1234.5 as words, neither of
    # which can be typed or parsed back.
    defp format_number(value, language_tag, format_options \\ []) do
      options =
        [locale: language_tag, max_fractional_digits: fraction_digits(value)] ++
          number_system_option(language_tag) ++ format_options

      case Localize.Number.to_string(value, options) do
        {:ok, formatted} -> readable_text(formatted, value)
        {:error, _} -> {"", nil}
      end
    end

    # Text longer than the parser reads renders blank: an untouched
    # field would fail as not a number on submit. The cap is bytes,
    # so a locale with multi-byte digits reaches it with fewer digits.
    defp readable_text(formatted, value) do
      if byte_size(formatted) <= Localize.Number.Parser.max_number_bytes() do
        {formatted, plain_amount(value)}
      else
        {"", nil}
      end
    end

    defp number_system_option(language_tag) do
      case Symbols.input_number_system(language_tag) do
        {:ok, number_system} -> [number_system: number_system]
        {:error, _exception} -> []
      end
    end

    defp fraction_digits(%Decimal{coef: coef, exp: exp}) when is_integer(coef) do
      max(0, -exp)
    end

    defp fraction_digits(%Decimal{}) do
      0
    end

    defp fraction_digits(value) when is_integer(value) do
      0
    end

    defp fraction_digits(value) when is_float(value) do
      value
      |> Decimal.from_float()
      |> fraction_digits()
    end

    defp plain_amount(%Decimal{} = value) do
      Localize.Inputs.Number.Parser.to_canonical(value)
    end

    defp plain_amount(value) when is_integer(value) do
      Integer.to_string(value)
    end

    defp plain_amount(value) when is_float(value) do
      Localize.Inputs.Number.Parser.to_canonical(value)
    end

    # A negative zero renders as 0: Localize writes it "-0".
    defp without_negative_zero(%Decimal{coef: 0} = value) do
      %{value | sign: 1}
    end

    # -0.0 + 0.0 is 0.0. A literal 0.0 is not enough: before OTP 27
    # 0.0 and -0.0 were the same term, so the compiler returned the
    # guarded value itself, -0.0.
    defp without_negative_zero(value) when is_float(value) and value == 0.0 do
      value + 0.0
    end

    defp without_negative_zero(value) do
      value
    end

    # A bound or `:decimals` renders as text. The component is
    # render-path code, so a typo'd attr like `min={%{}}` must not
    # crash the page: a value that is not a string, a number, a
    # `Decimal` or an atom drops the attribute (Phoenix omits an
    # attribute whose value is `nil`). A number is written in plain
    # form, as `data-amount` is: a float as `100000000000000000000`,
    # not `1.0e20`, and a number of more than 6144 digits (on which
    # `Decimal.to_string/2` raised) or one that is not finite drops
    # the attribute.
    defp value_attr(value) when is_binary(value) do
      value
    end

    defp value_attr(value) when is_number(value) do
      Localize.Inputs.Number.Parser.to_canonical(value)
    end

    defp value_attr(%Decimal{} = value) do
      Localize.Inputs.Number.Parser.to_canonical(value)
    end

    defp value_attr(value) when is_atom(value) and not is_nil(value) do
      Atom.to_string(value)
    end

    defp value_attr(_value) do
      nil
    end

    defp hook_name(true) do
      "NumberInput"
    end

    defp hook_name(_js) do
      nil
    end

    defp picker_hook_name(true) do
      "UnitPicker"
    end

    defp picker_hook_name(_js) do
      nil
    end

    defp input_mode(true) do
      "numeric"
    end

    defp input_mode(_integer) do
      "decimal"
    end

    defp text_align_class(:left) do
      "text-left"
    end

    defp text_align_class(:center) do
      "text-center"
    end

    defp text_align_class(:right) do
      "text-right"
    end

    defp text_align_class(_align) do
      "text-left"
    end

    # The locale's digit grouping as "first,rest" ("3,2" for
    # 12,34,567), for the hook to choose AutoNumeric's group
    # spacing. The empty fallback `%Symbols{}` has no grouping.
    defp grouping_attr(%{first: first, rest: rest}) do
      "#{first},#{rest}"
    end

    defp grouping_attr(_grouping) do
      nil
    end

    # ── unit_input + unit_picker ─────────────────────────────

    @doc """
    Locale-aware number + unit-of-measure input.

    Renders a number input paired with a searchable
    `unit_picker/1` for a given measurement category
    (`"length"`, `"volume"`, `"mass"`, …). The picker is
    grouped into **Preferred** (units in the locale's
    measurement system — metric, US, or UK) and **All units**
    (every known unit in the category). Unit display names are
    localized via `Localize.Unit.display_name/2`.

    Submits as a nested map:

        params[field] = %{"amount" => "1.5", "unit" => "meter"}

    Parse on the server with the locale you already have, and
    check the unit with
    `Localize.Inputs.Number.Validator.validate_unit/2`.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:form` — the `Phoenix.HTML.Form` the field belongs to.

    * `:field` — the form field as an atom. The amount and unit
      sub-fields submit under `params[field][amount]` and
      `params[field][unit]`.

    * `:name` — the base name, for an input that belongs to no
      form. The sub-fields are named `<name>[amount]` and
      `<name>[unit]`. Takes precedence over `:form` and
      `:field`.

    * `:id` — the base id. Defaults to the form field's id, or
      one derived from `:name`.

    * `:value` — the value: a map with `"amount"` and `"unit"`
      (or `:amount` and `:unit`) keys, or a bare amount.
      Otherwise pulled from `@form[@field]`.

    * `:category` — the unit category as a string (e.g.
      `"length"`). **Required.** See
      `Localize.Inputs.Number.Unit.known_categories/0`; month and
      year are `"year-duration"`, not `"duration"`.

    * `:default_unit` — the unit selected by default. If `nil`,
      the first preferred unit for the locale is selected.

    * `:locale` — display locale, as a string, an atom or a
      `t:Localize.LanguageTag.t/0`. Defaults to
      `Localize.get_locale/0`. It is validated once per render;
      an invalid locale renders with `:en`. The unit picker's
      labels are translated into it, and are English for a
      locale the catalog has no translations for.

    * `:integer`, `:min`, `:max`, `:decimals`, `:align`,
      `:placeholder`, `:formatter_options`, `:class`,
      `:input_class` — as for `number_input/1`.

    * `:js` — set to `false` to skip the `phx-hook` attribute on
      the amount field and to render the unit picker as a native
      `<select>`, as `unit_picker/1` describes. Pass it on a page
      without LiveView, where the hooked picker cannot change the
      unit.

    * `:include_prefixed` — deprecated, and has no effect: the
      All-units section lists every unit in the category.

    * `:picker_class` — extra classes for the unit picker.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the input
      and picker markup.

    ### Examples

        <.unit_input form={@form} field={:height} category="length" />

        <.unit_input
          form={@form}
          field={:weight}
          category="mass"
          default_unit="kilogram"
          min={0}
        />

        <.unit_input name="height" value={%{"amount" => "1.8", "unit" => "meter"}} category="length" />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:category, :string, required: true)
    attr(:default_unit, :string, default: nil)
    attr(:locale, :any, default: nil)
    attr(:value, :any, default: nil)
    attr(:integer, :boolean, default: false)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:decimals, :integer, default: nil)
    attr(:align, :atom, default: :left, values: [:left, :right, :center])
    attr(:placeholder, :string, default: nil)
    attr(:include_prefixed, :boolean, default: false)
    attr(:js, :boolean, default: true)
    attr(:formatter_options, :any, default: nil)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:picker_class, :string, default: nil)
    attr(:rest, :global, include: ~w(disabled readonly required autofocus))

    def unit_input(assigns) do
      assigns =
        assigns
        |> assign_unit_common()
        |> assign_unit_value()

      ~H"""
      <div
        class={["unit-input-wrapper", @class]}
        id={"#{@id}-wrapper"}
        data-unit-input
        data-category={string_or_nil(@category)}
      >
        <input
          type="text"
          inputmode={input_mode(@integer)}
          name={@name_base && "#{@name_base}[amount]"}
          id={"#{@id}-amount"}
          value={@formatted_amount}
          data-amount={@plain_amount}
          class={["unit-input-field", text_align_class(@align), @input_class]}
          autocomplete="off"
          dir="ltr"
          placeholder={@placeholder}
          data-locale-input="number"
          data-locale={@locale_data.locale}
          data-decimal={@locale_data.decimal}
          data-group={@locale_data.group}
          data-grouping={grouping_attr(@locale_data.grouping)}
          data-number-system={@locale_data.number_system}
          data-digits={@locale_data.digits}
          data-minus={@locale_data.minus_sign}
          data-integer={value_attr(@integer)}
          data-decimals={value_attr(@decimals)}
          data-min={value_attr(@min)}
          data-max={value_attr(@max)}
          data-formatter-options={FormatterOptions.encode(@formatter_options)}
          phx-hook={hook_name(@js)}
          {@rest}
        />
        <.unit_picker
          name={@name_base && "#{@name_base}[unit]"}
          input_id={"#{@id}-unit"}
          current={@selected_unit}
          category={@category}
          locale={@language_tag}
          class={@picker_class}
          id={"#{@id}-picker"}
          js={@js}
        />
      </div>
      """
    end

    @doc """
    Standalone locale-aware unit picker.

    Searchable picker grouped into a **Preferred** section
    (units in the locale's measurement system) and an
    **All units** section (every known unit in the category).
    Selecting a row updates a hidden input that the picker
    serialises on form submission and emits a
    `localize-inputs:unit-change` `CustomEvent` so any enclosing
    `unit_input/1` can react.

    With the `UnitPicker` hook, the trigger opens and closes the
    picker. While it is open, the arrow keys move through the rows,
    Enter chooses the focused row (in the search box, the first row
    the search leaves) without submitting the form, and Escape
    closes it. A click or a Tab outside closes it and leaves focus
    where the user put it.

    With `js={false}` the picker is a native `<select>` with the
    same name, sections and labels, so the unit can be changed in a
    form that runs no hooks. A page without LiveView, such as a
    controller-rendered form, never starts the hook, so pass
    `js={false}` there: the hooked picker's trigger does nothing
    without it. A current unit the sections do not list stays the
    selected option, and with no current unit a blank option is
    selected, so an untouched picker submits the value it was given.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:current` — the currently-selected unit name (string).
      **Required.**

    * `:category` — the unit category. **Required.**

    * `:locale` — display locale, as a string, an atom or a
      `t:Localize.LanguageTag.t/0`. Defaults to
      `Localize.get_locale/0`. It is validated once per render;
      an invalid locale renders with `:en`. The unit picker's
      labels are translated into it, and are English for a
      locale the catalog has no translations for.

    * `:form` + `:field` — when given, the hidden value input
      is named `Phoenix.HTML.Form.input_name(form, field)`.

    * `:name` — explicit hidden-input name. Overrides
      `:form`/`:field`. Used by `unit_input/1` to inject a
      nested name like `height[unit]`.

    * `:input_id` — explicit id for the hidden value input.

    * `:include_prefixed` — deprecated, and has no effect.

    * `:variant` — `:auto` (default), `:dropdown`, or `:sheet`.

    * `:js` — set to `false` to render a native `<select>` in
      place of the hooked picker (see above).

    * `:id` — the picker's id. Give one in a LiveView: without
      it the picker gets a new id, and its hook remounts, on every
      render.

    * `:class`, `:button_class`, `:overlay_class`, `:row_class` —
      extra classes for the picker's parts.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the picker
      markup.

    ### Examples

        <.unit_picker form={@form} field={:unit} current="meter" category="length" />

        <.unit_picker name="filter[unit]" current={@unit} category="mass" variant={:sheet} />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)

    attr(:name, :string,
      default: nil,
      doc:
        "Explicit hidden-input name. Overrides form+field. Used by `unit_input/1` to inject a nested name like `height[unit]`."
    )

    attr(:input_id, :string, default: nil, doc: "Explicit id for the hidden value input.")
    attr(:current, :string, required: true)
    attr(:category, :string, required: true)
    attr(:locale, :any, default: nil)
    attr(:include_prefixed, :boolean, default: false)
    attr(:variant, :atom, default: :auto, values: [:auto, :dropdown, :sheet])
    attr(:js, :boolean, default: true)
    attr(:id, :string, default: nil)
    attr(:class, :string, default: nil)
    attr(:button_class, :string, default: nil)
    attr(:overlay_class, :string, default: nil)
    attr(:row_class, :string, default: nil)

    def unit_picker(assigns) do
      assigns = assign_unit_picker(assigns)

      if assigns.js == true do
        hooked_unit_picker(assigns)
      else
        native_unit_picker(assigns)
      end
    end

    defp hooked_unit_picker(assigns) do
      ~H"""
      <div
        class={["unit-picker", @class]}
        id={@id}
        data-unit-picker
        data-locale={@unit_data.locale}
        data-current={@current}
        data-variant={value_attr(@variant)}
        data-category={string_or_nil(@category)}
        phx-hook={picker_hook_name(@js)}
      >
        <button
          type="button"
          class={["unit-picker-trigger", @button_class]}
          data-unit-picker-trigger
          aria-haspopup="listbox"
          aria-expanded="false"
        >
          <span class="unit-picker-current">{@current_display}</span>
          <span class="unit-picker-caret" aria-hidden="true">▾</span>
        </button>
        <%= if @hidden_name do %>
          <input
            type="hidden"
            name={@hidden_name}
            id={@hidden_id}
            value={@current}
            data-unit-picker-value
          />
        <% end %>
        <div
          class={["unit-picker-overlay", @overlay_class]}
          data-unit-picker-overlay
          role="dialog"
          aria-label={@labels.choose_unit}
          hidden
        >
          <div class="unit-picker-search-row">
            <input
              type="search"
              class="unit-picker-search"
              data-unit-picker-search
              placeholder={@labels.search_placeholder}
              aria-label={@labels.filter_units}
            />
            <button
              type="button"
              class="unit-picker-close"
              data-unit-picker-close
              aria-label={@labels.close_unit_picker}
            >×</button>
          </div>
          <ul class="unit-picker-list" role="listbox" data-unit-picker-list>
            <%= for {section_label, rows} <- @sections do %>
              <%= if match?([_ | _], rows) do %>
                <li class="unit-picker-section" role="presentation">{section_label}</li>
                <%= for row <- rows do %>
                  <li
                    class={["unit-picker-row", @row_class]}
                    role="option"
                    tabindex="-1"
                    data-unit-picker-row
                    data-code={row.code}
                    data-name={row.name}
                    aria-selected={selected_attr(row.code, @current)}
                  >
                    <span class="unit-picker-row-name">{row.name}</span>
                    <span class="unit-picker-row-code">{row.code}</span>
                  </li>
                <% end %>
              <% end %>
            <% end %>
            <li class="unit-picker-empty" data-unit-picker-empty hidden>{@labels.no_matches}</li>
          </ul>
        </div>
      </div>
      """
    end

    # Without its hook nothing opens the trigger, so the picker is a
    # native select: it submits under the hidden input's name, lists
    # the same sections with the same labels, and keeps a current
    # unit the sections do not list (or none) as its selected option,
    # so an untouched field submits the value it was given.
    defp native_unit_picker(assigns) do
      ~H"""
      <div
        class={["unit-picker", "unit-picker-native", @class]}
        id={@id}
        data-unit-picker
        data-locale={@unit_data.locale}
        data-current={@current}
        data-category={string_or_nil(@category)}
      >
        <select
          name={@hidden_name}
          id={@hidden_id}
          class={["unit-picker-select", @button_class]}
          aria-label={@labels.choose_unit}
        >
          <option :if={is_nil(@current)} value="" selected></option>
          <option :if={@current_unlisted} value={@current} selected>{@current_display}</option>
          <%= for {section_label, rows} <- @sections, match?([_ | _], rows) do %>
            <optgroup label={section_label}>
              <option :for={row <- rows} value={row.code} selected={row.code == @current}>
                {row.name}
              </option>
            </optgroup>
          <% end %>
        </select>
      </div>
      """
    end

    # ── Internal: unit_input assigns ──────────────────────────

    defp assign_unit_common(assigns) do
      language_tag = Localize.Inputs.Locale.resolve(assigns[:locale])
      locale_data = safe_number_for_locale(language_tag)

      # A missing `:category` (a required attribute) renders an empty
      # picker rather than raising `KeyError` on the render path.
      category = assigns[:category]

      unit_data =
        safe_unit_for_locale(language_tag, category: category)

      %{name: name_base, id: id, value: value} = Localize.Inputs.Field.resolve(assigns)

      assigns
      |> assign(:language_tag, language_tag)
      |> assign(:locale_data, locale_data)
      |> assign(:unit_data, unit_data)
      |> assign(:category, category)
      |> assign(:name_base, name_base)
      |> assign(:id, id)
      |> assign(:value, value)
      |> assign(:placeholder, string_or_nil(assigns[:placeholder]))
      |> assign(:class, class_value(assigns[:class]))
      |> assign(:input_class, class_value(assigns[:input_class]))
      |> assign(:picker_class, class_value(assigns[:picker_class]))
    end

    defp assign_unit_value(assigns) do
      {amount, unit} = extract_amount_and_unit(assigns.value)

      selected_unit =
        valid_text(unit || assigns[:default_unit] || default_unit(assigns.unit_data))

      {formatted, plain_amount} = format_value(amount, assigns.language_tag)

      assigns
      |> assign(:formatted_amount, formatted)
      |> assign(:plain_amount, plain_amount)
      |> assign(:selected_unit, selected_unit)
    end

    # unit_input form values come in three shapes:
    #   nil/"" — no value
    #   %{"amount" => ..., "unit" => ...} — fully-formed submit
    #   a bare amount (binary/Decimal/integer) — value only
    defp extract_amount_and_unit(nil) do
      {nil, nil}
    end

    defp extract_amount_and_unit("") do
      {nil, nil}
    end

    # A `Decimal` is a struct, so it would otherwise match the map
    # clause below and lose its amount.
    defp extract_amount_and_unit(%Decimal{} = amount) do
      {amount, nil}
    end

    defp extract_amount_and_unit(%{} = map) do
      amount = Map.get(map, "amount") || Map.get(map, :amount)
      unit = Map.get(map, "unit") || Map.get(map, :unit)
      {blank_to_nil(amount), blank_to_nil(valid_text(unit))}
    end

    defp extract_amount_and_unit(other) do
      {other, nil}
    end

    defp blank_to_nil("") do
      nil
    end

    defp blank_to_nil(value) do
      value
    end

    # A submitted unit is rendered back into the page, so bytes that
    # are not valid UTF-8 are replaced, as for an amount.
    defp valid_text(value) when is_binary(value) do
      String.replace_invalid(value)
    end

    defp valid_text(value) do
      value
    end

    # ── Defensive locale-data wrappers ────────────────────────

    # The fallback chain stops at `:en` — if even `:en` errors,
    # that's a Localize installation problem worth surfacing.
    defp safe_number_for_locale(nil) do
      struct!(Symbols)
    end

    defp safe_number_for_locale(locale) do
      case Symbols.number_for_locale(locale) do
        {:ok, data} ->
          data

        _ ->
          case Symbols.number_for_locale(:en) do
            {:ok, data} -> data
            _ -> struct!(Symbols)
          end
      end
    end

    defp safe_sign_for_locale(nil, kind) do
      default_sign(kind)
    end

    defp safe_sign_for_locale(language_tag, kind) do
      case sign_for_locale(language_tag, kind) do
        {:ok, sign_data} ->
          sign_data

        _ ->
          case sign_for_locale(:en, kind) do
            {:ok, sign_data} -> sign_data
            _ -> default_sign(kind)
          end
      end
    end

    defp sign_for_locale(locale, :percent) do
      Percent.percent_for_locale(locale)
    end

    defp sign_for_locale(locale, :permille) do
      Percent.permille_for_locale(locale)
    end

    defp default_sign(:percent) do
      struct!(Percent, sign: "%", position: :suffix, spacing: "")
    end

    defp default_sign(:permille) do
      struct!(Percent, sign: "‰", position: :suffix, spacing: "")
    end

    defp safe_unit_for_locale(nil, _options) do
      struct!(Unit, preferred_units: [], all_units: [])
    end

    defp safe_unit_for_locale(locale, options) do
      case Unit.unit_for_locale(locale, options) do
        {:ok, data} ->
          data

        _ ->
          case Unit.unit_for_locale(:en, options) do
            {:ok, data} ->
              data

            _ ->
              # Defaults of `nil` would crash any downstream
              # `Enum.map(unit_data.preferred_units, ...)` with
              # `Protocol.UndefinedError`. Coalesce the
              # iterable fields to empty lists so the render
              # path never sees a non-enumerable.
              struct!(Unit, preferred_units: [], all_units: [])
          end
      end
    end

    defp default_unit(%Unit{preferred_units: [{name, _} | _]}) do
      name
    end

    defp default_unit(%Unit{all_units: [{name, _} | _]}) do
      name
    end

    defp default_unit(_) do
      nil
    end

    defp assign_unit_picker(assigns) do
      language_tag = Localize.Inputs.Locale.resolve(assigns[:locale])

      # A missing `:category` (a required attribute) renders an empty
      # picker rather than raising `KeyError` on the render path.
      category = assigns[:category]

      current = string_or_nil(assigns[:current])

      unit_data =
        safe_unit_for_locale(language_tag, category: category, unit: current)

      id = picker_id(assigns[:id])
      {hidden_name, hidden_id} = unit_picker_hidden(assigns, id)
      labels = unit_picker_labels(language_tag)
      sections = unit_picker_sections(unit_data, labels)

      assigns
      |> assign(:js, Map.get(assigns, :js, true))
      |> assign(:unit_data, unit_data)
      |> assign(:category, category)
      |> assign(:labels, labels)
      |> assign(:sections, sections)
      |> assign(:current_unlisted, unlisted?(current, sections))
      |> assign(:id, id)
      |> assign(:hidden_name, hidden_name)
      |> assign(:hidden_id, hidden_id)
      |> assign(:current, current)
      |> assign(:current_display, unit_picker_display(unit_data, current))
      |> assign(:class, class_value(assigns[:class]))
      |> assign(:button_class, class_value(assigns[:button_class]))
      |> assign(:overlay_class, class_value(assigns[:overlay_class]))
      |> assign(:row_class, class_value(assigns[:row_class]))
    end

    # The labels are looked up here, in the picker's locale, rather
    # than in the template, whose expressions are evaluated later,
    # outside `with_gettext_locale/2`.
    defp unit_picker_labels(language_tag) do
      Localize.Inputs.Locale.with_gettext_locale(language_tag, fn ->
        %{
          choose_unit: ~t"Choose unit",
          search_placeholder: ~t"Search unit name or code…",
          filter_units: ~t"Filter units",
          close_unit_picker: ~t"Close unit picker",
          no_matches: ~t"No matches",
          preferred: ~t"Preferred",
          all_units: ~t"All units"
        }
      end)
    end

    defp unlisted?(nil, _sections) do
      false
    end

    defp unlisted?(current, sections) do
      not Enum.any?(sections, fn {_label, rows} ->
        Enum.any?(rows, &(&1.code == current))
      end)
    end

    defp unit_picker_sections(unit_data, labels) do
      preferred_rows =
        Enum.map(unit_data.preferred_units, fn {name, display} ->
          %{code: name, name: display}
        end)

      all_rows =
        unit_data.all_units
        |> Enum.reject(fn {name, _} ->
          Enum.any?(unit_data.preferred_units, fn {pname, _} -> pname == name end)
        end)
        |> Enum.map(fn {name, display} -> %{code: name, name: display} end)

      [
        {labels.preferred, preferred_rows},
        {labels.all_units, all_rows}
      ]
    end

    # Same three-priority naming scheme as currency_picker:
    # 1) an explicit `name=` attr (used when embedded in
    #    unit_input to inject a nested name like `height[unit]`),
    # 2) a form+field pair (standalone use),
    # 3) nothing — the picker is purely client-side state.
    defp unit_picker_hidden(assigns, id) do
      case assigns[:name] do
        explicit when is_binary(explicit) ->
          {explicit, hidden_input_id(assigns[:input_id], id)}

        _other ->
          form_hidden_name(assigns, id)
      end
    end

    defp form_hidden_name(%{form: %Phoenix.HTML.Form{}, field: field} = assigns, id)
         when not is_nil(field) do
      case Localize.Inputs.Field.resolve(Map.take(assigns, [:form, :field])) do
        %{name: name} when is_binary(name) -> {name, "#{id}-value"}
        _other -> {nil, nil}
      end
    end

    defp form_hidden_name(_assigns, _id) do
      {nil, nil}
    end

    defp hidden_input_id(input_id, id) do
      if is_binary(input_id) do
        input_id
      else
        "#{id}-value"
      end
    end

    # A stable id keeps the `UnitPicker` hook mounted across renders;
    # without one the picker gets a fresh id on every render.
    defp picker_id(id) when is_binary(id) and id != "" do
      id
    end

    defp picker_id(_id) do
      "unit-picker-#{System.unique_integer([:positive])}"
    end

    # A string attribute is rendered into the page, and LiveView's diff
    # encoder raises on bytes that are not valid UTF-8, so they are
    # replaced: a `current` unit taken from the request (`?unit=%FF`)
    # crashed the picker's render.
    defp string_or_nil(value) when is_binary(value) do
      String.replace_invalid(value)
    end

    defp string_or_nil(_value) do
      nil
    end

    # A class attribute is a string or a list of strings (and `nil`
    # or `false` for a condition that did not hold); anything else
    # is dropped rather than raised by the HTML encoder.
    defp class_value(value) when is_binary(value) do
      value
    end

    defp class_value(value) when is_list(value) do
      Enum.filter(value, &is_binary/1)
    end

    defp class_value(_value) do
      nil
    end

    defp selected_attr(code, current) do
      if code == current do
        "true"
      end
    end

    defp unit_picker_display(unit_data, current) do
      units = unit_data.preferred_units ++ unit_data.all_units

      case Enum.find(units, fn {name, _display} -> name == current end) do
        {_name, display} -> display
        nil -> unit_data.unit_display_name || current
      end
    end
  end
end

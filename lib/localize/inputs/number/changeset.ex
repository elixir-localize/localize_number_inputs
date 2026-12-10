if Code.ensure_loaded?(Ecto.Changeset) do
  defmodule Localize.Inputs.Number.Changeset do
    @moduledoc """
    Ecto.Changeset helpers for `Localize.Inputs`.

    Only compiled when `:ecto` is loaded.

        schema "products" do
          field :quantity, :integer
          field :rating,   :decimal
          field :discount, :decimal
        end

        def changeset(product, attrs) do
          product
          |> Ecto.Changeset.cast(attrs, [:quantity, :rating, :discount])
          |> Localize.Inputs.Number.Changeset.validate_number(:quantity, min: 1)
          |> Localize.Inputs.Number.Changeset.validate_number(:rating, min: 0, max: 5, decimals: 1)
          |> Localize.Inputs.Number.Changeset.validate_percent(:discount, min: 0, max: 100)
        end

    The submitted text is in the user's locale, so parse it before
    casting: `Localize.Inputs.Number.Parser.parse_number/2` for a
    number, `Localize.Inputs.Number.Parser.parse_percent/2` for a
    percent, which returns the fraction (`"45"` is `0.45`), and
    `Localize.Inputs.Number.Parser.parse_permille/2` for a per
    mille (`"45"` is `0.045`).

    """

    alias Ecto.Changeset
    alias Localize.Inputs.Number.Validator

    @doc """
    Validates a `Decimal` / integer field with the rules from
    `Localize.Inputs.Number.Validator.validate_number/2`.

    ### Arguments

    * `changeset` is an `t:Ecto.Changeset.t/0`.

    * `field` is the field name as an atom.

    * `options` is a keyword list of options forwarded to
      `Localize.Inputs.Number.Validator.validate_number/2`.

    ### Options

    * `:required` — when `true`, `nil` is rejected.

    * `:min` — minimum allowed value.

    * `:max` — maximum allowed value.

    * `:decimals` — maximum number of fractional digits. Trailing
      zeros are not counted, so `"1.50"` has one.

    ### Returns

    * The changeset, with one error added per failing check, or
      with one `:options` error when `options` is not a keyword
      list, so that a mistyped call never passes a value unchecked.

    ### Examples

        iex> changeset = Ecto.Changeset.cast({%{}, %{quantity: :integer}}, %{"quantity" => 5}, [:quantity])
        iex> changeset = Localize.Inputs.Number.Changeset.validate_number(changeset, :quantity, min: 1, max: 10)
        iex> changeset.valid?
        true

    """
    @spec validate_number(Ecto.Changeset.t(), atom(), Keyword.t()) :: Ecto.Changeset.t()
    def validate_number(%Changeset{} = changeset, field, options \\ []) do
      value = Changeset.get_field(changeset, field)

      add_result(changeset, field, Validator.validate_number(value, options))
    end

    @doc """
    Validates a percent field, held as a fraction (`0.45`), with
    the rules from
    `Localize.Inputs.Number.Validator.validate_percent/2`.

    The options are percent figures, as
    `Localize.Inputs.Number.Components.percent_input/1` takes
    them: `max: 100` is 100%.

    ### Arguments

    * `changeset` is an `t:Ecto.Changeset.t/0`.

    * `field` is the field name as an atom.

    * `options` is a keyword list of options forwarded to
      `Localize.Inputs.Number.Validator.validate_percent/2`.

    ### Options

    * `:required` — when `true`, `nil` is rejected.

    * `:min` — minimum allowed percent figure.

    * `:max` — maximum allowed percent figure.

    * `:decimals` — maximum number of fractional digits of the
      percent figure. Trailing zeros are not counted, so `"45.000"`
      has none.

    ### Returns

    * The changeset, with one error added per failing check, or
      with one `:options` error when `options` is not a keyword
      list, so that a mistyped call never passes a value unchecked.

    ### Example

        iex> changeset = Ecto.Changeset.cast({%{}, %{rate: :decimal}}, %{"rate" => "1.5"}, [:rate])
        iex> changeset = Localize.Inputs.Number.Changeset.validate_percent(changeset, :rate, max: 100)
        iex> changeset.errors
        [rate: {"must be at most 100", [validation: :max]}]

    """
    @spec validate_percent(Ecto.Changeset.t(), atom(), Keyword.t()) :: Ecto.Changeset.t()
    def validate_percent(%Changeset{} = changeset, field, options \\ []) do
      value = Changeset.get_field(changeset, field)
      add_result(changeset, field, Validator.validate_percent(value, options))
    end

    @doc """
    Validates a per mille field, held as a fraction (`0.045`), with
    the rules from
    `Localize.Inputs.Number.Validator.validate_permille/2`.

    The options are per mille figures, as
    `Localize.Inputs.Number.Components.permille_input/1` takes
    them: `max: 1000` is 1000‰.

    ### Arguments

    * `changeset` is an `t:Ecto.Changeset.t/0`.

    * `field` is the field name as an atom.

    * `options` is a keyword list of options forwarded to
      `Localize.Inputs.Number.Validator.validate_permille/2`.

    ### Options

    * `:required` — when `true`, `nil` is rejected.

    * `:min` — minimum allowed per mille figure.

    * `:max` — maximum allowed per mille figure.

    * `:decimals` — maximum number of fractional digits of the per
      mille figure. Trailing zeros are not counted.

    ### Returns

    * The changeset, with one error added per failing check, or
      with one `:options` error when `options` is not a keyword
      list, so that a mistyped call never passes a value unchecked.

    ### Example

        iex> changeset = Ecto.Changeset.cast({%{}, %{rate: :decimal}}, %{"rate" => "0.045"}, [:rate])
        iex> changeset = Localize.Inputs.Number.Changeset.validate_permille(changeset, :rate, max: 40)
        iex> changeset.errors
        [rate: {"must be at most 40", [validation: :max]}]

    """
    @spec validate_permille(Ecto.Changeset.t(), atom(), Keyword.t()) :: Ecto.Changeset.t()
    def validate_permille(%Changeset{} = changeset, field, options \\ []) do
      value = Changeset.get_field(changeset, field)
      add_result(changeset, field, Validator.validate_permille(value, options))
    end

    defp add_result(changeset, _field, :ok) do
      changeset
    end

    defp add_result(changeset, field, {:error, %Localize.Inputs.ValidationError{errors: errors}}) do
      add_errors(changeset, field, errors)
    end

    defp add_result(changeset, field, {:error, %Localize.InvalidValueError{}}) do
      add_errors(changeset, field, options: "has validation options that are not a keyword list")
    end

    defp add_errors(changeset, field, errors) do
      Enum.reduce(errors, changeset, fn {kind, message}, acc ->
        Changeset.add_error(acc, field, message, validation: kind)
      end)
    end
  end
end

defmodule Localize.Inputs.Number.NameModeTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import Localize.Inputs.Number.Components

  describe "number_input/1 in name mode" do
    test "renders the name, a derived id and the formatted value" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.number_input name="min_price" value="1234.5" locale={:en} />
        """)

      assert html =~ ~s|name="min_price"|
      assert html =~ ~s|id="min_price"|
      assert html =~ ~s|id="min_price-wrapper"|
      assert html =~ ~s|value="1,234.5"|
      assert html =~ ~s|data-amount="1234.5"|
    end

    test "an explicit id and a nested name" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.number_input name="filter[min_price]" id="price" value={3} locale={:en} />
        """)

      assert html =~ ~s|name="filter[min_price]"|
      assert html =~ ~s|id="price"|
      assert html =~ ~s|value="3"|
    end

    test "with neither form nor name renders an unnamed input" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.number_input value={3} locale={:en} />
        """)

      assert html =~ ~s|class="number-input-field|
      refute html =~ ~r{\sname="}
    end
  end

  describe "number_input/1 in form mode" do
    test "still takes name, id and value from the form field" do
      assigns = %{form: Phoenix.HTML.FormData.to_form(%{"quantity" => 7}, as: :order)}

      html =
        rendered_to_string(~H"""
        <.number_input form={@form} field={:quantity} locale={:en} />
        """)

      assert html =~ ~s|name="order[quantity]"|
      assert html =~ ~s|id="order_quantity"|
      assert html =~ ~s|value="7"|
    end
  end

  describe "unit_input/1 in name mode" do
    test "renders <name>[amount] and <name>[unit] with the value" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.unit_input
          name="height"
          value={%{"amount" => "1.8", "unit" => "foot"}}
          category="length"
          locale={:en}
        />
        """)

      assert html =~ ~s|name="height[amount]"|
      assert html =~ ~s|name="height[unit]"|
      assert html =~ ~s|id="height-amount"|
      assert html =~ ~s|value="1.8"|
      assert html =~ ~s|value="foot"|
    end

    test "with neither form nor name renders unnamed inputs" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.unit_input category="length" locale={:en} />
        """)

      refute html =~ ~r{\sname="}
    end
  end
end

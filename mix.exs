defmodule Localize.NumberInputs.MixProject do
  use Mix.Project

  # Also change the version in package.json
  @version "0.5.0"
  @source_url "https://github.com/elixir-localize/localize_number_inputs"

  def project do
    [
      app: :localize_number_inputs,
      version: @version,
      name: "Localize.Inputs.Number",
      source_url: @source_url,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs(),
      elixirc_paths: elixirc_paths(Mix.env()),
      dialyzer: [
        plt_add_apps: ~w(ecto gettext mix phoenix_html phoenix_live_view)a,
        flags: [
          :error_handling,
          :unknown,
          :underspecs,
          :extra_return,
          :missing_return
        ]
      ]
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  defp description do
    "Locale-aware number-like form input components for Phoenix LiveView. " <>
      "`<.number_input>` (plain decimal/integer), `<.percent_input>` and `<.permille_input>` " <>
      "(a percent or per mille shown with the locale's sign) and `<.unit_input>` " <>
      "(number + unit-of-measure picker). " <>
      "Built on Localize CLDR data; AutoNumeric-backed live formatting."
  end

  defp package do
    [
      maintainers: ["Kip Cole"],
      licenses: ["Apache-2.0"],
      links: links(),
      files: ~w(lib priv mix.exs package.json README.md CHANGELOG.md LICENSE*)
    ]
  end

  defp links do
    %{
      "GitHub" => @source_url,
      "Readme" => "#{@source_url}/blob/v#{@version}/README.md",
      "Changelog" => "#{@source_url}/blob/v#{@version}/CHANGELOG.md"
    }
  end

  defp docs do
    [
      source_ref: "v#{@version}",
      main: "readme",
      extras: ["README.md", "CHANGELOG.md", "LICENSE.md"],
      formatters: ["html", "markdown"],
      groups_for_modules: [
        Components: [
          Localize.Inputs.Number.Components
        ],
        "Parsing and validation": [
          Localize.Inputs.Number.Parser,
          Localize.Inputs.Number.Validator,
          Localize.Inputs.Number.Changeset,
          Localize.Inputs.Number.FormatterOptions
        ],
        "Locale data": [
          Localize.Inputs.Number.Symbols,
          Localize.Inputs.Number.Percent,
          Localize.Inputs.Number.Unit
        ],
        Exceptions: [
          Localize.Inputs.Number.NoNumberSymbolsError,
          Localize.Inputs.Number.FormatterOptionsError
        ]
      ]
    ]
  end

  defp deps do
    [
      {:localize, "~> 1.14"},
      {:localize_inputs_core, "~> 0.3"},
      {:phoenix_html, "~> 4.0", optional: true},
      {:phoenix_live_view, "~> 1.0", optional: true},
      {:ecto, "~> 3.10", optional: true},
      # Not optional: Localize requires it, so every application has it.
      {:gettext, "~> 1.0"},
      {:ex_doc, "~> 0.30", only: [:dev, :release], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: :dev, runtime: false}
    ] ++ maybe_json_polyfill()
  end

  # json_polyfill (the EEP 68 `:json` module for OTP 26) is for this
  # project's own dev, test and CI runs only. An `only:` dependency
  # never enters the hex package, so the OTP of the machine that
  # publishes does not decide the package's dependencies. OTP 26
  # hosts add it themselves, as Localize already requires (its
  # supervisor raises at start without `:json`); see the README. It is
  # not fetched on OTP 27 and later, where `:json` is built in.
  defp maybe_json_polyfill do
    if Code.ensure_loaded?(:json) do
      []
    else
      [{:json_polyfill, "~> 0.2 or ~> 1.0", only: [:dev, :test]}]
    end
  end

  defp elixirc_paths(:test) do
    ["lib", "test/support"]
  end

  defp elixirc_paths(_) do
    ["lib"]
  end
end

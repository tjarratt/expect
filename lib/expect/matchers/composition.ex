defmodule Expect.Matchers.Composition do
  # @related [tests](test/expect/matchers/composition_test.exs)

  alias Expect.Matchers
  alias Expect.Matchers.CustomMatcher
  alias Expect.Matchers.ErrorResult
  alias Expect.Matchers.Result

  @moduledoc """
    Provides matchers that compose matchers. See docs for `satisfy_all` or `satisfy_any` for more details.
  """

  @doc """
  Verifies that `given` satisfies all provided matchers.

  ```
  iex> expect(2, to: satisfy_all([be_greater_than(0), be_greater_than(1)]))
  :ok

  iex> expect(1, to_not: satisfy_all([be_greater_than(0), be_greater_than(1)]))
  :ok
  ```
  """
  @spec satisfy_all(list(Matchers.t())) :: Matchers.t()
  def satisfy_all(matchers) when is_list(matchers) and matchers != [] do
    matcher_descriptions = matchers |> Enum.map_join(", ", & &1.name)

    %CustomMatcher{
      name: "satisfy all (#{matcher_descriptions})",
      fn: fn given ->
        grouped =
          matchers
          |> Enum.map(& &1.fn.(given))
          |> Enum.group_by(fn
            %Result{succeeded?: true} -> true
            %Result{succeeded?: false} -> false
            %ErrorResult{} -> :error
          end)

        failed = Map.get(grouped, false, [])
        errored = Map.get(grouped, :error, [])

        cond do
          errored != [] ->
            error_message = errored |> Enum.map_join(" and ", & &1.error)
            %ErrorResult{error: error_message}

          failed != [] ->
            %Result{succeeded?: false}

          true ->
            %Result{succeeded?: true}
        end
      end
    }
  end

  @doc """
  Convenient shorthand for `satisfy_all([first, second])`
  """
  @spec satisfy_both(Matchers.t(), Matchers.t()) :: Matchers.t()
  def satisfy_both(%CustomMatcher{} = first, %CustomMatcher{} = second) do
    satisfy_all([first, second])
  end

  @doc """
  Verifies that `given` satisfies at least one of the provided `matchers`.

  ```
  iex> expect(1, to: satisfy_any([be_greater_than(0), be_greater_than(1_000)]))
  :ok

  iex> expect(1, to_not: satisfy_any([be_greater_than(2), be_greater_than(1_000)]))
  :ok
  ```
  """
  @spec satisfy_any(list(Matchers.t())) :: Matchers.t()
  def satisfy_any(matchers) when is_list(matchers) and matchers != [] do
    matcher_descriptions = matchers |> Enum.map_join(", ", & &1.name)

    %CustomMatcher{
      name: "satisfy any (#{matcher_descriptions})",
      fn: fn given ->
        grouped =
          matchers
          |> Enum.map(& &1.fn.(given))
          |> Enum.group_by(fn
            %Result{succeeded?: true} -> true
            %Result{succeeded?: false} -> false
            %ErrorResult{} -> :error
          end)

        succeeded = Map.get(grouped, true, [])
        errored = Map.get(grouped, :error, [])

        cond do
          errored != [] ->
            error_message = errored |> Enum.map_join(" and ", & &1.error)
            %ErrorResult{error: error_message}

          succeeded != [] ->
            %Result{succeeded?: true}

          true ->
            %Result{succeeded?: false}
        end
      end
    }
  end

  @doc """
  Convenient shorthand for `satisfy_any([first, second])`
  """
  @spec satisfy_either(Matchers.t(), Matchers.t()) :: Matchers.t()
  def satisfy_either(%CustomMatcher{} = first, %CustomMatcher{} = second) do
    satisfy_any([first, second])
  end
end

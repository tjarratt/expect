defmodule Expect do
  # @related [test](test/expect_test.exs)

  alias Expect.ProgrammerError
  alias Expect.Matchers.CustomMatcher
  alias Expect.Matchers.ErrorResult
  alias Expect.Matchers.Result

  @moduledoc """
    `Expect` allows you to write simple, clear assertions in your unit tests.

    While initially this may appear to be a simple case of style, over time
    you will find that these assertions read better, simplify your tests,
    and allow you to write tests that more clearly reveal their intent.

    Instead of writing the following...

    `assert name == "Douglas Adams"`

    you can write...

    `expect(name, to: equal("Douglas Adams"))`

    See the documentation on `Expect.Matchers` for more examples of matchers to use.
  """

  @doc """
    Take a given value and prepare it to be matched against one or more matchers.

    Example:

    ```
    iex> expect(42, to: equal(42))
    :ok

    # raises an error
    iex> expect(42, to: equal("the answer to life, the universe, and everything"))
    ** (Expect.AssertionError) Expected 42 to equal "the answer to life, the universe, and everything"
    ```
  """

  defmacro __using__(_options) do
    quote do
      import Expect
      import Expect.Matchers
      import Expect.Matchers.Composition
      import Expect.Matchers.Temporal
    end
  end

  defmacro expect(given, args \\ [])

  defmacro expect(_given, args) when length(args) > 1 do
    quote location: :keep do
      raise ProgrammerError,
        message: """
        expect/2 should only be called with one arg, but you provided #{length(unquote(args))} :: #{inspect(Keyword.keys(unquote(args)))}

        To fix this : call expect with either to: or to_not

        eg: expect(some_list, to: have(length(3))
        or: expect("success", to_not: regex(~r[whoopsie]))
        """
    end
  end

  defmacro expect(_given, args) when args == [] do
    quote location: :keep do
      raise ProgrammerError,
        message: """
          expect/2 should only be called with one arg, but you provided none.

           To fix this : call expect with either to: or to_not

          eg: expect(some_list, to: have(length(3))
          or: expect("success", to_not: regex(~r[whoopsie]))
        """
    end
  end

  @known_propositions [:to, :to_not]

  defmacro expect(_given, [{key, _value}]) when key not in @known_propositions do
    quote location: :keep do
      raise ProgrammerError,
        message: """
        expect/2 should only be called with :to or :to_not, but you provided :#{unquote(key)}
        """
    end
  end

  # # # pattern matching support

  # pattern match is tricky to implement
  # ideally this would be implemented as its own matcher
  # but it's important that both the given and actual are unquoted
  # here at the same time, otherwise we lose information
  #
  # which means we can't call a matcher's function because by then the value from
  # expect that we are matching against would be bound to a variable
  #
  # as far as I can tell, this is the only way we could implement such a matcher
  # but I'd love to explore other ways of doing this (so long as it preserves the API)
  defmacro expect(given, to: {:pattern_match, _where, [actual]}) do
    given_as_string = Macro.to_string(given)
    given_no_bindings = ignoring_bindings(given)

    quote generated: true, location: :keep do
      try do
        unquote(given_no_bindings) = unquote(actual)
      rescue
        MatchError ->
          # credo:disable-for-next-line Credo.Check.Warning.RaiseInsideRescue
          raise Expect.AssertionError,
            message:
              "Expected #{unquote(given_as_string)} to match pattern #{unquote(actual) |> inspect()}, but it did not."
      end

      # perform the pattern match ONE MORE TIME
      # this allows for the variables bound given to be used later in the test
      # which we cannot do otherwise, because of the try/do/rescue block
      unquote(given) = unquote(actual)
    end
  end

  defmacro expect(given, to_not: {:pattern_match, _where, [actual]}) do
    given_as_string = Macro.to_string(given)

    quote generated: true, location: :keep do
      try do
        unquote(given) = unquote(actual)

        raise Expect.AssertionError,
          message:
            "Expected #{unquote(given_as_string)} to not match pattern #{unquote(actual) |> inspect()}, but it did."
      rescue
        MatchError ->
          :ok
      end
    end
  end

  # # # positive, negative matches

  defmacro expect(given, to: matcher_args) do
    quote generated: true, location: :keep do
      %CustomMatcher{name: matcher_name, fn: matcher} = unquote(matcher_args)

      result = matcher.(unquote(given))

      (fn
         %ErrorResult{error: error_message} ->
           raise Expect.AssertionError,
             message:
               "Expected #{unquote(given) |> inspect()} to #{matcher_name}, but #{error_message}"

         %Result{succeeded?: true} ->
           :ok

         %Result{succeeded?: false} ->
           raise_error(unquote(given) |> inspect(), "to", matcher_name)

         otherwise ->
           raise ProgrammerError,
             message: """
             Matcher '#{matcher_name}' returned an unexpected value : '#{inspect(otherwise)}'

             Matchers should always return either Expect.Matchers.Result or Expect.Matchers.ErrorResult
             """
       end).(result)
    end
  end

  defmacro expect(given, to_not: matcher_args) do
    quote generated: true, location: :keep do
      %CustomMatcher{name: matcher_name, fn: matcher} = unquote(matcher_args)

      result = matcher.(unquote(given))

      (fn
         %ErrorResult{error: error_message} ->
           raise Expect.AssertionError,
             message:
               "Expected #{unquote(given) |> inspect()} to not #{matcher_name}, but #{error_message}"

         %Result{succeeded?: false} ->
           :ok

         %Result{succeeded?: true} ->
           raise_error(unquote(given) |> inspect, "to not", matcher_name)

         otherwise ->
           raise ProgrammerError,
             message: """
             Matcher '#{matcher_name}' returned an unexpected value : '#{inspect(otherwise)}'

             Matchers should always return either Expect.Matchers.Result or Expect.Matchers.ErrorResult
             """
       end).(result)
    end
  end

  # # # Internal - intended to be private but left public so macros can refer to them

  @doc false
  def raise_error(given, proposition, matcher_property) do
    raise Expect.AssertionError,
      message: "Expected #{given} #{proposition} #{matcher_property}"
  end

  @doc false
  defp is_binding(atom) when is_atom(atom) do
    (binary_part(Atom.to_string(atom), 0, 1) >= "a" and
       binary_part(Atom.to_string(atom), 0, 1) <= "z") or
      (binary_part(Atom.to_string(atom), 0, 1) >= "A" and
         binary_part(Atom.to_string(atom), 0, 1) <= "Z")
  end

  @doc false
  defp underscore_variables(ast = {key, {name, attrs, last}}) when is_atom(name) do
    if is_binding(name) do
      {key, {:_, attrs, last}}
    else
      ast
    end
  end

  defp underscore_variables({name, attrs, last} = ast) do
    if is_binding(name) do
      {:_, attrs, last}
    else
      ast
    end
  end

  defp underscore_variables(otherwise), do: otherwise

  @doc false
  defp ignoring_bindings({:%{}, _attrs, kv_pairs} = ast) do
    ast |> put_elem(2, Enum.map(kv_pairs, &underscore_variables/1))
  end

  defp ignoring_bindings([{:|, attrs, children}]) do
    [
      {:|, attrs, Enum.map(children, &underscore_variables/1)}
    ]
  end

  defp ignoring_bindings(list) when is_list(list) do
    Enum.map(list, &underscore_variables/1)
  end

  defp ignoring_bindings({:{}, attrs, children}) do
    {:{}, attrs, Enum.map(children, &underscore_variables/1)}
  end

  defp ignoring_bindings(otherwise), do: otherwise
end

defmodule Expect.ProgrammerError do
  @moduledoc false
  defexception [:message]
end

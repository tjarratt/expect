defmodule Expect.Matchers.CompositionTest do
  # @related [subject](lib/expect/matchers/composition.ex)
  use ExUnit.Case, async: true
  use Expect

  doctest Expect.Matchers.Composition

  alias Expect.AssertionError

  describe "composing matchers with AND" do
    test "satisfy_all/1 matches when all matchers succeed" do
      expect(1,
        to:
          satisfy_all([
            be_greater_than(0),
            be_less_than(2)
          ])
      )
    end

    test "satisfy_all/1 reports no match when all provided matchers fail" do
      expect(1,
        to_not:
          satisfy_all([
            be_greater_than(1),
            be_less_than(2)
          ])
      )

      expect(1,
        to_not:
          satisfy_all([
            be_greater_than(0),
            be_less_than(1)
          ])
      )

      assert_raise AssertionError,
                   "Expected 1 to satisfy all (be greater than 2, be greater than 3)",
                   fn ->
                     expect(1, to: satisfy_all([be_greater_than(2), be_greater_than(3)]))
                   end
    end

    test "satisfy_all/1 works with matchers that return ErrorResult" do
      assert_raise AssertionError,
                   ~r"it is neither a list nor a string and it's not a list, map, or tuple.",
                   fn ->
                     expect(1, to: satisfy_all([equal(1), have_length(42), be_empty()]))
                   end
    end

    test "satisfy_both/2 is a convenient wrapper around satisfy_all" do
      expect(5, to: satisfy_both(be_greater_than(0), be_greater_than(4)))
      expect(5, to_not: satisfy_both(be_greater_than(6), be_greater_than(4)))
    end
  end

  describe "composing matchers with OR" do
    test "satisfy_any/1 matches when ANY matcher succeeds" do
      expect(1,
        to:
          satisfy_any([
            be_greater_than(0),
            be_greater_than(1000)
          ])
      )
    end

    test "satisfy_any/1 reports no match when all provided matchers fail" do
      expect(1,
        to_not:
          satisfy_any([
            be_greater_than(2),
            be_greater_than(3)
          ])
      )

      assert_raise AssertionError,
                   "Expected 1 to satisfy any (be greater than 2, be greater than 3)",
                   fn ->
                     expect(1, to: satisfy_any([be_greater_than(2), be_greater_than(3)]))
                   end
    end

    test "satisfy_any/1 works with matchers that return ErrorResult" do
      assert_raise AssertionError,
                   ~r"it is neither a list nor a string and it's not a list, map, or tuple.",
                   fn ->
                     expect(1, to: satisfy_any([equal(1), have_length(42), be_empty()]))
                   end
    end

    test "satisfy_either/2 is a convenient wrapper around satisfy_any" do
      expect(5, to: satisfy_either(be_greater_than(6), be_greater_than(4)))
      expect(5, to_not: satisfy_either(be_greater_than(6), be_greater_than(7)))
    end
  end
end

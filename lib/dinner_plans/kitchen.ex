defmodule DinnerPlans.Kitchen do
  @moduledoc """
  Bring! lists, ingredients, meals and the week's plan, each owned by a
  household (the tenant). Its column is still named `account_id`.
  """

  # shortcut: the tenant column kept its old name to avoid a rename migration on every table;
  # rename to household_id if it confuses.
  use Ash.Domain, otp_app: :dinner_plans, extensions: [AshPhoenix]

  resources do
    resource DinnerPlans.Kitchen.BringList do
      define :list_bring_lists, action: :read
      define :get_bring_list, action: :read, get_by: [:uuid]
      define :default_bring_list, action: :default, not_found_error?: false
      define :make_default_list, action: :make_default
      define :sync_bring, action: :sync
    end

    resource DinnerPlans.Kitchen.Ingredient do
      define :list_ingredients, action: :read
      define :get_ingredient, action: :read, get_by: [:id]
      define :find_ingredient_by_name, action: :by_name, args: [:name], not_found_error?: false
      define :create_custom_ingredient, action: :create_custom, args: [:custom_name]
      define :ingredient_named, action: :named, args: [:name]
      define :ingredient_vocabulary, action: :vocabulary
      define :fold_customs_into_catalog, action: :fold_customs_into_catalog
      define :set_ingredient_store, action: :set_store, args: [:store_list_id]
      define :list_always_add, action: :always_add
      define :set_always_add, action: :set_always_add, args: [:always_add]
      define :mark_always_add, action: :mark_always_add, args: [:name]
      define :list_leave_off, action: :leave_off
      define :set_leave_off, action: :set_leave_off, args: [:leave_off]
      define :mark_leave_off, action: :mark_leave_off, args: [:name]
      define :customize_ingredient, action: :customize, args: [:icon_key, :section_key]
    end

    resource DinnerPlans.Kitchen.Meal do
      define :list_meals, action: :read
      define :search_meals, action: :search, args: [:query]
      define :get_meal, action: :read, get_by: [:id]
      define :create_meal, action: :create
      define :update_meal, action: :update
      define :destroy_meal, action: :destroy
    end

    resource DinnerPlans.Kitchen.MealIngredient do
      define :suggest_ingredients, action: :draft, args: [:title]
      define :tidy_ingredients, action: :draft, args: [:text]
    end

    resource DinnerPlans.Kitchen.PlannedDay do
      define :list_week, action: :week, args: [:monday]
      define :plan_day, action: :plan, args: [:date, :meal_id]
      define :unplan, action: :destroy
      define :list_dinners, action: :dinners, args: [:from, :to]

      define :shopping_list, action: :shopping_list, args: [:monday]
      define :send_to_bring, action: :send_to_bring, args: [:monday]
    end

    resource DinnerPlans.Kitchen.SentWeek do
      define :record_sent_week, action: :record, args: [:monday, :item_count, :items, :sent_ids]
      define :forget_sent_weeks, action: :destroy, require_reference?: false
      define :get_sent_week, action: :read, get_by: [:monday], not_found_error?: false
    end

    resource DinnerPlans.Kitchen.WeekReview do
      define :save_week_review, action: :save
      define :get_week_review, action: :read, get_by: [:monday], not_found_error?: false
    end

    resource DinnerPlans.Kitchen.MealFile do
      define :add_meal_file, action: :create, args: [:meal_id, :filename, :data]
      define :get_meal_file, action: :read, get_by: [:id]
      define :destroy_meal_file, action: :destroy
    end
  end

  @doc "Whether Claude is on, to suggest ingredients and estimate nutrition."
  defdelegate claude_enabled?, to: DinnerPlans.Claude, as: :enabled?

  @doc """
  Starts the estimate of a meal whose estimate is `:pending` now, rather than at the
  hourly run. The job checks again before asking Claude, so repeat calls make one call.
  """
  def estimate_nutrition_soon(meal) do
    meal = Ash.load!(meal, :nutrition_state, tenant: meal.account_id, lazy?: true)

    if meal.nutrition_state == :pending,
      do: AshOban.run_trigger(meal, :estimate_nutrition, tenant: meal.account_id)

    :ok
  end

  @doc """
  Subscribes the caller to every change in the account's household's kitchen,
  arriving as `%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}`.
  """
  def subscribe(account),
    do: Phoenix.PubSub.subscribe(DinnerPlans.PubSub, "kitchen:#{account.household_id}")
end

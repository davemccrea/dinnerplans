defmodule Easymeals.Kitchen do
  @moduledoc "Bring! lists, ingredients, meals and the week's plan."
  use Ash.Domain, otp_app: :easymeals

  resources do
    resource Easymeals.Kitchen.BringList do
      define :list_bring_lists, action: :read
      define :make_default_list, action: :make_default
      define :sync_bring, action: :sync
    end

    resource Easymeals.Kitchen.Ingredient do
      define :list_ingredients, action: :read
      define :get_ingredient, action: :read, get_by: [:id]
      define :set_ingredient_store, action: :set_store, args: [:store_list_id]
    end

    resource Easymeals.Kitchen.Meal do
      define :list_meals, action: :read
      define :get_meal, action: :read, get_by: [:id]
      define :create_meal, action: :create
      define :update_meal, action: :update
      define :destroy_meal, action: :destroy
    end

    resource Easymeals.Kitchen.MealIngredient

    resource Easymeals.Kitchen.PlannedDay do
      define :list_week, action: :week, args: [:monday]
      define :plan_day, action: :plan, args: [:date, :meal_id]
    end

    resource Easymeals.Kitchen.MealFile do
      define :add_meal_file, action: :create
      define :get_meal_file, action: :read, get_by: [:id]
      define :destroy_meal_file, action: :destroy
    end
  end
end

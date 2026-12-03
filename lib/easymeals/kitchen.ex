defmodule Easymeals.Kitchen do
  @moduledoc "Bring! lists, ingredients, meals and the week's plan."
  use Ash.Domain, otp_app: :easymeals

  resources do
    resource Easymeals.Kitchen.BringList do
      define :list_bring_lists, action: :read
      define :make_default_list, action: :make_default
      define :sync_bring, action: :sync
    end

    resource Easymeals.Kitchen.Ingredient
  end
end

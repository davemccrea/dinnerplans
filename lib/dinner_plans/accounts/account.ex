defmodule DinnerPlans.Accounts.Account do
  @moduledoc """
  One Bring! account, a member of one household. The account is the scope
  passed to every Kitchen call: it's the actor, and its household the tenant.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Accounts,
    data_layer: AshPostgres.DataLayer

  # daisyUI's themes, in the order its docs list them.
  @themes ~w(light dark cupcake bumblebee emerald corporate synthwave retro cyberpunk valentine
             halloween garden forest aqua lofi pastel fantasy wireframe black luxury dracula cmyk
             autumn business acid lemonade night winter dim nord sunset abyss silk caramellatte
             coffee)

  # The picker's zones, from the tz package's IANA data, read when this compiles: zone1970.tab's,
  # plus the per-country names merged into them (Europe/Stockholm into Europe/Berlin, say).
  @tzdata Mix.Project.deps_paths()[:tz]
          |> Path.join("priv/tzdata*")
          |> Path.wildcard()
          |> List.last()
  @external_resource Path.join(@tzdata, "zone1970.tab")
  @external_resource Path.join(@tzdata, "backward")
  @time_zones ["Etc/UTC"] ++
                Enum.sort(
                  for(
                    "" <> line <- File.stream!(Path.join(@tzdata, "zone1970.tab")),
                    not String.starts_with?(line, "#"),
                    do: line |> String.split("\t") |> Enum.at(2) |> String.trim()
                  ) ++
                    (Path.join(@tzdata, "backward")
                     |> File.stream!()
                     |> Stream.drop_while(&(not String.starts_with?(&1, "# Pre-2013 practice")))
                     |> Stream.take_while(&(not String.starts_with?(&1, "# Non-zone.tab")))
                     |> Enum.flat_map(fn
                       "Link" <> rest -> [rest |> String.split() |> Enum.at(1)]
                       _ -> []
                     end))
                )

  def themes, do: @themes
  def time_zones, do: @time_zones

  postgres do
    table "accounts"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read]

    read :signed_in do
      description "Accounts whose Bring! refresh token still works, as far as we know."
      filter expr(not is_nil(refresh_token))
    end

    create :upsert do
      # The locale only seeds a new account; a returning one keeps its choice.
      accept [:bring_uuid, :email, :name, :photo, :refresh_token, :locale, :household_id]
      upsert? true
      upsert_identity :unique_bring_uuid

      upsert_fields [
        :email,
        :name,
        :photo,
        :photo_hash,
        :refresh_token,
        :household_id,
        :updated_at
      ]

      change &hash_photo/2
    end

    read :by_bring_uuid do
      argument :bring_uuid, :string, allow_nil?: false
      get? true
      filter expr(bring_uuid == ^arg(:bring_uuid))
    end

    read :signed_in_members do
      description "The household's accounts that are still signed in to Bring!."
      argument :household_id, :uuid, allow_nil?: false
      filter expr(household_id == ^arg(:household_id) and not is_nil(refresh_token))
      prepare build(sort: [inserted_at: :asc])
    end

    read :by_calendar_token do
      description "The household's first member: the calendar feed reads as them."
      argument :token, :uuid, allow_nil?: false
      get? true
      filter expr(household.calendar_token == ^arg(:token))
      prepare build(sort: [inserted_at: :asc], limit: 1)
    end

    update :set_locale do
      accept [:locale]
    end

    update :set_theme do
      accept [:theme]
    end

    update :set_time_zone do
      accept [:time_zone]
      validate one_of(:time_zone, @time_zones)
    end

    update :set_profile do
      description "Keeps the name and photo in step with Bring!; the locale stays the account's own choice."
      accept [:name]
      # An argument, not accepted: photo isn't loaded, so Ash would skip setting it to nil.
      argument :photo, :binary
      require_atomic? false
      change &hash_photo/2
    end

    read :photo do
      description "An account's photo, to a member of its household."
      argument :id, :uuid, allow_nil?: false
      argument :household_id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id) and household_id == ^arg(:household_id))
      prepare build(select: [:photo])
    end

    update :expire do
      description "Forgets the refresh token after Bring! rejects it, which signs the account out."
      accept []
      # Atomic, so it's written even when an unreadable token already loaded as nil.
      change atomic_update(:refresh_token, expr(nil))
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :bring_uuid, :string, allow_nil?: false
    attribute :email, :string, allow_nil?: false, public?: true

    attribute :name, :string,
      public?: true,
      description: "The name on the Bring! account, as of the last sign-in or sync."

    attribute :photo, :binary,
      select_by_default?: false,
      description:
        "The Bring! profile photo, as of the last sign-in or sync; nil without one. Kept here so pages don't fetch it from Bring!."

    attribute :photo_hash, :string,
      public?: true,
      description:
        "Changes with the photo, so its URL can be cached for good (`DinnerPlansWeb.AccountPhotoController`)."

    attribute :refresh_token, DinnerPlans.Accounts.EncryptedString, sensitive?: true

    attribute :locale, :string do
      description "The app's language and the Bring! catalog's: en-GB or sv-SE."
      allow_nil? false
      default "en-GB"
      public? true
      constraints match: ~r/\A(en-GB|sv-SE)\z/
    end

    attribute :theme, :string do
      description "The daisyUI theme picked in Settings; nil until one is, or once System is picked again, which follows the phone's light or dark setting."
      public? true
      constraints match: ~r/\A(#{Enum.join(@themes, "|")})\z/
    end

    attribute :time_zone, :string do
      description "The IANA time zone that decides which day is today."
      allow_nil? false
      default "Europe/Helsinki"
      public? true
    end

    timestamps()
  end

  relationships do
    belongs_to :household, DinnerPlans.Accounts.Household,
      allow_nil?: false,
      attribute_writable?: true,
      public?: true
  end

  identities do
    identity :unique_bring_uuid, [:bring_uuid]
  end

  defp hash_photo(changeset, _context) do
    photo =
      with :error <- Ash.Changeset.fetch_argument(changeset, :photo),
           do: Ash.Changeset.fetch_change(changeset, :photo)

    case photo do
      {:ok, photo} ->
        hash = photo && Base.url_encode64(:crypto.hash(:sha256, photo), padding: false)

        changeset
        |> Ash.Changeset.force_change_attribute(:photo, photo)
        |> Ash.Changeset.force_change_attribute(:photo_hash, hash)

      :error ->
        changeset
    end
  end

  defimpl Ash.Scope.ToOpts do
    def get_actor(account), do: {:ok, account}
    def get_tenant(account), do: {:ok, account.household_id}
    def get_context(_), do: :error
    def get_tracer(_), do: :error
    def get_authorize?(_), do: :error
  end
end

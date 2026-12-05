# Glossary

Terms the code and its modules are named after.

- **Household**: the tenant; its members share meals, the week and list rules. The column is still `account_id`.
- **Catalog item**: one of Bring!'s ingredients, with a German `key` and a name per language.
- **Custom ingredient**: a typed name not in the catalog; it keeps that name in every language.
- **Look**: a custom ingredient's chosen Bring! icon and category (section).
- **Ingredient vocabulary**: every name the household's ingredients go by, in every language and case; answers "which ingredient does this typed name mean?" (`Kitchen.Vocabulary`).
- **Draft**: ingredient rows proposed for a meal, from its title (Claude suggests) or a pasted recipe list (Claude tidies, or the plain parser splits).
- **Fold**: turning a custom ingredient named like a catalog item into that item, during a sync.
- **List rules**: an ingredient's Always add and Leave off (shown as "Have at home") settings.
- **Shopping list**: a week's ingredients merged per ingredient, grouped by shop, in Bring!'s section order.
- **Sent week**: what a week's list put on Bring!; a later send puts out only what changed since.
- **Changed / sent**: a shopping-list item is *changed* if new or different since the last send (all of it, if never sent), and *sent* if it is on Bring! as it is now.
- **Ticked**: whether an unsent item goes out on the next send: left-off ones only once ticked, the rest unless unticked.
- **Today**: the date in the account's own time zone (`Accounts.today/1`), Europe/Helsinki by default.

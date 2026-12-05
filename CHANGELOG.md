# Changelog

## v0.11.10 (2026-12-05)

**Navigation**
- Tapping a section in the menu now highlights it straight away. If the next page takes more than a moment to load, the current page dims so you can see the tap registered.

## v0.11.9 (2026-12-05)

**Shopping list**
- Ticking an item on the shopping list now takes effect straight away, with no wait for the server.
- When you mark an ingredient as "have at home", the tick shows straight away, and its Bring! dialog closes as soon as you're done with it.

**Meals**
- Selecting or clearing a meal chip now shows the change immediately.

## v0.11.8 (2026-12-05)

**Profiles**
- If you haven't added a profile photo, your avatar now shows two initials from your name, centred in the circle. Before, it showed a single letter that was cut off at the corner.

## v0.11.7 (2026-12-05)

**Meals**
- On a meal's page, Nutrition is now the first section, and its estimate note just says "Estimated by Claude".

**Settings**
- Profile photos no longer disappear and reappear each time you change page. They're kept up to date from Bring! when you sign in and in the overnight sync.

## v0.11.6 (2026-12-05)

**Shopping list**
- The "new" badge now appears only on items your next send would add to Bring!. Items you've left unticked no longer show it.

## v0.11.5 (2026-12-05)

**Appearance**
- DinnerPlans now matches your phone's light or dark setting until you pick a theme yourself.
- Settings has a new System choice that switches back to following your phone, on every device you use.

**Navigation**
- Tap the tab you're already on to scroll back to the top. If you're already at the top, it takes you to that tab's first page.
- Sheets on your phone now have a grab handle, and you can drag one down to close it.

## v0.11.4 (2026-12-05)

**Scrolling**
- Pages now bounce at the top and bottom like a native app, with the header staying pinned in place. Before, they didn't bounce at all.

## v0.11.3 (2026-12-05)

**Shopping list**
- Your grocery review now stays as you left it when you leave the page. What's ticked is saved for each week and shared with your household.

## v0.11.2 (2026-12-05)

**Installed app**
- Opening DinnerPlans from your home screen now feels more like a native app: taps no longer flash a highlight and the page no longer bounces when you scroll past the edge.
- Buttons now visibly react when you press them.
- Brief connection drops are handled quietly in the background instead of interrupting you with a message.
- Long-press the home-screen icon to get shortcuts straight into the app.

## v0.11.1 (2026-12-05)

**Meals**
- Times cooked and last cooked now go by your own date, so they no longer show a day off around midnight.
- The meal picker and ingredient sheets now sit above your phone's keyboard instead of behind it.
- A custom ingredient's name stays visible next to a long category badge.

**Shopping list**
- Have at home now recognises an ingredient typed in either language, not only by the name that's shown.
- An item already sent to Bring! now shows just a tick, without the extra "sent" pill.
- The grocery pills now always match what's on the list, including after you change week or reconnect. A pill dims while your tap is being saved.

**Calendar**
- The calendar feed now goes by your own date.

**Settings**
- You can choose your account's time zone, which decides which day counts as today. It is Europe/Helsinki unless you change it.
- The settings page now lists the planning settings first, with the ones you change most often near the top.
- The time zone picker no longer makes settings scroll sideways on narrow screens.

## v0.11.0 (2026-12-05)

**Meals**
- You can now rename an ingredient right where it sits in a meal's ingredient list, without removing it and adding it again.

## v0.10.0 (2026-12-05)

**Meals**
- Custom ingredients can now have a Bring! category and icon. Click the custom badge on an ingredient row in the meal form and pick one of Bring!'s categories and an item whose icon it should use.
- When Claude tidies pasted ingredients or suggests some, it picks a category and icon for new names too.
- Pasted spices are kept as separate ingredients again instead of being grouped under one "Spices" ingredient. Marking one spice as "Have at home" no longer marks all of them.

**Shopping list**
- Custom items show up on your Bring! list with the category and icon you picked, in the right section.

## v0.9.0 (2026-12-04)

**Meals**
- Sorting is more consistent. When you sort by a field, meals with nothing filled in for it are now placed the same way whatever the field. Sorting by last cooked still works as before.
- Removing a file from a meal works again. It used to fail because the meal's nutrition is updated at the same time.

## v0.8.0 (2026-12-04)

**Meals**
- You can sort meals by any filter in either direction. Pick what to sort by, then use the button to flip the order.
- Each meal in the list now shows the value it's sorted by.
- The meal form no longer shows the serves hint or the nutrition estimate.
- **Sort by category** now sits beside the Ingredients heading on the meal form.

## v0.7.1 (2026-12-04)

**Meals**
- When the meals list is sorted by longest since cooked, each meal now shows the date it was last cooked, like the kcal and protein figures on the other sorts. Other sorts no longer show cooked dates.
- Nutrition estimates now use a meal's recipe PDFs. A PDF on its own is enough for an estimate, even if the meal has no ingredients listed.
- Adding or removing a recipe PDF now updates the meal's nutrition estimate.

**Week plan**
- The meal picker has a new View all meals button. It no longer shows when each meal was last cooked.

**General**
- Clicking the app version now opens a page listing what's changed in each release.

## v0.7.0 (2026-12-04)

**Meals**
- Each meal now has a Serves count, leftovers included. Existing meals start with your household's size.
- DinnerPlans uses Claude to estimate each meal's calories, protein, carbs, fat and fiber per serving. The estimate updates when you change the ingredients or Serves, and older meals get one too. It appears as a card on the meal page with a bar showing where the calories come from.
- You can sort the meals list by fewest calories, most protein, or most protein per calorie. Sorting by protein per calorie puts lean, filling meals first.
- A meal's links and files now show at the top of its page.
- You can mark an ingredient as something you already have at home straight from its row in the meal form. "Leave off" is now called "Have at home" (Har hemma) and has a house icon.
- Fixed: ingredient rows can be dragged to reorder them on a new meal again.
- Fixed: the meal page no longer adds a blank line before the notes.

**Week plan**
- The meal picker now lists the meals already picked for that day at the top.

**General**
- Every page has a little more space at the bottom.

## v0.6.0 (2026-12-04)

**Shopping list**
- Each shop's list for the week is now grouped under Bring!'s sections, in the same order Bring! uses.
- Custom items are listed last, under Other.
- Items you've marked to leave off are listed at the end of their section.

**Meals**
- A new Sort by category button on the meal form puts a meal's items in Bring!'s section order.

**App**
- The DinnerPlans app icon is now charcoal, so it suits every theme. Apps already installed on your home screen will switch to the new icon too.

## v0.5.0 (2026-12-04)

**Week plan**
- The week's progress bar now fills smoothly as you plan.
- When you open the meal picker, it suggests your five most-cooked meals and skips any already planned this week. Searching still shows every match.

**Shopping list**
- After you send to Bring!, a check pops in next to each item that went. It plays once, right after the send, and doesn't repeat every time the page updates.
- If you leave days or items out of a Bring! send, you can still send them later. Turn them back on and they'll go out with your next send.

## v0.4.2 (2026-12-04)

No user-facing changes in this release; it only tidies up styling behind the scenes.

## v0.4.1 (2026-12-04)

**Look and feel**
- Pages now sit on a slightly darker background with lists and cards on lighter panels, so content stands out.
- Plain buttons and the tab track have more contrast, so they no longer blend into the page.
- The header and tab bar are now solid and match the status bar when the app is installed on your home screen, including when you scroll past the top or bottom.
- On iOS, the header and tab bar stay solid and no longer fade while you move between pages.

**List rules**
- Regulars is now called List rules, and its two lists are now Always add and Leave off. The names now say what each list does to the week's shopping list. Swedish translations are updated too.

**Meals**
- The meal picker no longer shows a "Now:" line.
- A meal cooked today no longer shows "Today" as its last-cooked date.

**Shopping list**
- If your saved Bring! sign-in stops working, DinnerPlans now signs you out of Bring! so you can sign in again. Before, sending to your list would fail.

## v0.4.0 (2026-12-04)

**Meals**
- When you paste an ingredient list, spices now go into a single Spices row, with each spice's name in the details.
- Pasted ingredients that come with a note, not a quantity, now keep that note in the details.

**Look and feel**
- A noodle emoji now appears beside DinnerPlans in the header.

## v0.3.0 (2026-12-04)

No user-facing changes in this release.

## v0.2.0 (2026-12-04)

**Meals**
- Build a meal's ingredients as a list: search either language, paste a whole recipe list, or let Claude suggest ingredients from the meal's title.
- Claude can also tidy a pasted list. It suggests amounts for your household size and leaves them off ingredients you probably already have at home.
- Group ingredients under headings such as "Sauce", reorder them by dragging, list the same ingredient more than once, and add notes to a meal.
- Ingredients that aren't in Bring!'s catalog are marked as custom. If a custom ingredient matches a catalog item by name, it becomes that item on the next sync.
- Search and page through your meals, or sort them by times cooked, time since last cooked or number of ingredients. Each meal shows when it was last cooked, and meals with no ingredients are flagged.

**Week plan**
- Plan several meals on one day, such as tikka masala and naan. Each one is listed on its own line.
- Mark a day as "No cooking" for eating out, leftovers or something from the freezer.
- The meal picker opens as a sheet and can find meals by ingredient.
- Subscribe to the dinner plan from your calendar app with a private link in Settings.

**Shopping list**
- The week's meals and your regulars go into one list per shop and are sent to Bring! in a single step. After that, only new or changed items are sent.
- Items already on Bring! are marked as sent. Unticked items fade out instead of being struck through.
- Staples are now called Regulars, split into "Every week" and "Usually at home". Items usually at home stay unticked at the end of their shop.
- Spoonful amounts are left off the Bring! list.

**Household & Settings**
- Share one household's planning between several Bring! accounts using an invite link. Changes show up live on every open page.
- Choose English or Swedish for the app and for ingredient names, and set your household size.
- Pick any theme. Your choice is saved to your account and follows you across devices.
- Bring! names and profile photos stay up to date. The app's version is shown at the bottom of Settings.

**App**
- Install DinnerPlans to your phone's home screen. Phones get a one-time suggestion to install it.
- On phones there's a bottom tab bar, pages slide like a native app, and buttons are larger and easier to tap.
- Notifications slide in from the corner, confirmations disappear on their own, and slow buttons show a spinner.


# Wardrobe Forever

Wardrobe Forever is an addon for World of Warcraft: Forever, interface **16001**. It works with Blizzard’s Equipment Manager and adds personal bank transfers, automatic equipment rules, and a quick equipment bar. Settings are saved per character.

The interface follows your WoW client language. It supports English, French, German, Spanish, Brazilian Portuguese, Russian, Korean, and Traditional Chinese. Other languages use English.

## Installation

On GitHub, choose **Code → Download ZIP**. Extract the archive and copy its `WardrobeForever` folder into `_forever_/Interface/AddOns/`. Restart WoW and enable **Wardrobe Forever** in the addon list.

The guide opens the first time the addon runs on each character. You can reopen it from **Options → Open the quick-start guide**.

## Getting started

1. Launch WoW Forever and make sure **Wardrobe Forever** is enabled in the addon list.
2. Type `/wf` and choose **Sets → New**. Name your set **Combat** and select the equipped pieces you want to save. Create a second set named **Diving** with just the equipment you want to swap underwater. You can also manage these sets in Blizzard’s Equipment Manager.
3. In **Rules**, assign **Combat** to your primary specialization and add an **Underwater** rule for **Diving**. You can reopen the addon from its icon in the top row of the character window or by typing `/wf`.
4. Go underwater out of combat, then resurface. **Diving** should equip underwater and **Combat** should return when you resurface. When multiple rules match, the first enabled rule in the list wins.
5. Open your personal bank and click the **Wardrobe Forever** icon above the bank tabs. Select a set and choose **Deposit** or **Withdraw**. The panel shows progress, results, and why an action is unavailable. Deposits move items from your bags by default. **Options → Bank** lets you include equipped items, which require confirmation before they are unequipped. If multiple sets share the same item, all of them reflect its new location.

## Equipment sets

In **Sets**, click a name on the left to view its details. Hover over a piece to read its tooltip or select **Equip** to wear the selected set. You can still inspect cached bank items after closing the bank. If the exact item link is unavailable, the set shows **Base item** when generic item data is available.

To create a partial set, select **New**, name it, and select only the pieces you want to save. Equipping the set leaves the other slots as they are. Partial sets work in rules and in Blizzard’s Equipment Manager.

## Automatic rules

| Condition | Value |
|---|---|
| Underwater, Swimming, Mounted, Battleground / Arena | No value needed |
| Zone | Displayed zone or subzone name, or map ID |
| Instance | Leave blank for any instance, or enter its name, ID, `dungeon`, `raid`, or `battleground` |
| Stance or form | Leave blank for any active form, or enter `0` for no form, a form index, or a spell ID |
| Active aura | Displayed name or spell ID |

Select **Search** when editing a zone, stance, or aura rule. Type the first letters to preview a name completion, and press **Tab** to accept the suggested name. Choose a result before saving the rule. Zone results use the client’s maps and current zone or subzone. Stance results come from your character’s forms and stances. Aura results include readable auras on your character, and the search can also resolve an exact spell name or ID. You can still enter values manually. When restricted aura data prevents Wardrobe from selecting an automatic rule, it keeps your current equipment while it waits for the data.

When a rule stops matching, Wardrobe equips the set assigned to the current specialization or restores the previously worn set if it was saved in Blizzard’s Equipment Manager. A manual selection in Wardrobe takes priority until the next rule or specialization change. The **Rules** tab shows which rule matches, whether it has been applied, and what is delaying a swap.

## Quick equipment bar

Enable the bar in **Options → Equipment bar** or with `/wf bar`. Click the Wardrobe icon for sets and visible slots. Hold **Shift** and drag the icon to move the bar.

The guide’s bar preview shows your equipped items in the default slots.

- Each slot displays the equipped item’s icon. Hover over it to see the native WoW tooltip.
- Left-click a slot to use its equipped item when WoW allows it.
- Right-click a slot to configure it or equip a compatible replacement from your bags. The menu indicates when combat prevents replacements.
- **Trinket 1** and **Trinket 2** each have an optional rotation. In **Trinket rotation**, add usable trinkets in priority order. Starting 30 seconds after detecting use of the equipped trinket, Wardrobe can replace it out of combat with the first ready trinket on the list that is in your bags. The rotation menu also includes an animated demonstration.

![Wardrobe Forever equipment bar with buttons for sets, trinkets, and weapons](EquipmentBar.png)

## Item comparisons

Type `/wf`, open **Options**, and enable **Compare items with sets**. Select the sets under **Sets to compare**. The preview on the right reflects your comparison and highlight settings. Hover over a piece of equipment to see corresponding items and stat differences in side tooltips. If space is limited, a counter shows how many comparisons are hidden. Equipped pieces are hidden from set comparisons. Wardrobe remembers your selected sets when comparisons are disabled.

Open your personal bank to let Wardrobe remember set items stored there. After the bank closes, tooltips use the last exact item link Wardrobe saw, including its enchantments, and label it accordingly.

The **Wardrobe Forever** minimap button opens the same panel. Drag it along the edge of the minimap to reposition it for the current character. You can hide it in **Options** and reopen the panel with `/wf`.

## Commands and key bindings

- Use `/wf equip Set Name` in a macro to equip a named set.
- `/wf bank` deposits items from the selected set. `/wf bags` withdraws them.
- `/wf auto off` pauses automatic rules. `/wf auto on` resumes them. `/wf apply` reevaluates them immediately.
- `/wf status` shows the version and current status.
- Configure **Wardrobe Forever** key bindings in WoW’s key binding settings.

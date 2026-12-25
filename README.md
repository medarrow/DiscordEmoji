# Discord Emoji

Shows Discord emoji and server emotes in the chat of a 1.12 (Turtle WoW) client, animated ones included.

<img src="docs/chat.png" width="506" alt="Guild chat with emoji in the messages, reactions with counts, and the reaction bar on one line">

- Type `:owo:` in any channel. Everyone with the addon and the same pack sees the picture; everyone else sees `:owo:`.
- Typing `:he` lists matching names. Tab or a click finishes the name.
- `/emoji`, or the face in the chat box, opens a window to pick from.
- Hover a message to react to it, as on Discord. Click a reaction to add yours or take it back. You can also right-click a player's name in chat and choose React.
- Hover an emoji in chat to see it larger, with its name and which pack it is from; click it to use it yourself.
- Works in chat windows, speech bubbles and WIM whisper windows.

## Screenshots

**Picker and settings** (`/emoji`, then the gear)

<img src="docs/picker.png" width="620" alt="The emoji picker with the settings beside it, including a checkbox for each pack">

**Suggestions while typing**

<img src="docs/suggestions.png" width="350" alt="A list of matching emoji under the chat box after typing :hea">

**Hovering an emoji in chat**

<img src="docs/popup.png" width="506" alt="A popup with the emoji, its name and the Discord server it is from">

<sub>Drawn outside the game from the addon's own code, with made-up players. Your chat window will look like your own UI.</sub>

## Requirements

- [ClassicAPI](https://github.com/brues-code/ClassicAPI), which lets the client draw pictures inside text. Without it, emoji stay as plain `:names:`.
- Optional: [VanillaHelpers](https://github.com/isfir/VanillaHelpers). With it the addon uses 1024 pixel textures, otherwise 512.

## Install

1. Download the repository (Code, then Download ZIP) and unpack it into `Interface\AddOns`.
2. Rename the folder to `DiscordEmoji`, without `-main` at the end.
3. Restart the game, or `/reload` if ClassicAPI is already running.

## Commands

| | |
|---|---|
| `/emoji` | open or close the picker; its gear button opens the settings |
| `/emoji size 18` | size in chat, 10 to 32 (new messages only) |
| `/emoji pack OwO` | turn a pack on or off; `/emoji pack` lists them |
| `/emoji animate` | animation on or off |
| `/emoji suggest` | suggestions while typing on or off |
| `/emoji button` | the button in the chat box on or off |
| `/emoji react` | reactions on or off |
| `/emoji lft` | reactions to public messages on or off |
| `/emoji why` | if the reaction bar doesn't appear, says what is under the mouse |
| `/emoji help` | current settings and which textures are in use |

## Reactions

Reactions travel the way the message did:

| Message in | Sent through |
|---|---|
| guild, officer | hidden guild addon message |
| party, raid, battleground | hidden addon message to that group |
| whisper | Turtle's private addon whisper, to that person only |
| say, yell, emotes, world and other channels | a short line in the `LFT` channel, at most one a second |

Only a code for the message and the emoji's name are sent, never the message. The code comes from the sender and the
text, so if someone says exactly the same thing twice, reactions go to the newest one. You see reactions made while
you are online and still have the message; older ones are not stored. People you ignore can't show you reactions.

The addon joins `LFT` if you aren't in it. Players who show that channel in a chat window without this addon see
lines like `DEmoji,+,1a2b3c4d,heart`.

## Packs

`Packs` holds one index and a set of textures for each pack; `Packs.xml` lists them. You can turn
packs on and off in the settings. Emoji from a pack that is off show as plain `:names:`. To remove a pack for good,
delete its line in `Packs.xml` and its files.

If a server emote and an official emoji share a name, the server emote is shown.

## Credits

Official emoji: [Twemoji](https://github.com/discord/twemoji), CC-BY 4.0.

# Ideas for later

Nothing here is decided or built. Each idea says what it needs and what to
decide first. Suggested order, because each one leans on the one before:

| # | Idea | In one line |
|---|---|---|
| 1 | Figma story for version 2 | Show the new design and motion |
| 2 | Website and open source | Let other people use it |
| 3 | Optional account and cloud data | Keep data safe and synced |
| 4 | Group study sessions | Focus together, quietly |

## 1. Figma story for version 2

- Popover: closed, the pill, open; the click behaviour.
- Six themes in light and dark, three glass levels.
- Statistics, History, Settings.
- Numbers are in [`DESIGN.md`](DESIGN.md); the Figma file is linked there.

## 2. Website and open source

A one-page site: what it is, screenshots, a short clip of the popover, a
download and the GitHub link.

Before calling it open source:

- [ ] **Add a licence.** There is none, so others may not legally reuse the
      code. MIT is the simple, common choice.
- [ ] **Check the third-party skill files** in `.agents/`: confirm their licence
      or remove them.
- [ ] **Sign and notarize the download.** This needs the Apple Developer Program
      (US$99 a year). Today's build is signed only for the Mac that built it, so
      macOS would block it on another one.
- [ ] Confirm the illustrations and icon are yours to share.
- [ ] Say clearly that it needs macOS 26 or later.

## 3. Optional account and cloud data

- Signing in is a choice. The app keeps working fully without it.
- Tried before: Supabase sync was built and removed (18 Sep 2026). It brought
  sign-in, a network dependency and conflicts, and free projects pause when
  idle.

| Route | Good for | Cost |
|---|---|---|
| Apple's CloudKit | Your own Macs | Paid developer account; model changes |
| Hosted database (such as Supabase) | Your Macs and groups | You run it, secure it and publish a privacy policy |

**Decide first:** is this for your own devices, or for groups too?

## 4. Group study sessions

The small version:

- Start a room and share a code.
- See who is focusing now, and each person's focus time today.
- A name and a colour or avatar, for a bit of personality.

Left out on purpose, to avoid bloat: chat, feeds, leaderboards, points, and
notifications about other people.

**Needs:** idea 3.

**Decide first:**

- [`STATUS.md`](STATUS.md) lists teams and social features as permanently out of
  scope. Building this changes that rule on purpose.
- What can others see? Suggested: time only, never task names.

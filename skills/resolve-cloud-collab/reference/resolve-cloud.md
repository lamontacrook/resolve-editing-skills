# Blackmagic Cloud and Path Mapping: step by step

Menu names and locations shift between Resolve versions. Use these as a guide, and if the
user's screen differs, ask what they see. Give one step at a time and wait for "done" or a
description before the next.

## Cloud setup

**Everyone: a Blackmagic Cloud ID**
1. Go to cloud.blackmagicdesign.com and create a free account (or use the cloud icon in
   Resolve's Project Manager, which links there).
2. In Resolve's Project Manager, open the **Cloud** section and sign in with that ID.
   You should see your account and, once invited, the shared library.

**Host: the project library** (created in the browser, not in Resolve)
1. Sign in at cloud.blackmagicdesign.com → **Project Server** (or Project Libraries).
2. **Add Project Library.** Choose a server region close to the team and the Resolve version
   everyone uses. The library is billed monthly; the price shows in the cart. Confirm the cost
   with the user before they check out.
3. Back in Resolve's Project Manager → Cloud, the new library appears (use Show/Hide Project
   Libraries if it's collapsed).

**Host: put the project in the library**
- New project: open the cloud library in the Project Manager → **New Project**.
- Existing local project: select it under **Local** → right-click → **Copy Project to…** and choose
  the cloud library. Keep the local original as a backup.

**Host: invite collaborators**
1. Project Manager → Cloud → the library → **Details** (or the library's menu) → **Share**.
2. Enter each collaborator's Blackmagic Cloud email. They get an email and see the library in
   their own Project Manager.

**Collaborator: join**
1. Accept the invite email, then in Resolve's Project Manager → Cloud, sign in.
2. Open the shared library and the project. If it won't open, compare Resolve versions with the host.

**Everyone: multi-user mode**
- With the project open: **File → Multi User Collaboration** (turn it on if it isn't).
  Without it, the first person in has write access and everyone else is read-only.

## Path Mapping

Each person sets this up in their own Resolve, for each cloud project.

**Where**
- With the project open: **File → Project Settings → Path Mapping** (in some versions it's in
  the project settings opened from the Project Manager).
- There's an option for **automatic setup when relinking**. With it on, relinking an offline
  clip creates a mapping for you instead of overwriting the shared path.

**Adding mappings by hand (preferred: predictable)**
Use the newest `_collab/checks/mappings-<ts>.txt` from `check_project`. For each pair:
1. **Add** an entry for the collaborator's path (the first line of the pair) as the project
   media location.
2. Set **your local path** for it (the `->` line), using **Browse** to pick the folder.
3. Repeat for every pair, then close Project Settings.
You should see the clips that were offline come online. If some stay offline, run
`check_project` again: they're probably missing or misplaced.

**Relinking (only with automatic mapping on, or after mappings exist)**
- Media Pool → select offline clips → right-click → **Relink Selected Clips…** → pick the matching
  folder in your project folder.
- Afterwards, ask the collaborator to confirm their media is still online.

**Rules of thumb**
- Map whole project folders, or whole subfolders when a project is split across drives. Never map
  individual files.
- The subfolder layout under each mapping must match on both sides. That's what
  `check_project` verifies.
- Different operating systems are fine (`/Volumes/...` on a Mac and `E:\...` on Windows).

## Collaboration features worth knowing

- **Bin locks:** clicking an unlocked bin takes it; others see who has it. Right-click → **Unlock
  Bins** when done. A bin can stay locked after you close the Media Pool, so a personal empty
  "parking" bin to click when idle helps.
- **Timeline locks:** opening a timeline in Cut/Edit/Fairlight locks it. Close it or right-click →
  Timelines → **Unlock** to release. Color and Fusion use clip-level locks instead.
- **Stuck locks:** only the holder can release. Removing them from the library doesn't. The
  workaround is to duplicate the bin or timeline.
- **Updates from others:** a notification shows changes are available. Review and accept them,
  and use timeline compare to merge a duplicated timeline back.
- **Backups:** export `.drp` files regularly (File → Export Project). Don't count on automatic
  backups for cloud projects.
- **Versions:** after a major Resolve update, the library may need updating and everyone must
  update Resolve.

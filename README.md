# Planner

An iPhone project board and notes app. Projects are split into Personal and Work, take pasted screenshots, and can be handed to Claude and back.

## Get it on your iPhone
1. Open **Actions**, then the newest green **Build IPA** run.
2. Download **Planner-unsigned-ipa** and unzip it.
3. Open `Planner.ipa` in Sideloadly and press Start.

Install new versions over the top. Deleting the app deletes its data, so use Projects > ... > Back up everything first.

## Where things are
- `App/Store.swift`: all data and saving. One `planner.json` plus an `Images` folder in the app's Documents.
- `App/ClaudeExchange.swift`: what gets sent to Claude, and how a reply is read (`TASK (Doing):`, `DONE:`, `NOTE:`, `PROJECT (Work):`).
- `App/*View*.swift`: the screens. `App/Theme.swift`: colours, buttons and icons.
- `App/Demo.swift`: made-up data for the tests, left out of the real build.

When adding a field to a model, make it optional, or older saved files won't open.

This repo is public. Don't commit backups, real project names or signing files.

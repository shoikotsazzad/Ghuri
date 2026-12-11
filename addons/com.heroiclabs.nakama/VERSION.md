# Nakama Godot client

- Source: https://github.com/heroiclabs/nakama-godot
- Version: `master` at commit 6dc7b3951d98cc3807cafb3f1dbc9b44d9b98d21 (21 Sep 2026). The last tagged
  release, v3.4.0 (March 2024), predates the Godot 4.4 update; this commit is checked on Godot 4.7.2.
- Licence: Apache 2.0 (LICENSE in this folder).
- Left out: the C# helpers (`dotnet-utils/`) and the Satori live-ops SDK.
- Changed: the inner class `NakamaRTAPI.Match` is renamed `RTMatch` (in `api/NakamaRTAPI.gd` and
  its three uses in `socket/NakamaSocket.gd`), because the game has a global class `Match` and
  GDScript refuses an inner class that hides a global one. Nothing else is changed. Redo this
  rename when updating the client.

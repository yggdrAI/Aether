pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    // Every player with something in it. The same thing announced twice (a browser and its helper) counts once.
    readonly property var players: {
        const out = [], seen = {};
        for (const p of [...Mpris.players.values].sort((a, b) => b.isPlaying - a.isPlaying)) {
            const key = `${p.trackTitle}|${p.trackArtist}`.toLowerCase();
            if (!p.trackTitle || /playerctld/.test(p.dbusName) || seen[key]) continue;
            seen[key] = true; out.push(p);
        }
        return out.sort((a, b) => a.uniqueId - b.uniqueId || a.dbusName.localeCompare(b.dbusName));
    }
    // The one chosen by hand, until another starts; else the one that plays; if none does, the one that played last,
    // so that "play" goes on with it
    property var chosen: null
    property var last: null
    property var before: []
    readonly property var sounding: Mpris.players.values.filter(p => p.isPlaying)
    onSoundingChanged: {
        if (chosen && sounding.some(p => p !== chosen && !before.includes(p))) chosen = null;
        before = sounding;
    }
    readonly property var running: sounding[0] ?? null
    onRunningChanged: if (running) last = running
    readonly property var player: players.find(p => p === chosen) ?? running ?? Mpris.players.values.find(p => p === last && p.trackTitle) ?? Mpris.players.values.find(p => p.trackTitle) ?? null
    function toggle(): void { if (player?.canTogglePlaying) player.togglePlaying(); }
    function next(): void { if (player?.canGoNext) player.next(); }
    function previous(): void { if (player?.canGoPrevious) player.previous(); }
    // Which app a player is
    function app(p: var): var {
        if (!p) return { name: "", icon: "" };
        const e = DesktopEntries.heuristicLookup(p.desktopEntry || p.identity) ?? DesktopEntries.heuristicLookup(p.identity)
            ?? DesktopEntries.applications.values.find(x => x.name === p.identity), icon = [e?.icon, p.desktopEntry].find(i => i && (i.startsWith("/") || Quickshell.iconPath(i, true)));
        return { name: p.identity || e?.name || "", icon: icon ?? "" };
    }
}

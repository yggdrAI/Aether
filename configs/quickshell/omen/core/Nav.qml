pragma Singleton
import QtQuick
QtObject {
    id: root
    property string page: "overview"
    property string part: ""   // a tab inside the page
    property var focus: null   // something to show there: a process, a service
    readonly property var pages: [["overview", "space_dashboard", "Overview"], ["optimize", "energy_savings_leaf", "Optimize"], ["apps", "apps", "Applications"], ["processes", "lists", "Processes"], ["performance", "monitoring", "Performance"], ["gpu", "developer_board", "GPU Lab"], ["memory", "memory_alt", "Memory"], ["storage", "hard_drive", "Storage"], ["network", "wifi", "Network"], ["battery", "battery_charging_full", "Battery"], ["startup", "rocket_launch", "Startup"], ["services", "settings_applications", "Services"], ["diagnostics", "troubleshoot", "Diagnostics"], ["profiles", "speed", "Profiles"], ["replay", "history", "Telemetry Replay"], ["overlay", "picture_in_picture", "Gaming Overlay"], ["bench", "science", "Benchmark Lab"], ["hologram", "view_in_ar", "Hologram"], ["settings", "settings", "Settings"]]
    // Names from before, and short cuts into a tab
    readonly property var also: ({ processor: ["performance", "cpu"], graphics: ["gpu", ""], thermals: ["performance", "thermals"], automation: ["profiles", "automation"], hardware: ["diagnostics", "hardware"], sensors: ["diagnostics", "sensors"], radeon: ["performance", "amd"] })
    function known(p: string): bool { return !!also[p] || pages.some(x => x[0] === p); }
    function go(p: string, tab: var, what: var): void { const a = also[p]; focus = what ?? null; part = tab ?? a?.[1] ?? ""; page = a?.[0] ?? p; }
    function step(n: int): void { const i = pages.findIndex(p => p[0] === page); go(pages[(i + n + pages.length) % pages.length][0]); }
}

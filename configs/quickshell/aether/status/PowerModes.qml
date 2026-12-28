import QtQuick
import Quickshell.Services.UPower
import qs.popup

Choices {
    options: [[PowerProfile.PowerSaver, "Saver", "leaf"], [PowerProfile.Balanced, "Balanced", "scale"], ...(PowerProfiles.hasPerformanceProfile ? [[PowerProfile.Performance, "Performance", "zap"]] : [])]
    value: PowerProfiles.profile
    onChosen: v => PowerProfiles.profile = v
}

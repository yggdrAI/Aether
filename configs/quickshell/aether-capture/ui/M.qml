import QtQuick
// Small text: readings and notes; digits keep their width
Text { color: O.dim; font { family: O.font; pixelSize: 11; weight: Font.Medium; features: ({ "tnum": 1 }) } elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText }

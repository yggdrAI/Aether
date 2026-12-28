import QtQuick

Text {
    color: Theme.text
    font { family: Theme.font; pixelSize: Theme.textBody; weight: Font.Medium; features: ({ "tnum": 1 }) }
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}

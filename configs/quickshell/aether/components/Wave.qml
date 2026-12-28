import QtQuick

// Lets the parts of a column arrive one a little after the other. They are only moved, never hidden, so everything
// can be used at once. "amount" goes from 1 to 0 while the panel opens; each part further down has further to go.
QtObject {
    id: root
    property real amount: 0
    property Component shift: Component { Translate { property int order: 0; y: root.amount * (6 + 9 * Math.min(8, order)) } }
    function take(column: Item): void { let n = 0; for (const c of column?.children ?? []) if (c.height !== undefined && !c.transform.length) c.transform = [shift.createObject(c, { order: n++ })]; }
}

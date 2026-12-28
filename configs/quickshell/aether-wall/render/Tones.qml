import QtQuick
import qs.engine

// A 32 x 18 picture of the wallpaper as it is shown, taken when it has changed
Item {
    id: root
    property Item picture
    property string monitor
    property real w
    property real h
    function soon(): void { wait.restart(); }
    Timer { id: wait; interval: 120; onTriggered: if (root.picture?.ready && reader.source_ == "" && root.w > 1) root.picture.grabToImage(r => { reader.keep = r; reader.source_ = r.url; reader.loadImage(r.url); reader.requestPaint(); }, Qt.size(96, 54)) }
    Canvas {
        id: reader
        width: 96; height: 54; opacity: 0.004
        renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        property url source_
        property var keep: null
        onImageLoaded: requestPaint()
        onPaint: {
            if (source_ == "" || !isImageLoaded(source_)) return;
            const c = getContext("2d"); c.clearRect(0, 0, 96, 54); c.drawImage(source_, 0, 0, 96, 54);
            const d = c.getImageData(0, 0, 96, 54).data; let px = "", seen = 0;
            c.clearRect(0, 0, 96, 54); unloadImage(source_); source_ = ""; keep = null;
            for (let j = 0; j < 18; j++) for (let i = 0; i < 32; i++) for (let k = 0; k < 3; k++) {
                let s = 0; for (let y = 0; y < 3; y++) for (let x = 0; x < 3; x++) { const o = ((j * 3 + y) * 96 + i * 3 + x) * 4; s += d[o + k] * d[o + 3] / 255; seen += d[o + 3]; }
                px += Math.round(s / 9).toString(16).padStart(2, "0");
            }
            if (seen) Engine.tell(root.monitor, { cols: 32, rows: 18, px });
        }
    }
}

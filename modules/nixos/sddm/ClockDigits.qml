import QtQuick
import QtQuick.Shapes

// Rounded numerals on an 88-unit cap height. No platform-specific clock font.
Row {
    id: clock
    required property string time
    spacing: 6
    height: 88
    Accessible.role: Accessible.StaticText
    Accessible.name: time

    readonly property var outlines: ({
        "0": [65, "M0 34 C0 -11 65 -11 65 34 V54 C65 99 0 99 0 54 Z M16 34 V54 C16 81 49 81 49 54 V34 C49 7 16 7 16 34 Z"],
        "1": [38, "M0 19 Q0 17 2 16 L20 3 Q22 1 25 1 H35 Q38 1 38 4 V84 Q38 87 35 87 H25 Q22 87 22 84 V16 L3 29 Q0 31 0 27 Z"],
        "2": [63, "M3 87 Q0 87 0 84 V76 Q0 72 3 69 L35 39 C54 22 43 13 32 13 Q18 13 16 27 Q16 29 13 29 H3 Q0 29 0 26 C3 -12 62 -7 62 25 Q62 37 48 49 L22 72 V73 H60 Q63 73 63 76 V84 Q63 87 60 87 Z"],
        "3": [65, "M3 25 Q0 25 1 22 C7 -11 63 -6 63 22 Q63 37 48 42 Q65 46 65 63 C65 96 4 97 0 66 Q0 63 3 63 H14 Q16 63 17 65 C21 79 49 78 49 62 Q49 49 29 49 H25 Q22 49 22 46 V39 Q22 36 25 36 H30 C53 36 52 13 32 13 Q20 13 17 23 Q16 25 14 25 Z"],
        "4": [69, "M0 59 Q0 56 2 53 L34 4 Q36 1 39 1 H55 Q58 1 58 4 V57 H66 Q69 57 69 60 V68 Q69 71 66 71 H58 V84 Q58 87 55 87 H45 Q42 87 42 84 V71 H3 Q0 71 0 68 Z M15 57 H43 V13 Z"],
        "5": [64, "M4 1 H57 Q60 1 60 4 V12 Q60 15 57 15 H18 L16 36 C32 21 64 30 64 58 C64 96 6 99 0 66 Q0 63 3 63 H13 Q16 63 17 66 C23 81 48 77 48 58 C48 41 28 35 18 47 Q16 49 13 49 H4 Q1 49 1 46 Z"],
        "6": [66, "M63 22 Q64 25 61 25 H50 Q48 25 47 23 C41 6 15 8 15 43 C28 24 66 31 66 58 C66 98 0 103 0 48 V41 C0 -10 54 -11 63 22 Z M17 58 C17 81 50 81 50 58 C50 36 17 36 17 58 Z"],
        "7": [61, "M3 1 H58 Q61 1 61 4 V13 Q61 16 59 20 L27 84 Q26 87 23 87 H11 Q8 87 9 84 L44 15 H3 Q0 15 0 12 V4 Q0 1 3 1 Z"],
        "8": [66, "M0 64 Q0 47 17 42 C-9 31 1 0 33 0 C65 0 75 31 49 42 Q66 47 66 64 C66 96 0 96 0 64 Z M18 25 C18 41 48 41 48 25 C48 8 18 8 18 25 Z M16 62 C16 80 50 80 50 62 C50 44 16 44 16 62 Z"],
        "9": [66, "M2 66 Q1 63 4 63 H15 Q17 63 18 65 C24 82 51 80 50 47 C37 66 0 60 0 30 C0 -10 66 -14 66 37 V50 C66 98 11 100 2 66 Z M16 30 C16 52 49 52 49 30 C49 8 16 8 16 30 Z"],
        ":": [22, "M2 22 A9 9 0 1 0 20 22 A9 9 0 1 0 2 22 M2 65 A9 9 0 1 0 20 65 A9 9 0 1 0 2 65"]
    })

    Repeater {
        model: clock.time.length
        delegate: Shape {
            required property int index
            readonly property var glyph: clock.outlines[clock.time[index]] || clock.outlines["0"]
            width: glyph[0]
            height: clock.height
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 1
                strokeColor: "#95ffffff"
                fillGradient: LinearGradient {
                    y1: 0; y2: 88
                    GradientStop { position: 0; color: "#d5f7f6ff" }
                    GradientStop { position: 1; color: "#c6fff7fb" }
                }
                PathSvg { path: glyph[1] }
            }
        }
    }
}

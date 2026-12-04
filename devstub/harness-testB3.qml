// Headless harness: instantiate main.qml (stubbed Plasma types) and watch
// the JS grading pipeline run. Detects RangeError recursion + degenerate
// stats without touching a live desktop.
import QtQuick
import QtTest

TestCase {
    id: tc
    name: "calmwallHarness"
    width: 800
    height: 600

    Loader {
        id: l
        source: "mainB3.qml"
    }

    function test_gradingPipeline() {
        const comp = Qt.createComponent("main.qml");
        console.info("component status:", comp.status, "errors:", comp.errorString());
        wait(2000);   // image decode + canvas paint + regrade debounce
        const it = l.item;
        verify(it !== null, "loader status=" + l.status + " err=" + (l.status === Loader.Error ? comp.errorString() : ""));
        if (it) {
            console.info("HARNESS lastStats:", JSON.stringify(it.lastStats));
            console.info("HARNESS appliedParams:", JSON.stringify(it.appliedParams));
        }
        wait(1500);   // keep running — a recursion bug should fire here
        console.info("HARNESS survived");
        if (it) {
            console.info("HARNESS finalStats:", JSON.stringify(it.lastStats));
            console.info("HARNESS finalParams:", JSON.stringify(it.appliedParams));
        }
    }
}

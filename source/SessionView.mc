import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module Shots {
    const NAMES = ["SERVE", "FOREHAND", "BACKHAND"];
    const COLOURS = [0xFFD400, 0x3DDC84, 0x4DA6FF];    // yellow, green, blue
}

class SessionView extends WatchUi.View {    // what you see while playing
    const PAGES = 5;                        // live, serve, forehand, backhand, summary
    var session;
    var page = 0;

    function initialize(s) {
        View.initialize();
        session = s;
    }

    function movePage(by) as Void {    // goes back to the start after the last page
        page = (page + by + PAGES) % PAGES;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {    // draws the screen
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (page == 0) {
            drawLive(dc);
        } else if (page == 4) {
            drawSummary(dc);
        } else {
            drawType(dc, page - 1);
        }
        drawDots(dc);
        if (session.demo) {
            text(dc, 0.055, Graphics.FONT_XTINY, 0xFF6B6B, "DEMO");
        } else if (session.notRecording) {
            text(dc, 0.055, Graphics.FONT_XTINY, 0xFF6B6B, "NOT RECORDING");
        }
    }

    private function text(dc, y, font, colour, s) as Void {    // centred text, y is 0 (top) to 1 (bottom)
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * y, font, s,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function row(dc, y, label, value) as Void {    // label on the left, value on the right
        var w = dc.getWidth();
        var h = dc.getHeight() * y;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.17, h, Graphics.FONT_XTINY, label,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.83, h, Graphics.FONT_TINY, value,
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function speed(ms, clipped) as String {    // ~ means estimate, + means sensor maxed out
        return "~" + Config.toUnits(ms).format("%.0f") + (clipped ? "+" : "");
    }

    private function drawLive(dc) as Void {    // the last shot
        var s = session.stats;
        if (session.sensorError) {
            text(dc, 0.42, Graphics.FONT_SMALL, Graphics.COLOR_RED, "Motion sensor");
            text(dc, 0.55, Graphics.FONT_SMALL, Graphics.COLOR_RED, "not available");
            return;
        }
        if (s.last == null) {    // no shots yet
            text(dc, 0.42, Graphics.FONT_MEDIUM, Graphics.COLOR_WHITE,
                session.gotGyro ? "Ready" : "Waking sensors");
            if (session.gotGyro) {
                text(dc, 0.57, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, "Hit a shot");
            }
            return;
        }
        var t = s.last[:type];
        text(dc, 0.20, Graphics.FONT_SMALL, Shots.COLOURS[t], Shots.NAMES[t]);
        text(dc, 0.43, Graphics.FONT_NUMBER_HOT, Graphics.COLOR_WHITE,
            Config.toUnits(s.last[:ball]).format("%.0f"));
        text(dc, 0.61, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY,
            "est. " + Config.unitName() + (s.last[:clipped] ? " or more" : ""));
        text(dc, 0.72, Graphics.FONT_TINY, Graphics.COLOR_WHITE, "Power " + s.lastPower);
        text(dc, 0.83, Graphics.FONT_XTINY, s.newBest ? 0xFFD400 : Graphics.COLOR_LT_GRAY,
            s.newBest ? "New best!" : s.total + " shots");
    }

    private function drawType(dc, t) as Void {    // stats for one type of shot
        var s = session.stats;
        var any = s.count[t] > 0;
        var steady = s.consistency(t);
        text(dc, 0.14, Graphics.FONT_SMALL, Shots.COLOURS[t], Shots.NAMES[t]);
        row(dc, 0.27, "Shots", s.count[t].toString());
        row(dc, 0.375, "Avg " + Config.unitName(), any ? speed(s.average(t), false) : "--");
        row(dc, 0.48, "Top " + Config.unitName(), any ? speed(s.top[t], s.topClipped[t]) : "--");
        row(dc, 0.585, "Racket", any ? speed(s.averageRacket(t), false) : "--");
        row(dc, 0.69, "Power", any ? s.averagePower(t).toString() : "--");
        row(dc, 0.795, "Consistency", steady == null ? "--" : steady.toString());
    }

    private function drawSummary(dc) as Void {    // the whole session
        var s = session.stats;
        var info = Activity.getActivityInfo();
        var hr = "--";
        var avgHr = "--";
        var time = "0:00";
        if (info != null) {
            if (info.currentHeartRate != null) { hr = info.currentHeartRate.toString(); }
            if (info.averageHeartRate != null) { avgHr = info.averageHeartRate.toString(); }
            if (info.timerTime != null) {
                var sec = info.timerTime / 1000;    // milliseconds to seconds
                time = (sec / 60) + ":" + (sec % 60).format("%02d");
            }
        }
        if (session.demo) {
            var d = session.demoSeconds();
            time = (d / 60) + ":" + (d % 60).format("%02d");
        }
        text(dc, 0.17, Graphics.FONT_SMALL, Graphics.COLOR_WHITE, "SESSION");
        row(dc, 0.30, "Time", time);
        row(dc, 0.41, "Shots", s.total.toString());
        row(dc, 0.52, "Heart rate", hr);
        row(dc, 0.63, "Average HR", avgHr);
        row(dc, 0.74, "Speed trend", trend(s.fatigue()));
    }

    private function trend(change) as String {    // are you slowing down?
        if (change == null) { return "--"; }
        if (change.abs() < 10) { return "Steady"; }    // small changes are normal
        return (change > 0 ? "+" : "") + change + "%";
    }

    private function drawDots(dc) as Void {    // shows which page you're on
        var y = dc.getHeight() * 0.93;
        for (var i = 0; i < PAGES; i++) {
            dc.setColor(i == page ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY,
                Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(dc.getWidth() / 2 + (i - 2) * 14, y, 4);
        }
    }
}

class SessionDelegate extends WatchUi.BehaviorDelegate {    // buttons and swipes
    private var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {    // swipe up
        _view.movePage(1);
        return true;
    }

    function onPreviousPage() as Boolean {    // swipe down
        _view.movePage(-1);
        return true;
    }

    function onSelect() as Boolean {    // ignore screen taps, sweat can set them off
        return false;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {    // the top button pauses
            Menus.openPause(_view.session);
            return true;
        }
        return false;
    }

    function onBack() as Boolean {    // ignore swipe right while playing
        return true;
    }
}

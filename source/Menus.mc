import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

module Menus {
    const SENS = ["Low", "Normal", "High"];
    const BUZZ = ["Off", "New bests", "Every shot"];

    function home() {    // the first menu
        var menu = new WatchUi.Menu2({ :title => "Tennis Swing" });
        menu.addItem(new WatchUi.MenuItem("Start", "Watch on racket hand", :start, null));
        menu.addItem(new WatchUi.MenuItem("Past sessions", null, :last, null));
        menu.addItem(new WatchUi.MenuItem("Settings", null, :settings, null));
        menu.addItem(new WatchUi.MenuItem("Demo", "Made-up shots", :demo, null));
        return menu;
    }

    function openPause(session) as Void {    // pause menu
        session.pause();
        var menu = new WatchUi.Menu2({ :title => "Paused" });
        menu.addItem(new WatchUi.MenuItem("Resume", null, :resume, null));
        if (session.demo) {
            menu.addItem(new WatchUi.MenuItem("End demo", null, :save, null));
        } else {
            menu.addItem(new WatchUi.MenuItem("Save", null, :save, null));
            menu.addItem(new WatchUi.MenuItem("Discard", null, :discard, null));
        }
        WatchUi.pushView(menu, new PauseDelegate(session), WatchUi.SLIDE_UP);
    }

    function openSettings() as Void {
        var menu = new WatchUi.Menu2({ :title => "Settings" });
        menu.addItem(new WatchUi.MenuItem("Playing hand", label(:right), :right, null));
        menu.addItem(new WatchUi.MenuItem("Backhand", label(:twoHand), :twoHand, null));
        menu.addItem(new WatchUi.MenuItem("Height", label(:height), :height, null));
        menu.addItem(new WatchUi.MenuItem("Units", label(:mph), :mph, null));
        menu.addItem(new WatchUi.MenuItem("Sensitivity", label(:sens), :sens, null));
        menu.addItem(new WatchUi.MenuItem("Speed tune", label(:tune), :tune, null));
        menu.addItem(new WatchUi.MenuItem("Buzz", label(:buzz), :buzz, null));
        menu.addItem(new WatchUi.MenuItem("Swap FH and BH", label(:flip), :flip, null));
        menu.addItem(new WatchUi.MenuItem("Save motion data", label(:raw), :raw, null));
        menu.addItem(new WatchUi.MenuItem("Reset best speeds", null, :reset, null));
        WatchUi.pushView(menu, new SettingsDelegate(), WatchUi.SLIDE_LEFT);
    }

    function label(id) as String {    // text under each setting
        if (id == :right) { return Config.rightHanded() ? "Right" : "Left"; }
        if (id == :twoHand) { return Config.twoHanded() ? "Two-handed" : "One-handed"; }
        if (id == :height) { return Config.heightCm() + " cm"; }
        if (id == :mph) { return Config.unitName(); }
        if (id == :sens) { return SENS[Config.sensitivity()]; }
        if (id == :tune) { return Config.speedTune() + "%"; }
        if (id == :buzz) { return BUZZ[Config.buzz()]; }
        if (id == :flip) { return Config.flipped() ? "On" : "Off"; }
        return Config.saveRaw() ? "On" : "Off";
    }
}

class HomeDelegate extends WatchUi.Menu2InputDelegate {    // what happens when you tap the first menu
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :start || id == :demo) {
            var session = new Session(id == :demo);
            getApp().session = session;
            var view = new SessionView(session);
            session.start();
            WatchUi.pushView(view, new SessionDelegate(view), WatchUi.SLIDE_LEFT);
        } else if (id == :last) {
            var view = new HistoryView();
            WatchUi.pushView(view, new HistoryDelegate(view), WatchUi.SLIDE_LEFT);
        } else {
            Menus.openSettings();
        }
    }
}

class PauseDelegate extends WatchUi.Menu2InputDelegate {
    private var _session;
    private var _sure = false;    // have they tapped discard once already?

    function initialize(session) {
        Menu2InputDelegate.initialize();
        _session = session;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :resume) {
            onBack();
            return;
        }
        if (id == :save) {
            _session.save();
            if (_session.saveFailed) {
                WatchUi.showToast("Activity not saved", null);
            }
        } else if (!_sure) {    // ask again before deleting
            _sure = true;
            item.setSubLabel("Tap again to delete");
            WatchUi.requestUpdate();
            return;
        } else {
            _session.discard();
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);    // close this menu
        WatchUi.popView(WatchUi.SLIDE_RIGHT);        // close the session
    }

    function onBack() as Void {    // back = resume
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        _session.start();
    }
}

class SettingsDelegate extends WatchUi.Menu2InputDelegate {    // tap a setting to change it
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :reset) {
            Application.Storage.deleteValue("record");
            item.setSubLabel("Done");
            WatchUi.requestUpdate();
            return;
        }
        if (id == :right) {
            Config.set("right", !Config.rightHanded());
        } else if (id == :twoHand) {
            Config.set("twoHand", !Config.twoHanded());
        } else if (id == :height) {
            var h = Config.heightCm() + 2;              // 2 cm at a time
            Config.set("height", h > 210 ? 140 : h);    // back to 140 after 210
        } else if (id == :mph) {
            Config.set("mph", !Config.mph());
        } else if (id == :sens) {
            Config.set("sens", (Config.sensitivity() + 1) % 3);
        } else if (id == :tune) {
            var t = Config.speedTune() + 5;    // 5% at a time
            Config.set("tune", t > 150 ? 50 : t);
        } else if (id == :buzz) {
            Config.set("buzz", (Config.buzz() + 1) % 3);
        } else if (id == :flip) {
            Config.set("flip", !Config.flipped());
        } else if (id == :raw) {
            Config.set("raw", !Config.saveRaw());
        }
        item.setSubLabel(Menus.label(id));
        WatchUi.requestUpdate();
    }
}

class HistoryDelegate extends WatchUi.BehaviorDelegate {    // swipe through old sessions
    private var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.move(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.move(-1);
        return true;
    }
}

class HistoryView extends WatchUi.View {    // the past sessions screen
    private var _sessions;
    private var _index = 0;    // 0 = newest

    function initialize() {
        View.initialize();
        _sessions = Config.get("history", []);
    }

    function move(by) as Void {
        var next = _index + by;
        if (next >= 0 && next < _sessions.size()) {
            _index = next;
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var mid = dc.getWidth() / 2;
        var h = dc.getHeight();
        var both = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (_sessions.size() == 0) {    // nothing saved yet
            dc.drawText(mid, h / 2, Graphics.FONT_SMALL, "No sessions yet", both);
            return;
        }
        var saved = _sessions[_index];    // counts, averages, tops, maxed out, date
        var date = Gregorian.info(new Time.Moment(saved[4]), Time.FORMAT_SHORT);
        dc.drawText(mid, h * 0.12, Graphics.FONT_XTINY,
            date.day + "/" + date.month + "  (" + (_index + 1) + " of " + _sessions.size() + ")", both);
        var w = dc.getWidth();
        var left = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.40, h * 0.27, Graphics.FONT_XTINY, "Shots", both);
        dc.drawText(w * 0.61, h * 0.27, Graphics.FONT_XTINY, "Avg", both);
        dc.drawText(w * 0.82, h * 0.27, Graphics.FONT_XTINY, "Top", both);
        dc.drawText(mid, h * 0.83, Graphics.FONT_XTINY, "est. ball " + Config.unitName(), both);
        for (var t = 0; t < 3; t++) {    // serve, forehand, backhand
            var y = h * (0.40 + t * 0.14);
            var any = saved[0][t] > 0;
            dc.setColor(Shots.COLOURS[t], Graphics.COLOR_TRANSPARENT);
            dc.drawText(w * 0.08, y, Graphics.FONT_XTINY, ["Serve", "Fore", "Back"][t], left);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w * 0.40, y, Graphics.FONT_TINY, saved[0][t].toString(), both);
            dc.drawText(w * 0.61, y, Graphics.FONT_TINY,
                any ? Config.toUnits(saved[1][t]).format("%.0f") : "--", both);
            dc.drawText(w * 0.82, y, Graphics.FONT_TINY,
                any ? Config.toUnits(saved[2][t]).format("%.0f") + (saved[3][t] ? "+" : "") : "--", both);
        }
    }
}

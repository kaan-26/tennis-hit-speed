import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.System;

class ShotLog {          // writes each shot into the Garmin file
    const SIZE = 7;      // numbers per shot
    const RECENT = 8;    // shots per record, in case the watch skips some
    const LATE = 7;      // shots saved again at the end

    private var _number = 0;
    private var _shots = [];       // newest last
    private var _recent = null;    // last 8 shots
    private var _late = null;      // last 7 shots
    private var _total = null;     // counts, averages and top speeds

    function initialize(recording) {
        try {
            _recent = recording.createField("recent_shots", 0, FitContributor.DATA_TYPE_FLOAT,    // the report page looks for these names
                { :mesgType => FitContributor.MESG_TYPE_RECORD, :count => RECENT * SIZE });
            _recent.setData(pack(RECENT));
        } catch (e) {
            _recent = null;
            System.println("Shots will not be in the file: " + e.getErrorMessage());
        }
        try {
            var names = ["serves", "forehands", "backhands",
                "avg_serve", "avg_forehand", "avg_backhand",
                "top_serve", "top_forehand", "top_backhand"];
            var fields = [] as Array;
            for (var i = 0; i < names.size(); i++) {
                fields.add(recording.createField(names[i], 10 + i,
                    i < 3 ? FitContributor.DATA_TYPE_UINT16 : FitContributor.DATA_TYPE_FLOAT,
                    { :mesgType => FitContributor.MESG_TYPE_SESSION }));
            }
            _total = fields;
            _late = recording.createField("late_shots", 19, FitContributor.DATA_TYPE_FLOAT,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :count => LATE * SIZE });
        } catch (e) {
            System.println("Some totals will not be in the file: " + e.getErrorMessage());
        }
    }

    function add(shot, stats) as Void {    // add a new shot
        _number++;
        _shots.add([_number, shot[:type] + 1, shot[:ball], shot[:racket],    // number, type (1 to 3), ball speed, racket speed
            stats.lastPower, shot[:time], shot[:clipped] ? 1 : 0]);          // power, time, was the sensor maxed out?
        if (_shots.size() > RECENT) { _shots = _shots.slice(1, null); }      // drop the oldest
        write(stats);
    }

    private function write(stats) as Void {    // an error here can't stop the session saving
        try {
            if (_recent != null) { _recent.setData(pack(RECENT)); }
            if (_total != null) {
                for (var t = 0; t < 3; t++) {
                    _total[t].setData(stats.count[t]);
                    _total[3 + t].setData(stats.average(t).toFloat());
                    _total[6 + t].setData(stats.top[t].toFloat());
                }
            }
            if (_late != null) { _late.setData(pack(LATE)); }
        } catch (e) {
            System.println("Could not write a shot: " + e.getErrorMessage());
        }
    }

    private function pack(slots) {    // put the newest shots in one list
        var values = new [slots * SIZE];
        var start = _shots.size() > slots ? _shots.size() - slots : 0;
        for (var i = 0; i < slots; i++) {
            for (var j = 0; j < SIZE; j++) {
                values[i * SIZE + j] =
                    start + i < _shots.size() ? _shots[start + i][j].toFloat() : 0.0;    // fill empty spaces with 0
            }
        }
        return values;
    }
}

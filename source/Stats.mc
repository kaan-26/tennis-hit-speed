import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;

class Stats {              // totals for one session, speeds in m/s
    const WARM_UP = 10;    // shots to skip before checking for tiredness
    const EDGE = 15;       // shots to compare at the start and end

    var total = 0;      // shots so far
    var last = null;    // the last shot
    var lastPower = 0;
    var newBest = false;                       // was the last shot your fastest ever?
    var count = [0, 0, 0];                     // serves, forehands, backhands
    var top = [0.0, 0.0, 0.0];                 // fastest of each
    var topClipped = [false, false, false];    // was the sensor maxed out for it?

    private var _sum = [0.0, 0.0, 0.0];
    private var _sumSq = [0.0, 0.0, 0.0];    // needed for consistency
    private var _racketSum = [0.0, 0.0, 0.0];
    private var _powerSum = [0, 0, 0];
    private var _scale;          // height and tuning settings
    private var _record;         // best speed ever for each type
    private var _first = [];     // early shots
    private var _recent = [];    // latest shots

    function initialize() {
        _scale = Config.speedScale();
        var saved = Config.get("record", null);
        if (saved == null) {    // no bests yet, so use starting targets
            _record = [40.0, 28.0, 25.0];
        } else {
            _record = [saved[0] * _scale, saved[1] * _scale, saved[2] * _scale];    // saved without height and tuning, so add them back
        }
    }

    function add(shot) as Void {    // add a new shot
        var t = shot[:type];
        var v = shot[:ball];
        total++;
        last = shot;
        count[t] += 1;
        _sum[t] += v;
        _sumSq[t] += v * v;
        _racketSum[t] += shot[:racket];
        if (v > top[t]) {
            top[t] = v;
            topClipped[t] = shot[:clipped];
        }
        newBest = !shot[:clipped] && v > _record[t];    // don't trust a maxed out reading
        if (newBest) { _record[t] = v; }

        lastPower = power(v * v, t);    // energy goes up with speed squared
        _powerSum[t] += lastPower;

        if (total > WARM_UP && _first.size() < EDGE) { _first.add([t, v]); }
        _recent.add([t, v]);
        if (_recent.size() > EDGE) { _recent = _recent.slice(1, null); }    // drop the oldest
    }

    function average(t) {
        return count[t] == 0 ? 0.0 : _sum[t] / count[t];
    }

    function averageRacket(t) {
        return count[t] == 0 ? 0.0 : _racketSum[t] / count[t];
    }

    function averagePower(t) {
        return count[t] == 0 ? 0 : Math.round(_powerSum[t].toFloat() / count[t]).toNumber();
    }

    private function power(speedSquared, t) {    // 100 = as hard as your best ever
        var p = 100.0 * speedSquared / (_record[t] * _record[t]);
        return p > 100 ? 100 : Math.round(p).toNumber();
    }

    function consistency(t) {                 // 100 = every shot the same speed
        if (count[t] < 3) { return null; }    // not enough shots yet
        var mean = average(t);
        var variance = _sumSq[t] / count[t] - mean * mean;
        if (variance < 0) { variance = 0.0; }
        var score = 100.0 * (1.0 - Math.sqrt(variance) / mean);
        return score < 0 ? 0 : Math.round(score).toNumber();
    }

    function fatigue() {    // speed change from first shots to latest, in %
        if (total < WARM_UP + EDGE * 2) { return null; }
        var early = relative(_first);
        return Math.round(100.0 * (relative(_recent) - early) / early).toNumber();
    }

    private function relative(shots) {    // compares each shot to its own type's average
        var sum = 0.0;
        for (var i = 0; i < shots.size(); i++) {
            sum += shots[i][1] / average(shots[i][0]);
        }
        return sum / shots.size();
    }

    function save() as Void {
        Config.set("record",    // take height and tuning back out
            [_record[0] / _scale, _record[1] / _scale, _record[2] / _scale]);
        if (total > 0) {
            var entry = [count, [average(0), average(1), average(2)], top, topClipped,    // what gets saved for this session
                Time.now().value()];
            var history = [] as Array;
            history.add(entry);    // newest first
            history.addAll(Config.get("history", []));
            Config.set("history", history.size() > 10 ? history.slice(0, 10) : history);    // only keep the last ten
        }
    }
}

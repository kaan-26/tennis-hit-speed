import Toybox.Lang;
import Toybox.Math;

enum {
    SERVE = 0,
    FOREHAND = 1,
    BACKHAND = 2
}

class SwingDetector {          // turns motion into shots
    private var _onShot;       // what to call when there's a shot
    private var _dt = 0.01;    // seconds between samples
    private var _time = 0.0;
    private var _samples = 0;

    private var _ux = 0.0;    // which way is up, from the watch's view
    private var _uy = 0.0;
    private var _uz = 1.0;
    private var _ready = false;    // do we know which way is up yet?

    private var _inSwing = false;    // are we in the middle of a swing?
    private var _start = 0.0;        // when the swing started
    private var _sweep = 0.0;        // how far the wrist turned
    private var _yaw = 0.0;          // which way the arm turned, seen from above
    private var _peak = 0.0;         // fastest wrist turn
    private var _peakTime = 0.0;     // when the racket was fastest
    private var _peakYaw = 0.0;      // turn direction at that moment
    private var _peakUx = 0.0;       // arm angle at that moment
    private var _pull = 0.0;         // tells us which end of the watch is nearest the hand
    private var _peakSpeed = 0.0;    // fastest racket speed
    private var _clipped = false;    // did the sensor max out?

    private var _pending = null;      // best swing so far, not a shot yet
    private var _pendingEnd = 0.0;    // when that swing ended

    private var _turnSign;    // flips for left-handers
    private var _minPeak;
    private var _lever;
    private var _twoHanded;
    private var _tune;    // from the settings

    function initialize(onShot, sampleRate) {
        _onShot = onShot;
        _dt = 1.0 / sampleRate;
        var right = Config.rightHanded();
        _turnSign = (right ? 1.0 : -1.0) * (Config.flipped() ? -1.0 : 1.0);
        _minPeak = Config.minPeak();
        _lever = Config.lever();
        _twoHanded = Config.twoHanded();
        _tune = Config.speedTune() / 100.0;
    }

    function process(ax, ay, az, gx, gy, gz) as Void {    // one second of data: milli-g and deg/s
        var n = ax.size();
        if (gx.size() < n) { n = gx.size(); }
        if (n == 0) { return; }
        if (!_ready) { findUp(ax, ay, az, n); }    // first second, find up
        for (var i = 0; i < n; i++) {
            step(ax[i], ay[i], az[i],
                gx[i] * Config.GYRO_SIGN, gy[i] * Config.GYRO_SIGN, gz[i] * Config.GYRO_SIGN);
        }
    }

    function pause() as Void {    // find up again after a pause
        flush();
        _ready = false;
    }

    private function findUp(ax, ay, az, n) as Void {    // average pull over the first second
        var x = 0.0;
        var y = 0.0;
        var z = 0.0;
        for (var i = 0; i < n; i++) {
            x += ax[i];
            y += ay[i];
            z += az[i];
        }
        var len = Math.sqrt(x * x + y * y + z * z);
        if (len < 1.0) { return; }
        _ux = Config.ACC_SIGN * x / len;
        _uy = Config.ACC_SIGN * y / len;
        _uz = Config.ACC_SIGN * z / len;
        _ready = true;
    }

    private function step(ax, ay, az, gx, gy, gz) as Void {    // one sample
        _samples++;
        _time = _samples * _dt;

        var across2 = gy * gy + gz * gz;
        var w = Math.sqrt(gx * gx + across2);    // total turning speed

        var k = _dt * 0.0174533;    // degrees to radians
        var angle = w * k;          // how far the watch just turned
        var p = k;                  // p and q rotate "up" by that angle
        var q = 0.5 * k * k;
        if (angle > 0.01) {
            p = k * Math.sin(angle) / angle;
            q = k * k * (1.0 - Math.cos(angle)) / (angle * angle);
        }
        var cx = _uy * gz - _uz * gy;    // cross product
        var cy = _uz * gx - _ux * gz;
        var cz = _ux * gy - _uy * gx;
        var nx = _ux + p * cx + q * (cy * gz - cz * gy);
        var ny = _uy + p * cy + q * (cz * gx - cx * gz);
        var nz = _uz + p * cz + q * (cx * gy - cy * gx);

        var a2 = (ax * ax + ay * ay + az * az) / 1000000.0;    // total pull, squared (in g)
        if (a2 < 9.0) {    // gravity fixes drift, but not during hard hits
            var g = _dt / Config.UP_MEMORY;
            var c = g * Config.ACC_SIGN / 1000.0;
            nx = nx * (1.0 - g) + ax * c;
            ny = ny * (1.0 - g) + ay * c;
            nz = nz * (1.0 - g) + az * c;
        }
        var len = Math.sqrt(nx * nx + ny * ny + nz * nz);    // make "up" length 1 again
        if (len > 0.001) {
            _ux = nx / len;
            _uy = ny / len;
            _uz = nz / len;
        }

        if (!_inSwing) {
            if (w > Config.SWING_START) { beginSwing(); }
        }
        if (_inSwing) {
            _sweep += w * _dt;    // add up how far it turned
            _pull += Config.ACC_SIGN * ax * w * _dt;               // a fast swing pulls towards the elbow
            _yaw += (gx * _ux + gy * _uy + gz * _uz) * w * _dt;    // fast part of the swing counts most
            if (gx.abs() > Config.GYRO_LIMIT || gy.abs() > Config.GYRO_LIMIT
                    || gz.abs() > Config.GYRO_LIMIT) {
                _clipped = true;    // real speed was higher than this
            }
            if (w > _peak) { _peak = w; }
            var v = (Math.sqrt(across2) * _lever + gx.abs() * 0.25) * 0.0174533;    // racket speed: arm swing + forearm roll
            if (v > _peakSpeed) {    // fastest so far, so remember it
                _peakSpeed = v;
                _peakTime = _time;
                _peakYaw = _yaw;
                _peakUx = _ux;
            }

            if (w < Config.SWING_END || _time - _start > Config.MAX_SWING_TIME) {
                endSwing();
            }
        }

        if (_pending != null && !_inSwing && _time - _pendingEnd > Config.MERGE_TIME) {    // nothing else came, so it's a shot
            flush();
        }
    }

    private function beginSwing() as Void {    // reset everything for a new swing
        _inSwing = true;
        _start = _time;
        _sweep = 0.0;
        _yaw = 0.0;
        _peak = 0.0;
        _peakYaw = 0.0;
        _peakUx = 0.0;
        _pull = 0.0;
        _peakSpeed = 0.0;
        _clipped = false;
    }

    private function endSwing() as Void {    // decide if the swing counts
        _inSwing = false;
        if (_peak < _minPeak || _sweep < Config.MIN_SWEEP) { return; }    // too slow or too short
        if (_peakSpeed < _minPeak * _lever * 0.0174533) { return; }    // just a wrist twist, like checking the time
        if (_pending != null && _peakTime - _pending[:time] > Config.NEW_SHOT_TIME) { flush(); }    // far enough apart to be a new shot
        if (_pending == null || _peak > _pending[:peak]) {    // keep the fastest swing
            _pending = {
                :peak => _peak,
                :time => _peakTime,
                :yaw => _peakYaw,
                :elev => _pull > 0 ? -_peakUx : _peakUx,    // how much the arm points up
                :racket => _peakSpeed,
                :clipped => _clipped
            };
        }
        _pendingEnd = _time;
    }

    function flush() as Void {    // turn the waiting swing into a shot
        _inSwing = false;         // half a swing isn't a shot
        if (_pending == null) { return; }
        var p = _pending;
        _pending = null;

        var type;
        if (p[:elev] > Config.SERVE_ELEVATION) {    // arm pointing up
            type = SERVE;
        } else if (p[:yaw] * _turnSign >= 0) {    // turning anticlockwise (right-hander)
            type = FOREHAND;
        } else {
            type = BACKHAND;
        }

        var racket = p[:racket] * _tune;    // racket speed
        if (type == BACKHAND && _twoHanded) { racket = racket * 0.92; }                  // two hands = shorter reach
        var ball = racket * (type == SERVE ? Config.SERVE_BALL : Config.GROUND_BALL);    // ball leaves faster than the racket
        _onShot.invoke({    // send the shot to the Session
            :type => type,
            :time => p[:time],
            :racket => racket,
            :ball => ball,
            :clipped => p[:clipped]
        });
    }
}

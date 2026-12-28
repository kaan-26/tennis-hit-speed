import Toybox.Application;
import Toybox.Lang;

module Config {                     // settings and numbers to tweak
    const SWING_START = 350.0;      // deg/s: a swing might be starting
    const SWING_END = 250.0;        // deg/s: the swing is over
    const MIN_SWEEP = 50.0;         // degrees the wrist has to turn to count
    const MAX_SWING_TIME = 1.2;     // seconds: any longer isn't one swing
    const MERGE_TIME = 0.7;         // seconds: joins backswing + swing + follow-through
    const NEW_SHOT_TIME = 0.9;      // seconds: further apart than this = new shot
    const UP_MEMORY = 1.5;          // seconds: how slowly gravity corrects "up"
    const SERVE_ELEVATION = 0.5;    // 0 = arm level, 1 = arm straight up
    const GYRO_LIMIT = 1950.0;      // deg/s: sensor is maxed out
    const GYRO_SIGN = 1.0;          // use -1.0 if turns are read backwards
    const ACC_SIGN = -1.0;          // z reads about -1000 when face up
    const SERVE_BALL = 1.4;         // ball speed / racket speed (rough guess)
    const GROUND_BALL = 1.2;        // same but for forehands and backhands

    function get(key as String, fallback) {    // read a saved setting
        var v = Application.Storage.getValue(key);
        return v == null ? fallback : v;
    }

    function set(key as String, value) as Void {    // save a setting
        Application.Storage.setValue(key, value);
    }

    function rightHanded() { return get("right", true); }
    function twoHanded() { return get("twoHand", true); }
    function flipped() { return get("flip", false); }    // swaps forehand and backhand
    function mph() { return get("mph", true); }
    function buzz() { return get("buzz", 1); }         // 0 off, 1 new bests, 2 every shot
    function saveRaw() { return get("raw", true); }    // save the raw motion data too?
    function heightCm() { return get("height", 178); }
    function speedTune() { return get("tune", 100); }                  // percent, 100 = no change
    function lever() { return 0.55 + 0.20 * (heightCm() / 100.0); }    // wrist to middle of the strings, in metres

    function speedScale() { return lever() * speedTune() / 100.0; }    // everything the settings multiply speed by

    function sensitivity() { return get("sens", 1); }    // 0 low, 1 normal, 2 high

    function minPeak() {    // slowest wrist turn that counts, in deg/s
        var s = sensitivity();
        if (s == 0) { return 800.0; }
        if (s == 2) { return 450.0; }
        return 600.0;
    }

    function toUnits(ms) {    // m/s to mph or km/h
        return ms * (mph() ? 2.23694 : 3.6);
    }

    function unitName() as String {
        return mph() ? "mph" : "km/h";
    }
}

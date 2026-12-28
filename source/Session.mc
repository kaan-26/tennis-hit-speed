import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;
import Toybox.SensorLogging;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class Session {    // runs one tennis session
    var stats;
    var running = false;
    var sensorError = false;    // sensors not working
    var gotGyro = false;        // have we had any data yet?
    var saveFailed = false;
    var notRecording = false;    // shown on screen as a warning
    var demo = false;            // made up shots, nothing saved

    private var _detector = null;    // finds the shots
    private var _detectorRate = 0;
    private var _recording = null;    // the Garmin activity
    private var _motion = null;       // reads the sensors
    private var _log = null;          // writes shots to the file
    private var _demoTimer = null;
    private var _demoTime = 0.0;

    function initialize(isDemo) {
        demo = isDemo;
        stats = new Stats();
        if (demo) { return; }
        createRecording();
        if (_recording != null) { _log = new ShotLog(_recording); }
    }

    private function createRecording() as Void {    // set up the Garmin activity
        var logger = null;
        if (Config.saveRaw()) {
            try {
                logger = new SensorLogging.SensorLogger({
                    :accelerometer => { :enabled => true },
                    :gyroscope => { :enabled => true }
                });
            } catch (e) {
                System.println("No raw logging: " + e.getErrorMessage());
            }
        }
        if (logger != null) {    // try with raw motion data first
            try {
                _recording = ActivityRecording.createSession({
                    :name => "Tennis Swing",
                    :sport => Activity.SPORT_TENNIS,
                    :subSport => Activity.SUB_SPORT_GENERIC,
                    :sensorLogger => logger
                });
                return;
            } catch (e) {
                System.println("Recording without raw data: " + e.getErrorMessage());
            }
        }
        try {
            _recording = ActivityRecording.createSession({
                :name => "Tennis Swing",
                :sport => Activity.SPORT_TENNIS,
                :subSport => Activity.SUB_SPORT_GENERIC
            });
        } catch (e) {
            System.println("No recording: " + e.getErrorMessage());
        }
    }

    function start() as Void {
        if (running) { return; }
        if (demo) {
            _demoTimer = new Timer.Timer();
            _demoTimer.start(method(:demoShot), 2000, true);    // a shot every 2 seconds
            gotGyro = true;
            running = true;
            return;
        }
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        if (_motion == null) { _motion = new Motion(self); }
        sensorError = !_motion.start();
        if (_detector == null || _detectorRate != _motion.rate) {    // new detector if the rate changed
            _detector = new SwingDetector(method(:onShot), _motion.rate);
            _detectorRate = _motion.rate;
        }
        notRecording = _recording == null || !_recording.start();
        running = true;
    }

    function onMotion(ax, ay, az, gx, gy, gz) as Void {    // one second of movement
        if (!running || _detector == null) { return; }     // ignore late data after a pause
        gotGyro = true;
        sensorError = false;
        _detector.process(ax, ay, az, gx, gy, gz);
        WatchUi.requestUpdate();
    }

    function onNoMotion() as Void {    // no data for a few seconds
        sensorError = true;
        WatchUi.requestUpdate();
    }

    function demoShot() as Void {    // make up a random shot
        _demoTime += 2.0;
        var type = Math.rand() % 3;    // serve, forehand or backhand
        var racket = [27.0, 19.0, 17.0][type] * (85 + Math.rand() % 31) / 100.0;    // normal speed, give or take 15%
        onShot({
            :type => type,
            :time => _demoTime,
            :racket => racket,
            :ball => racket * (type == SERVE ? Config.SERVE_BALL : Config.GROUND_BALL),
            :clipped => false
        });
        WatchUi.requestUpdate();
    }

    function onShot(shot) as Void {    // called for every shot
        stats.add(shot);
        if (_log != null) { _log.add(shot, stats); }
        var buzz = Config.buzz();
        if (Attention has :vibrate && (buzz == 2 || (buzz == 1 && stats.newBest))) {    // buzz the watch
            Attention.vibrate([new Attention.VibeProfile(50, stats.newBest ? 400 : 100)]);
        }
        System.println("shot," + shot[:time].format("%.2f") + "," + shot[:type]    // shows in the simulator console
            + "," + shot[:racket].format("%.1f") + "," + shot[:ball].format("%.1f")
            + "," + shot[:clipped]);
    }

    function pause() as Void {
        if (!running) { return; }
        running = false;
        if (demo) {
            _demoTimer.stop();
            return;
        }
        try {
            _motion.stop();    // an error here can't stop it saving
        } catch (e) {
            System.println("Sensor stop: " + e.getErrorMessage());
        }
        _detector.pause();    // count the last swing
        if (_recording != null) { _recording.stop(); }
    }

    function save() as Void {
        pause();
        if (!demo) {
            if (_recording == null || !_recording.save()) { saveFailed = true; }
            stats.save();
        }
        finish();
    }

    function discard() as Void {
        pause();
        if (_recording != null) { _recording.discard(); }
        finish();
    }

    function demoSeconds() as Number {    // clock for the demo
        return _demoTime.toNumber();
    }

    private function finish() as Void {    // clean up
        _recording = null;
        _log = null;
        _demoTimer = null;
        _motion = null;
        _detector = null;    // frees up memory
        getApp().session = null;
        if (demo) { return; }
        try {
            Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);    // heart rate off
        } catch (e) {
            System.println("Heart rate off: " + e.getErrorMessage());
        }
    }
}

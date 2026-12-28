import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;

class Motion {                 // reads the motion sensors
    var rate = 100;            // samples per second
    private var _receiver;     // who gets the data (the Session)
    private var _empty = 0;    // seconds in a row with no gyro data

    function initialize(receiver) {
        _receiver = receiver;
    }

    function start() as Boolean {
        var rates = [100, 50, 25];    // try the fastest first
        for (var i = 0; i < rates.size(); i++) {
            try {
                Sensor.registerSensorDataListener(method(:onSensorData), {
                    :period => 1,
                    :accelerometer => { :enabled => true, :sampleRate => rates[i] },
                    :gyroscope => { :enabled => true, :sampleRate => rates[i] }
                });
                rate = rates[i];
                System.println("Sampling at " + rate + " Hz");
                return true;
            } catch (e) {
                System.println("Rate " + rates[i] + " failed: " + e.getErrorMessage());
            }
        }
        return false;
    }

    function stop() as Void {
        Sensor.unregisterSensorDataListener();
    }

    function onSensorData(data as Sensor.SensorData) as Void {    // the watch calls this once a second
        var a = data.accelerometerData;
        var g = data.gyroscopeData;
        if (a != null && g != null && a.x != null && g.x != null && g.x.size() > 0) {
            _empty = 0;
            _receiver.onMotion(a.x, a.y, a.z, g.x, g.y, g.z);
        } else {
            _empty++;
            if (_empty == 5) { _receiver.onNoMotion(); }    // sensors aren't working
        }
    }
}

// checks the shot maths in C++, using the numbers from source/Config.mc
// run from the project folder:  g++ -std=c++17 test/test_shots.cpp -o test_shots && ./test_shots

#include <cmath>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>

enum class Shot { serve, forehand, backhand };

double config(const std::string& name)    // read a number out of Config.mc
{
    std::ifstream file("source/Config.mc");
    if (!file) throw std::runtime_error("can't open source/Config.mc");
    std::string line;
    const std::string key = "const " + name + " = ";
    while (std::getline(file, line)) {
        const auto pos = line.find(key);
        if (pos != std::string::npos) return std::stod(line.substr(pos + key.size()));
    }
    throw std::runtime_error("can't find " + name);
}

// these copy the maths in SwingDetector.mc and Stats.mc

double racket_speed(double swing, double roll, double height)    // deg/s, deg/s, metres
{
    const double lever = 0.55 + 0.20 * height;                   // wrist to middle of the strings
    return (swing * lever + roll * 0.25) * 0.0174533;            // answer in m/s
}

Shot shot_type(double arm_up, double turn)    // arm_up: 0 = level, 1 = straight up
{
    if (arm_up > config("SERVE_ELEVATION")) return Shot::serve;
    return turn >= 0 ? Shot::forehand : Shot::backhand;    // anticlockwise = forehand (right-hander)
}

double ball_speed(Shot type, double racket)
{
    return racket * config(type == Shot::serve ? "SERVE_BALL" : "GROUND_BALL");
}

int power(double speed, double best)    // 100 = as hard as your best ever
{
    const double p = 100.0 * speed * speed / (best * best);
    return p > 100 ? 100 : static_cast<int>(std::round(p));
}

int failed = 0;    // how many checks went wrong

void check(const std::string& name, bool ok)
{
    std::cout << (ok ? "pass  " : "FAIL  ") << name << '\n';
    if (!ok) ++failed;
}

bool close(double a, double b) { return std::abs(a - b) < 0.01; }

int main()
try {
    check("arm up is a serve", shot_type(0.9, 1) == Shot::serve);
    check("arm up is a serve whichever way it turns", shot_type(0.9, -1) == Shot::serve);
    check("anticlockwise is a forehand", shot_type(0.1, 1) == Shot::forehand);
    check("clockwise is a backhand", shot_type(0.1, -1) == Shot::backhand);

    check("no swing, no speed", close(racket_speed(0, 0, 1.78), 0));
    check("1000 deg/s swing at 1.78 m tall", close(racket_speed(1000, 0, 1.78), 15.81));
    check("taller means faster", racket_speed(1000, 0, 1.90) > racket_speed(1000, 0, 1.70));

    check("serve is racket x 1.4", close(ball_speed(Shot::serve, 20), 28));
    check("forehand is racket x 1.2", close(ball_speed(Shot::forehand, 20), 24));
    check("backhand is racket x 1.2", close(ball_speed(Shot::backhand, 20), 24));

    check("matching your best is 100", power(40, 40) == 100);
    check("half your best speed is 25", power(20, 40) == 25);
    check("power stops at 100", power(50, 40) == 100);

    std::cout << (failed == 0 ? "all good\n" : "something's wrong\n");
    return failed == 0 ? 0 : 1;
}
catch (const std::exception& e) {
    std::cerr << "error: " << e.what() << '\n';
    return 1;
}

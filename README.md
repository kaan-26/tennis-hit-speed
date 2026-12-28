# Tennis Hit Speed

A Garmin watch app that estimates how hard you hit your **serves, forehands and backhands**.

I play tennis and wanted to know how fast I was hitting the ball without buying a radar gun. My watch already has motion sensors in it, so I made an app that uses those.

It's written in Monkey C, using Garmin's IDE tools for VS Code. Monkey C is pretty similar to C++, which is my main language, so it was alright learning.

![The app: last shot, serve stats and a past session](docs/screens.png)

*These screens are from the app running on a computer. The shots are examples: computer-generated swings fed into the app in place of real ones, to show what it looks like.*

For each shot it shows the estimated ball speed in mph and a power score out of 100. It also keeps your average, top speed and consistency for each type of shot.

## How it works

Wear the watch on your racket hand. It has two motion sensors: one feels how fast your wrist is turning, the other feels which way is up. The app reads both 100 times a second.

1. **Spot the swing.** A fast turn of the wrist counts as a swing. The backswing and follow-through are part of the same shot, so one hit counts once.
2. **Work out the shot.** Arm pointing up means a serve. Otherwise, the direction you swing tells it whether it's a forehand or a backhand.
3. **Estimate the speed.** A faster wrist and a longer arm mean a faster racket. The ball leaves a bit quicker than the racket, so the app scales it up: 1.4 times for serves and 1.2 times for groundstrokes.

The code for this is in [`SwingDetector.mc`](source/SwingDetector.mc).

## What the numbers mean

| | Measured in | Where it comes from |
|---|---|---|
| **Speed** | Miles per hour (mph), or km/h if you change it in settings | How fast your wrist turns (from the watch's gyroscope) and your height, which sets the length of your arm |
| **Power** | Score out of 100 | The shot's speed compared with your best ever shot of that type |

Power isn't in watts, because the watch can't feel the force on the ball. 100 means you matched your best serve, forehand or backhand. It's based on energy, which goes up with speed squared, so a shot at half your best speed scores 25. Until you beat them, you're compared with starting targets: 89 mph for serves, 63 for forehands and 56 for backhands.

## Accuracy

The watch feels your wrist, not the ball. It can't tell if you hit the frame or the sweet spot, so the speeds are best for comparing your own shots, not as exact numbers.

## Seeing your data

Every shot is saved in the Garmin activity file. Open [`tennis-report.html`](report/tennis-report.html) in a browser and drop the file in to get charts and an Excel sheet. It all runs on your own computer.

## Running it

You need VS Code with Garmin's Monkey C extension and the Connect IQ SDK. Open this folder and press F5 to run it in the simulator.

There's also a small C++ test that checks the speed, power and shot type maths:

```
g++ -std=c++17 test/test_shots.cpp -o test_shots && ./test_shots
```

## Limitations

- **Power stops at 100.** If you beat your best serve, it still shows 100, the same as if you'd only matched it. The new serve then becomes your best, so later serves are scored against it.
- **It can't feel the ball.** A clean hit and a mishit with the same swing get the same speed.
- **Very hard swings can read low.** I use a Garmin Vivoactive 6, and its sensor has a top speed it can measure. Past that, the app shows "or more" (or a "+") next to the speed.
- **Soft shots get missed.** Gentle volleys and drop shots often don't turn your wrist fast enough to count.
- **It has to be on your racket hand.** Most people wear their watch on their non-dominant hand, so you'd have to swap to play and actually track your data. That can affect your game and was extremely awkward for me at first since it's extra weight on your hitting wrist.

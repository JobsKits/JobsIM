using System.Diagnostics;
using System.Windows;
using System.Windows.Media;

namespace JobsIM;

public sealed class FlightMark : FrameworkElement
{
    const double FlightSeconds = 1.2;
    const double LogoScale = 100.0 / 48;

    // 与 JobsIM 的 Logo.svg 使用相同的 48 × 48 坐标，落位时只保留这一架飞机。
    static readonly Geometry Bubble = Geometry.Parse(
        "M23.5 2 C11 2 1.3 10.8 1.3 22.5 c0 5.5 2.2 10 6 13.6 l-2.1 9.2 11.5 -3.6 " +
        "c2.2 0.7 4.5 1.1 7 1.1 13 0 22.9 -8.7 22.9 -20.3 S36.6 2 23.5 2 Z");
    static readonly Geometry Wing = Geometry.Parse("M9.7 22.3 L36.5 11 28 33 20.8 26.4 32.2 14.6 17.5 25 Z");
    static readonly Geometry Fold = Geometry.Parse("M17.5 25 L18.6 32 22.2 27.5 20.8 26.4 32.2 14.6 Z");
    static readonly LinearGradientBrush Sky = new(
        new GradientStopCollection
        {
            new(Color.FromRgb(115, 233, 255), 0),
            new(Color.FromRgb(41, 149, 255), .55),
            new(Color.FromRgb(36, 98, 239), 1)
        }, new Point(0, 0), new Point(.8, .95));
    static readonly SolidColorBrush Crease = new(Color.FromRgb(207, 245, 255));
    static readonly Pen WingOutline = new(new SolidColorBrush(Color.FromArgb(196, 255, 255, 255)), .85)
    {
        LineJoin = PenLineJoin.Round
    };

    readonly Stopwatch timer = new();
    double progress = 1;

    public FlightMark()
    {
        Loaded += (_, _) => UpdatePlayback();
        Unloaded += (_, _) => Finish();
        IsVisibleChanged += (_, _) => UpdatePlayback();
    }

    void UpdatePlayback()
    {
        if (!IsLoaded || !IsVisible || !SystemParameters.ClientAreaAnimation || SystemParameters.HighContrast)
        {
            Finish();
            return;
        }
        if (timer.IsRunning) return;
        progress = 0;
        timer.Restart();
        CompositionTarget.Rendering += Frame;
    }

    void Frame(object? sender, EventArgs e)
    {
        progress = timer.Elapsed.TotalSeconds / FlightSeconds;
        if (progress >= 1 || !SystemParameters.ClientAreaAnimation || SystemParameters.HighContrast)
            Finish();
        else
            InvalidateVisual();
    }

    void Finish()
    {
        CompositionTarget.Rendering -= Frame;
        timer.Stop();
        progress = 1;
        InvalidateVisual();
    }

    static Point Curve(double t, Point a, Point b, Point c, Point d)
    {
        var u = 1 - t;
        return a + (b - a) * (3 * t * u * u) + (c - a) * (3 * t * t * u) + (d - a) * (t * t * t);
    }

    static Point Route(double time)
    {
        var point = Orbit(time);
        return new(point.X * .55, point.Y * .55);
    }

    static Point Orbit(double time)
    {
        if (time < .29)
            return Curve(time / .29, new(-158, -25), new(-117, 39), new(33, 64), new(105, 14));
        if (time < .58)
            return Curve((time - .29) / .29, new(105, 14), new(184, -41), new(76, -121), new(-19, -110));
        if (time < .83)
            return Curve((time - .58) / .25, new(-19, -110), new(-141, -96), new(-143, 41), new(-62, 31));

        var remaining = (1 - time) / .17;
        return Curve(1 - remaining * remaining, new(-62, 31), new(-37, 28), new(-19, 17), new(0, 0));
    }

    protected override void OnRender(DrawingContext drawing)
    {
        // 上沿留出绕行空间，徽标和下方文字的位置保持固定。
        drawing.PushTransform(new TranslateTransform(ActualWidth / 2, ActualHeight - 60));
        // 先停稳，再让蓝色气泡与白色机翼同步显现。
        var reveal = Math.Clamp((progress - .88) / .12, 0, 1);
        reveal = reveal * reveal * (3 - 2 * reveal);
        if (reveal > 0)
        {
            drawing.PushOpacity(reveal);
            drawing.PushTransform(new MatrixTransform(LogoScale, 0, 0, LogoScale, -50, -50));
            drawing.DrawGeometry(Sky, null, Bubble);
            drawing.Pop();
            drawing.Pop();
        }

        var flight = Math.Min(1, progress / .88);
        var position = Route(flight);
        var direction = Route(Math.Min(1, flight + .001)) - Route(Math.Max(0, flight - .001));
        var landing = Math.Clamp((flight - .83) / .17, 0, 1);
        landing = landing * landing * (3 - 2 * landing);
        var angle = (Math.Atan2(direction.Y, direction.X) * 180 / Math.PI + 46) * (1 - landing);
        var scale = LogoScale * (.56 + .44 * landing);

        if (flight < 1)
        {
            for (int i = 0; i < 11; i++)
            {
                var t = flight - .029 - i * .011;
                if (t < 0) break;
                drawing.PushOpacity((1 - landing) * (11 - i) * .065);
                drawing.DrawEllipse(Brushes.DodgerBlue, null, Route(t), 1.55, 1.55);
                drawing.Pop();
            }
        }
        var transform = Matrix.Identity;
        transform.Translate(-24, -24);
        transform.Scale(scale, scale);
        transform.Rotate(angle);
        transform.Translate(position.X, position.Y);
        drawing.PushTransform(new MatrixTransform(transform));
        drawing.PushOpacity(Math.Min(1, progress / .055));
        if (reveal < 1)
        {
            drawing.DrawGeometry(Sky, WingOutline, Wing);
            drawing.DrawGeometry(Brushes.RoyalBlue, null, Fold);
        }
        drawing.PushOpacity(reveal);
        drawing.DrawGeometry(Brushes.White, null, Wing);
        drawing.DrawGeometry(Crease, null, Fold);
        drawing.Pop();
        drawing.Pop();
        drawing.Pop();
        drawing.Pop();
    }
}

// Drives the real window with real mpv playback. Set PLAYT_SHOTS to a folder
// to keep screenshots.
#include "app.h"
#include "mpvplayer.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>
#include <QWheelEvent>

class TestPlayt : public QObject
{
    Q_OBJECT

    QQmlApplicationEngine engine;
    QQuickWindow *win = nullptr;
    MpvPlayer *player = nullptr;

    QString path(const char *name) const { return qEnvironmentVariable("PLAYT_MEDIA", QStringLiteral(MEDIA_DIR)) + '/' + QString::fromLatin1(name); }

    void open(const char *name)
    {
        QVERIFY(QMetaObject::invokeMethod(win, "open", Q_ARG(QUrl, QUrl::fromLocalFile(path(name)))));
    }
    void openVideo(const char *name)
    {
        open(name);
        QTRY_VERIFY(player->loaded());
        QTRY_VERIFY(player->position() > 0.05);
    }

    QQuickItem *item(const char *alias) const { return win->property(alias).value<QQuickItem *>(); }
    QPoint at(QQuickItem *i, double x, double y) const { return i->mapToScene(QPointF(x, y)).toPoint(); }

    void shot(const char *name)
    {
        const QString folder = qEnvironmentVariable("PLAYT_SHOTS");
        if (folder.isEmpty())
            return;
        QTest::qWait(350);
        win->grabWindow().save(folder + '/' + name + ".png");
    }

    void wheel(QPoint p, int delta, int wait = 150)
    {
        QWheelEvent e(p, win->mapToGlobal(p), {}, {0, delta}, Qt::NoButton, Qt::NoModifier, Qt::NoScrollPhase, false);
        QCoreApplication::sendEvent(win, &e);
        QTest::qWait(wait);
    }

private slots:
    void initTestCase()
    {
        QVERIFY(app::load(engine));
        win = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        player = win->property("player").value<MpvPlayer *>();
        QVERIFY(QTest::qWaitForWindowExposed(win));
        shot("empty");
    }

    void playsFormats_data()
    {
        QTest::addColumn<QByteArray>("file");
        for (const char *f : {"clip.mp4", "clip.avi", "clip.mpg", "clip.webm"})
            QTest::newRow(f) << QByteArray(f);
    }
    void playsFormats()
    {
        QFETCH(QByteArray, file);
        openVideo(file.constData());
        QCOMPARE(player->videoSize(), QSize(1280, 720));
        QCOMPARE(win->property("mode").toString(), "video");
        qInfo() << "hwdec:" << player->mpvProperty("hwdec-current").toString();
    }

    void windowWrapsVideo()
    {
        openVideo("clip.mp4");
        QTRY_COMPARE(win->size(), QSize(1280, 720));
        openVideo("long.mkv"); // 640x360: the window shrinks again.
        QTRY_COMPARE(win->size(), QSize(640, 360));
        openVideo("rotated.mp4");
        QCOMPARE(player->videoSize(), QSize(720, 1280));
        QTRY_VERIFY(win->height() > win->width());
        shot("rotated");
    }

    void picturesActuallyRender()
    {
        openVideo("clip.mp4");
        QTRY_COMPARE(win->size(), QSize(1280, 720));
        QTest::qWait(300);
        const QImage frame = win->grabWindow();
        QSet<QRgb> colours;
        for (int x = 0; x < frame.width(); x += 40)
            colours << frame.pixel(x, frame.height() / 2);
        QVERIFY(colours.size() > 5);
    }

    void clickPausesAndKeysWork()
    {
        openVideo("clip.mp4");
        QTest::mouseClick(win, Qt::LeftButton, {}, {600, 300});
        QTRY_VERIFY(player->paused());
        QTest::qWait(600);
        QTest::keyClick(win, Qt::Key_Space);
        QTRY_VERIFY(!player->paused());
        QTest::keyClick(win, Qt::Key_Right);
        QTRY_VERIFY(player->position() > 5);
    }

    void scrollingSeeksByHundredths()
    {
        openVideo("long.mkv"); // 200 s, so 2 s per tick.
        player->setPaused(true);
        player->seek(100);
        const auto isAt = [&](double seconds) { return qAbs(player->position() - seconds) < 0.15; };
        QTRY_VERIFY(isAt(100));
        const QPoint middle(win->width() / 2, 150);
        wheel(middle, 120);
        QTRY_VERIFY(isAt(102));
        QTest::qWait(500);
        wheel(middle, -240);
        QTRY_VERIFY(isAt(98));
        QTest::qWait(500);
        for (int i = 0; i < 10; ++i) // Quick ticks all count.
            wheel(middle, 120, 5);
        QTRY_VERIFY2(isAt(118), qPrintable(QString::number(player->position())));
        QTest::qWait(500);
        const double volume = player->volume();
        wheel({win->width() - 110, win->height() - 30}, 120); // Same over the controls.
        QTRY_VERIFY(isAt(120));
        QCOMPARE(player->volume(), volume);
        QTest::qWait(500);
        wheel(middle, -120 * 200); // Stops at the start.
        QTRY_VERIFY(isAt(0));
        QVERIFY(player->paused());
    }

    void loopsWholeVideo()
    {
        openVideo("clip.mp4");
        shot("video");
        QTest::keyClick(win, Qt::Key_L);
        QVERIFY(player->loop());
        QVERIFY(!player->hasRange());
        shot("loop-whole");
        player->seek(9.5);
        QTRY_VERIFY(player->position() > 9.4);
        QTRY_VERIFY_WITH_TIMEOUT(player->position() < 2, 3000);
        QVERIFY(!player->ended());
    }

    void loopsRangeFromKeys()
    {
        openVideo("clip.mp4");
        player->setPaused(true);
        player->seek(3);
        QTRY_VERIFY(qAbs(player->position() - 3) < 0.05);
        QTest::keyClick(win, Qt::Key_I);
        player->seek(4);
        QTRY_VERIFY(qAbs(player->position() - 4) < 0.05);
        QTest::keyClick(win, Qt::Key_O);
        QVERIFY(player->loop() && player->hasRange());
        shot("loop-range");
        player->seek(3.2);
        player->setPaused(false);
        QTRY_VERIFY(player->position() > 3.1 && player->position() < 3.9);
        int wraps = 0;
        double last = player->position();
        QObject watcher;
        connect(player, &MpvPlayer::positionChanged, &watcher, [&] {
            const double now = player->position();
            wraps += now < last - 0.5;
            last = now;
            QVERIFY2(now > 2.9 && now < 4.1, qPrintable(QString::number(now)));
        });
        QTest::qWait(3500);
        QVERIFY2(wraps >= 2, qPrintable(QString::number(wraps)));
        QTest::keyClick(win, Qt::Key_X);
        QVERIFY(player->loop() && !player->hasRange());
    }

    void loopsRangeEndingAtTheEnd()
    {
        openVideo("clip.mp4");
        player->setLoopStart(9);
        player->seek(9.2);
        QTRY_VERIFY(player->position() > 9.1);
        QTest::qWait(2500);
        QVERIFY(!player->ended());
        QVERIFY(player->position() >= 8.9);
    }

    void draggingBracketsSetsRange()
    {
        openVideo("clip.mp4");
        QTRY_COMPARE(win->size(), QSize(1280, 720));
        player->setLoop(true);
        QTest::mouseMove(win, {600, 680});
        QTest::qWait(300);
        auto *timeline = item("bar")->property("timeline").value<QQuickItem *>();
        const double w = timeline->width(), y = timeline->height() / 2;
        const auto drag = [&](double from, double to, const char *name) {
            QTest::mousePress(win, Qt::LeftButton, {}, at(timeline, from, y));
            QTest::mouseMove(win, at(timeline, (from + to) / 2, y), 50);
            QTest::mouseMove(win, at(timeline, to, y), 50);
            shot(name);
            QTest::mouseRelease(win, Qt::LeftButton, {}, at(timeline, to, y));
        };
        drag(-6, w * 0.4 - 6, "drag-start");
        QVERIFY2(qAbs(player->loopStart() - 4) < 0.1, qPrintable(QString::number(player->loopStart())));
        drag(w + 6, w * 0.6 + 6, "drag-end");
        QVERIFY2(qAbs(player->loopEnd() - 6) < 0.1, qPrintable(QString::number(player->loopEnd())));
        QTRY_VERIFY(!player->paused());
        // Scrubbing still works, and leaves the range alone.
        QTest::mouseClick(win, Qt::LeftButton, {}, at(timeline, w * 0.5, y));
        QTRY_VERIFY(qAbs(player->position() - 5) < 0.5);
        QVERIFY(qAbs(player->loopStart() - 4) < 0.1);
    }

    void controlsGetOutOfTheWay()
    {
        openVideo("clip.mp4");
        QTest::mouseMove(win, {500, 300});
        QTest::mouseMove(win, {510, 310});
        QTRY_VERIFY(win->property("chromeShown").toBool());
        QTRY_VERIFY_WITH_TIMEOUT(!win->property("chromeShown").toBool(), 4000);
        shot("clean");
    }

    void gifIsALoopingVideo()
    {
        openVideo("anim.gif");
        QCOMPARE(win->property("mode").toString(), "video");
        QVERIFY(player->loop());
        QTest::qWait(1500);
        QVERIFY(!player->ended());
    }

    void showsImages_data()
    {
        QTest::addColumn<QByteArray>("file");
        QTest::addColumn<QSize>("size");
        for (const char *f : {"photo.png", "photo.jpg", "photo.webp", "photo.bmp", "photo.tiff"})
            QTest::newRow(f) << QByteArray(f) << QSize(3000, 2000);
        QTest::newRow("art.svg") << QByteArray("art.svg") << QSize(300, 200);
    }
    void showsImages()
    {
        QFETCH(QByteArray, file);
        QFETCH(QSize, size);
        open(file.constData());
        QCOMPARE(win->property("mode").toString(), "image");
        QCOMPARE(item("imageView")->property("pixels").toSizeF().toSize(), size);
        QTest::qWait(700);
        QCOMPARE(win->property("mode").toString(), "image"); // Did not fail to decode.
        QTest::mouseMove(win, {200 + size.width() % 7, 100});
        shot(file.constData());
    }

    void wheelZoomsImageAtPointer()
    {
        open("photo.png");
        QTest::qWait(700);
        auto *view = item("imageView");
        const int before = view->property("percent").toInt();
        wheel({200, 200}, 360);
        QVERIFY(view->property("percent").toInt() > before);
        QVERIFY(view->property("panX").toDouble() > 0); // Zoomed towards the left.
        QTest::keyClick(win, Qt::Key_1);
        QCOMPARE(view->property("percent").toInt(), 100);
        shot("image-100");
        QTest::keyClick(win, Qt::Key_0);
        QCOMPARE(view->property("percent").toInt(), before);
    }

    void resumesLongVideos()
    {
        openVideo("long.mkv");
        player->seek(90);
        QTRY_VERIFY(player->position() > 89);
        openVideo("clip.mp4");
        openVideo("long.mkv");
        QVERIFY2(player->position() > 88, qPrintable(QString::number(player->position())));
        shot("resumed");
    }

    void rejectsBrokenFiles()
    {
        open("junk.mp4");
        QTRY_COMPARE(win->property("mode").toString(), "empty");
        shot("broken");
        open("nope.mp4");
        QCOMPARE(win->property("mode").toString(), "empty");
        openVideo("clip.mp4"); // Recovers.
    }
};

int main(int argc, char *argv[])
{
    app::configureEnvironment();
    QGuiApplication qapp(argc, argv);
    app::configure(qapp);
    TestPlayt test;
    return QTest::qExec(&test, argc, argv);
}

#include "tst_playt.moc"

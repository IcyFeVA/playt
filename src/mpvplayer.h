#pragma once

#include <QQuickFramebufferObject>
#include <QSize>
#include <QUrl>
#include <QVariantList>
#include <memory>

class MpvCore;

// A video surface. Owns one mpv instance and mirrors its state as properties.
//
// Looping is one concept: `loop` is on or off, and it repeats
// [loopStart, loopEnd], which is the whole file until the user narrows it.
class MpvPlayer : public QQuickFramebufferObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool loaded READ loaded NOTIFY loadedChanged)
    Q_PROPERTY(bool paused READ paused WRITE setPaused NOTIFY pausedChanged)
    Q_PROPERTY(bool ended READ ended NOTIFY endedChanged)
    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY mutedChanged)
    Q_PROPERTY(bool loop READ loop WRITE setLoop NOTIFY loopChanged)
    Q_PROPERTY(double loopStart READ loopStart NOTIFY loopChanged)
    Q_PROPERTY(double loopEnd READ loopEnd NOTIFY loopChanged)
    Q_PROPERTY(bool hasRange READ hasRange NOTIFY loopChanged)
    Q_PROPERTY(QSize videoSize READ videoSize NOTIFY videoSizeChanged)
    Q_PROPERTY(QVariantList audioTracks READ audioTracks NOTIFY tracksChanged)
    Q_PROPERTY(QVariantList subtitleTracks READ subtitleTracks NOTIFY tracksChanged)

public:
    explicit MpvPlayer(QQuickItem *parent = nullptr);
    ~MpvPlayer() override;

    Renderer *createRenderer() const override;

    bool loaded() const { return m_loaded; }
    bool paused() const { return m_paused; }
    bool ended() const { return m_ended; }
    double position() const { return m_position; }
    double duration() const { return m_duration; }
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    bool loop() const { return m_loop; }
    double loopStart() const { return m_loopStart; }
    double loopEnd() const { return m_loopEnd; }
    bool hasRange() const;
    QSize videoSize() const { return m_videoSize; }
    QVariantList audioTracks() const { return m_audioTracks; }
    QVariantList subtitleTracks() const { return m_subtitleTracks; }

    void setPaused(bool paused);
    void setVolume(double volume);
    void setMuted(bool muted);
    void setLoop(bool loop);

    Q_INVOKABLE void load(const QUrl &url, double startAt = 0);
    Q_INVOKABLE void stop();
    Q_INVOKABLE void togglePlay();
    Q_INVOKABLE void seek(double seconds);
    Q_INVOKABLE void seekBy(double seconds);
    Q_INVOKABLE void stepFrame(int direction);

    // Moving either end turns the loop on.
    Q_INVOKABLE void setLoopStart(double seconds);
    Q_INVOKABLE void setLoopEnd(double seconds);
    Q_INVOKABLE void clearRange();

    // id 0 turns subtitles off.
    Q_INVOKABLE void selectAudio(int id);
    Q_INVOKABLE void selectSubtitle(int id);
    Q_INVOKABLE void addSubtitle(const QUrl &url);

    Q_INVOKABLE QVariant mpvProperty(const QString &name) const; // Diagnostics and tests.

signals:
    void loadedChanged();
    void pausedChanged();
    void endedChanged();
    void positionChanged();
    void durationChanged();
    void volumeChanged();
    void mutedChanged();
    void loopChanged();
    void videoSizeChanged();
    void tracksChanged();
    void failed(const QString &reason);

private:
    void command(const QStringList &args);
    void setProperty_(const char *name, const QVariant &value);
    void drainEvents();
    void onPropertyChange(const QString &name, const QVariant &value);
    void updateVideoSize();
    void updateTracks(const QVariantList &tracks);
    void applyLoop();
    void setRange(double start, double end);

    std::shared_ptr<MpvCore> m_core;
    QStringList m_pendingLoad;

    bool m_loaded = false;
    bool m_paused = false;
    bool m_ended = false;
    bool m_muted = false;
    bool m_loop = false;
    double m_position = 0;
    double m_duration = 0;
    double m_volume = 100;
    double m_loopStart = 0;
    double m_loopEnd = 0;
    QSize m_videoSize;
    QVariantList m_audioTracks;
    QVariantList m_subtitleTracks;
};

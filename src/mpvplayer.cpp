#include "mpvplayer.h"

#include <QGuiApplication>
#include <QLocale>
#include <QOpenGLContext>
#include <QOpenGLFramebufferObject>
#include <QQuickOpenGLUtils>
#include <QQuickWindow>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <mpv/client.h>
#include <mpv/render_gl.h>

namespace {
constexpr double kMinRange = 0.1;
constexpr double kEpsilon = 0.001;

QVariant toVariant(const mpv_node &node)
{
    switch (node.format) {
    case MPV_FORMAT_STRING:
        return QString::fromUtf8(node.u.string);
    case MPV_FORMAT_FLAG:
        return bool(node.u.flag);
    case MPV_FORMAT_INT64:
        return qlonglong(node.u.int64);
    case MPV_FORMAT_DOUBLE:
        return node.u.double_;
    case MPV_FORMAT_NODE_ARRAY: {
        QVariantList list;
        for (int i = 0; i < node.u.list->num; ++i)
            list << toVariant(node.u.list->values[i]);
        return list;
    }
    case MPV_FORMAT_NODE_MAP: {
        QVariantMap map;
        for (int i = 0; i < node.u.list->num; ++i)
            map.insert(QString::fromUtf8(node.u.list->keys[i]), toVariant(node.u.list->values[i]));
        return map;
    }
    default:
        return {};
    }
}

void *getProcAddress(void *, const char *name)
{
    auto *gl = QOpenGLContext::currentContext();
    return gl ? reinterpret_cast<void *>(gl->getProcAddress(QByteArray(name))) : nullptr;
}
}

// Shared by the item (GUI thread) and its renderer (render thread), so that mpv
// outlives whichever goes last. mpv's callbacks arrive on arbitrary threads and
// only ever emit signals; the item receives them queued.
class MpvCore : public QObject
{
    Q_OBJECT
public:
    MpvCore()
    {
        handle = mpv_create();
        if (!handle)
            qFatal("Could not create mpv (is LC_NUMERIC set to C?)");

        const std::pair<const char *, const char *> options[] = {
            {"vo", "libmpv"},
            {"hwdec", "auto-safe"},
            {"keep-open", "yes"}, // Hold the last frame instead of going black.
            {"idle", "yes"},
            {"osd-level", "0"},
            {"ytdl", "no"},
            {"load-scripts", "no"},
            {"sub-auto", "fuzzy"},
            {"audio-client-name", "Playt"},
            {"video-timing-offset", "0"}, // Qt paces the frames.
        };
        for (const auto &[name, value] : options) {
            if (const int error = mpv_set_option_string(handle, name, value);
                error < 0 && error != MPV_ERROR_OPTION_NOT_FOUND) // mpv builds without Lua lack ytdl.
                qWarning("mpv option %s: %s", name, mpv_error_string(error));
        }
        // For tests and debugging, e.g. PLAYT_MPV_OPTIONS="ao=null;log-file=/tmp/mpv.log".
        const QByteArray extra = qgetenv("PLAYT_MPV_OPTIONS");
        for (const QByteArray &option : extra.split(';')) {
            if (const qsizetype split = option.indexOf('='); split > 0)
                mpv_set_option_string(handle, option.left(split).constData(), option.mid(split + 1).constData());
        }
        mpv_request_log_messages(handle, "error");
        if (const int error = mpv_initialize(handle); error < 0)
            qFatal("Could not start mpv: %s", mpv_error_string(error));
        mpv_set_wakeup_callback(handle, [](void *self) { emit static_cast<MpvCore *>(self)->wakeup(); }, this);
    }

    ~MpvCore() override
    {
        mpv_set_wakeup_callback(handle, nullptr, nullptr);
        mpv_terminate_destroy(handle);
    }

    mpv_handle *handle = nullptr;
    std::atomic_bool renderReady = false;

signals:
    void wakeup();
    void frameReady();
    void rendererCreated();
};

class MpvRenderer : public QQuickFramebufferObject::Renderer
{
public:
    explicit MpvRenderer(std::shared_ptr<MpvCore> core)
        : m_core(std::move(core))
    {
        mpv_opengl_init_params gl{getProcAddress, nullptr};
        mpv_render_param params[4] = {
            {MPV_RENDER_PARAM_API_TYPE, const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL)},
            {MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &gl},
            {MPV_RENDER_PARAM_INVALID, nullptr},
            {MPV_RENDER_PARAM_INVALID, nullptr},
        };
        // The display handle is what lets decoded frames stay on the GPU.
#if QT_CONFIG(wayland)
        if (auto *wayland = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>())
            params[2] = {MPV_RENDER_PARAM_WL_DISPLAY, wayland->display()};
#endif
#if QT_CONFIG(xcb)
        if (auto *x11 = qGuiApp->nativeInterface<QNativeInterface::QX11Application>())
            params[2] = {MPV_RENDER_PARAM_X11_DISPLAY, x11->display()};
#endif
        if (const int error = mpv_render_context_create(&m_context, m_core->handle, params); error < 0) {
            qWarning("Could not create mpv renderer: %s", mpv_error_string(error));
            m_context = nullptr;
            return;
        }
        mpv_render_context_set_update_callback(
            m_context, [](void *core) { emit static_cast<MpvCore *>(core)->frameReady(); }, m_core.get());
        m_core->renderReady = true;
        emit m_core->rendererCreated();
    }

    ~MpvRenderer() override
    {
        if (m_context)
            mpv_render_context_free(m_context);
    }

    void render() override
    {
        if (!m_context)
            return;
        mpv_render_context_update(m_context);
        auto *target = framebufferObject();
        mpv_opengl_fbo fbo{int(target->handle()), target->width(), target->height(), 0};
        int flip = 0;
        int block = 0;
        mpv_render_param params[] = {
            {MPV_RENDER_PARAM_OPENGL_FBO, &fbo},
            {MPV_RENDER_PARAM_FLIP_Y, &flip},
            {MPV_RENDER_PARAM_BLOCK_FOR_TARGET_TIME, &block},
            {MPV_RENDER_PARAM_INVALID, nullptr},
        };
        mpv_render_context_render(m_context, params);
        QQuickOpenGLUtils::resetOpenGLState();
    }

private:
    std::shared_ptr<MpvCore> m_core;
    mpv_render_context *m_context = nullptr;
};

MpvPlayer::MpvPlayer(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
    , m_core(std::make_shared<MpvCore>())
{
    connect(m_core.get(), &MpvCore::wakeup, this, &MpvPlayer::drainEvents, Qt::QueuedConnection);
    connect(m_core.get(), &MpvCore::frameReady, this, &QQuickItem::update, Qt::QueuedConnection);
    connect(m_core.get(), &MpvCore::rendererCreated, this, [this] {
        if (!m_pendingLoad.isEmpty())
            command(std::exchange(m_pendingLoad, {}));
    }, Qt::QueuedConnection);

    for (const char *name : {"pause", "time-pos", "duration", "eof-reached", "volume", "mute", "track-list"})
        mpv_observe_property(m_core->handle, 0, name, MPV_FORMAT_NODE);

    // mpv signals once and then waits to be drained, so a wakeup from before
    // the connection above would otherwise be the last one ever.
    QMetaObject::invokeMethod(this, &MpvPlayer::drainEvents, Qt::QueuedConnection);
}

MpvPlayer::~MpvPlayer() = default;

QQuickFramebufferObject::Renderer *MpvPlayer::createRenderer() const
{
    return new MpvRenderer(m_core);
}

void MpvPlayer::command(const QStringList &args)
{
    std::vector<QByteArray> utf8;
    for (const QString &arg : args)
        utf8.push_back(arg.toUtf8());
    std::vector<const char *> argv;
    for (const QByteArray &arg : utf8)
        argv.push_back(arg.constData());
    argv.push_back(nullptr);
    mpv_command_async(m_core->handle, 0, argv.data());
}

void MpvPlayer::setProperty_(const char *name, const QVariant &value)
{
    const QByteArray text = value.typeId() == QMetaType::Bool ? QByteArray(value.toBool() ? "yes" : "no")
        : value.typeId() == QMetaType::Double                 ? QByteArray::number(value.toDouble(), 'f', 6)
                                                              : value.toString().toUtf8();
    const char *data = text.constData();
    mpv_set_property_async(m_core->handle, 0, name, MPV_FORMAT_STRING, &data);
}

QVariant MpvPlayer::mpvProperty(const QString &name) const
{
    mpv_node node;
    if (mpv_get_property(m_core->handle, name.toUtf8().constData(), MPV_FORMAT_NODE, &node) < 0)
        return {};
    const QVariant value = toVariant(node);
    mpv_free_node_contents(&node);
    return value;
}

void MpvPlayer::drainEvents()
{
    while (true) {
        const mpv_event *event = mpv_wait_event(m_core->handle, 0);
        switch (event->event_id) {
        case MPV_EVENT_NONE:
            return;
        case MPV_EVENT_PROPERTY_CHANGE: {
            const auto *property = static_cast<mpv_event_property *>(event->data);
            onPropertyChange(QString::fromUtf8(property->name),
                             property->format == MPV_FORMAT_NODE ? toVariant(*static_cast<mpv_node *>(property->data))
                                                                 : QVariant());
            break;
        }
        case MPV_EVENT_FILE_LOADED:
            m_loaded = true;
            m_duration = mpvProperty(QStringLiteral("duration")).toDouble();
            emit durationChanged();
            setRange(0, m_duration);
            emit loadedChanged();
            break;
        case MPV_EVENT_VIDEO_RECONFIG:
            if (m_loaded) // Otherwise it is still about the previous file.
                updateVideoSize();
            break;
        case MPV_EVENT_END_FILE: {
            const auto *end = static_cast<mpv_event_end_file *>(event->data);
            if (end->reason == MPV_END_FILE_REASON_ERROR) {
                m_loaded = false;
                emit loadedChanged();
                emit failed(end->error == MPV_ERROR_UNKNOWN_FORMAT || end->error == MPV_ERROR_NOTHING_TO_PLAY
                                ? tr("Playt can't read this format")
                                : tr("This file couldn't be opened"));
            }
            break;
        }
        case MPV_EVENT_LOG_MESSAGE: {
            const auto *log = static_cast<mpv_event_log_message *>(event->data);
            qWarning("mpv/%s: %s", log->prefix, QByteArray(log->text).trimmed().constData());
            break;
        }
        default:
            break;
        }
    }
}

void MpvPlayer::onPropertyChange(const QString &name, const QVariant &value)
{
    if (name == QLatin1String("time-pos")) {
        m_position = value.toDouble();
        emit positionChanged();
    } else if (name == QLatin1String("pause")) {
        m_paused = value.toBool();
        emit pausedChanged();
    } else if (name == QLatin1String("duration")) {
        const double duration = value.toDouble();
        if (!m_loaded || qFuzzyCompare(duration, m_duration))
            return;
        // Some formats refine their duration while playing.
        const bool wholeFile = !hasRange();
        m_duration = duration;
        emit durationChanged();
        if (wholeFile)
            setRange(0, m_duration);
    } else if (name == QLatin1String("eof-reached")) {
        m_ended = value.toBool();
        emit endedChanged();
    } else if (name == QLatin1String("volume")) {
        m_volume = value.toDouble();
        emit volumeChanged();
    } else if (name == QLatin1String("mute")) {
        m_muted = value.toBool();
        emit mutedChanged();
    } else if (name == QLatin1String("track-list")) {
        updateTracks(value.toList());
    }
}

void MpvPlayer::updateVideoSize()
{
    QSize size(mpvProperty(QStringLiteral("dwidth")).toInt(), mpvProperty(QStringLiteral("dheight")).toInt());
    if (mpvProperty(QStringLiteral("video-params/rotate")).toInt() % 180 == 90)
        size.transpose();
    if (size == m_videoSize)
        return;
    m_videoSize = size;
    emit videoSizeChanged();
}

void MpvPlayer::updateTracks(const QVariantList &tracks)
{
    m_audioTracks.clear();
    m_subtitleTracks.clear();
    for (const QVariant &entry : tracks) {
        const QVariantMap track = entry.toMap();
        const QString type = track.value(QStringLiteral("type")).toString();
        auto *list = type == QLatin1String("audio") ? &m_audioTracks
            : type == QLatin1String("sub")          ? &m_subtitleTracks
                                                    : nullptr;
        if (!list)
            continue;

        const QString code = track.value(QStringLiteral("lang")).toString();
        const auto language = QLocale::codeToLanguage(code);
        const QString languageName = language == QLocale::AnyLanguage ? code : QLocale::languageToString(language);
        const QString title = track.value(QStringLiteral("title")).toString();
        QString label = title.isEmpty() ? languageName : title;
        if (!title.isEmpty() && !languageName.isEmpty() && !title.contains(languageName, Qt::CaseInsensitive))
            label = tr("%1 (%2)").arg(title, languageName);
        if (label.isEmpty())
            label = tr("Track %1").arg(list->size() + 1);

        list->append(QVariantMap{{QStringLiteral("trackId"), track.value(QStringLiteral("id"))},
                                 {QStringLiteral("label"), label},
                                 {QStringLiteral("selected"), track.value(QStringLiteral("selected"))}});
    }
    emit tracksChanged();
}

void MpvPlayer::load(const QUrl &url, double startAt)
{
    m_loaded = false;
    m_position = 0;
    m_videoSize = {};
    emit loadedChanged();
    emit positionChanged();
    setRange(0, 0);
    setPaused(false);

    const QString target = url.isLocalFile() ? url.toLocalFile() : url.toString();
    const QStringList args{QStringLiteral("loadfile"), target, QStringLiteral("replace"), QStringLiteral("-1"),
                           QStringLiteral("start=%1").arg(startAt, 0, 'f', 3)};
    // Without a render context mpv would drop the video track.
    if (m_core->renderReady)
        command(args);
    else
        m_pendingLoad = args;
}

void MpvPlayer::stop()
{
    m_pendingLoad.clear();
    m_loaded = false;
    emit loadedChanged();
    command({QStringLiteral("stop")});
}

// These update our copy right away: mpv may take a while to echo the change
// (it finishes a seek first), and quick successive actions build on the value.
void MpvPlayer::setPaused(bool paused)
{
    setProperty_("pause", paused);
    if (std::exchange(m_paused, paused) != paused)
        emit pausedChanged();
}

void MpvPlayer::setVolume(double volume)
{
    volume = std::clamp(volume, 0.0, 100.0);
    setProperty_("volume", volume);
    if (std::exchange(m_volume, volume) != volume)
        emit volumeChanged();
}

void MpvPlayer::setMuted(bool muted)
{
    setProperty_("mute", muted);
    if (std::exchange(m_muted, muted) != muted)
        emit mutedChanged();
}

void MpvPlayer::togglePlay()
{
    if (m_ended) {
        seek(m_loop ? m_loopStart : 0);
        setPaused(false);
    } else {
        setPaused(!m_paused);
    }
}

void MpvPlayer::seek(double seconds)
{
    if (m_loaded)
        command({QStringLiteral("seek"), QString::number(std::clamp(seconds, 0.0, m_duration), 'f', 4),
                 QStringLiteral("absolute+exact")});
}

void MpvPlayer::seekBy(double seconds)
{
    if (m_loaded)
        command({QStringLiteral("seek"), QString::number(seconds, 'f', 4), QStringLiteral("relative+exact")});
}

void MpvPlayer::stepFrame(int direction)
{
    if (m_loaded)
        command({direction < 0 ? QStringLiteral("frame-back-step") : QStringLiteral("frame-step")});
}

bool MpvPlayer::hasRange() const
{
    return m_loopStart > kEpsilon || m_loopEnd < m_duration - kEpsilon;
}

void MpvPlayer::setLoop(bool loop)
{
    if (m_loop == loop)
        return;
    m_loop = loop;
    applyLoop();
    // Turning the loop on at the end of the file should start it.
    if (loop && m_ended)
        togglePlay();
    emit loopChanged();
}

void MpvPlayer::setLoopStart(double seconds)
{
    if (!m_loaded)
        return;
    const double start = std::clamp(seconds, 0.0, std::max(0.0, m_duration - kMinRange));
    m_loop = true;
    setRange(start, start > m_loopEnd - kMinRange ? m_duration : m_loopEnd);
}

void MpvPlayer::setLoopEnd(double seconds)
{
    if (!m_loaded)
        return;
    const double end = std::clamp(seconds, std::min(kMinRange, m_duration), m_duration);
    m_loop = true;
    setRange(end < m_loopStart + kMinRange ? 0 : m_loopStart, end);
}

void MpvPlayer::clearRange() { setRange(0, m_duration); }

void MpvPlayer::setRange(double start, double end)
{
    m_loopStart = start;
    m_loopEnd = end;
    applyLoop();
    emit loopChanged();
}

void MpvPlayer::applyLoop()
{
    const bool range = m_loop && hasRange();
    setProperty_("loop-file", m_loop ? QStringLiteral("inf") : QStringLiteral("no"));
    setProperty_("ab-loop-a", range ? QVariant(m_loopStart) : QVariant(QStringLiteral("no")));
    setProperty_("ab-loop-b", range ? QVariant(m_loopEnd) : QVariant(QStringLiteral("no")));
}

void MpvPlayer::selectAudio(int id) { setProperty_("aid", id); }
void MpvPlayer::selectSubtitle(int id) { setProperty_("sid", id ? QVariant(id) : QVariant(QStringLiteral("no"))); }

void MpvPlayer::addSubtitle(const QUrl &url)
{
    command({QStringLiteral("sub-add"), url.toLocalFile(), QStringLiteral("select")});
}

#include "mpvplayer.moc"
